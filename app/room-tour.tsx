'use client';
import {useCallback,useEffect,useRef,useState} from 'react';
import {ChevronLeft,ChevronRight,ExternalLink,Hand} from 'lucide-react';
import {ROOM_TOURS,type RoomTour} from './rooms';

/** Turning: drag, swipe or arrow keys, plus a slow turn on its own until someone touches it. */
function useLook(){
 const box=useRef<HTMLDivElement>(null);
 const [size,setSize]=useState({w:0,h:0});
 const [view,setView]=useState({yaw:0,pitch:0});
 const [touched,setTouched]=useState(false);
 const drag=useRef<{x:number;y:number;yaw:number;pitch:number}|null>(null);
 useEffect(()=>{
  const el=box.current;if(!el)return;
  const measure=()=>setSize({w:el.clientWidth,h:el.clientHeight});
  const watcher=new ResizeObserver(measure);watcher.observe(el);measure();
  return()=>watcher.disconnect();
 },[]);
 useEffect(()=>{
  if(touched||window.matchMedia('(prefers-reduced-motion: reduce)').matches)return;
  let frame=0,last=performance.now();
  const step=(now:number)=>{const dt=Math.min(64,now-last);last=now;setView(v=>({...v,yaw:v.yaw+dt*0.006}));frame=requestAnimationFrame(step);};
  frame=requestAnimationFrame(step);
  return()=>cancelAnimationFrame(frame);
 },[touched]);
 const turn=useCallback((by:number)=>{setTouched(true);setView(v=>({...v,yaw:v.yaw+by}))},[]);
 /** distance: how far the picture is from the eye in CSS pixels; maxPitch: how far up or down it may tilt. */
 const handlers=(distance:number,maxPitch:number)=>({
  onPointerDown(e:React.PointerEvent){setTouched(true);drag.current={x:e.clientX,y:e.clientY,yaw:view.yaw,pitch:view.pitch};(e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);},
  onPointerMove(e:React.PointerEvent){
   const d=drag.current;if(!d||!distance)return;
   const perPixel=180/(Math.PI*distance);
   setView({yaw:d.yaw-(e.clientX-d.x)*perPixel,pitch:Math.max(-maxPitch,Math.min(maxPitch,d.pitch-(e.clientY-d.y)*perPixel))});
  },
  onPointerUp(){drag.current=null},onPointerCancel(){drag.current=null},
  onKeyDown(e:React.KeyboardEvent){if(e.key==='ArrowLeft'){e.preventDefault();turn(-15)}if(e.key==='ArrowRight'){e.preventDefault();turn(15)}},
 });
 return {box,size,view,touched,turn,handlers};
}

function Controls({yaw,turn}:{yaw:number;turn:(by:number)=>void}){
 return <div className="sphere-controls">
  <button type="button" onClick={()=>turn(-30)} aria-label="Turn left"><ChevronLeft size={18}/></button>
  <span className="num">{Math.round(((yaw%360)+360)%360)}°</span>
  <button type="button" onClick={()=>turn(30)} aria-label="Turn right"><ChevronRight size={18}/></button>
 </div>;
}
const Hint=()=><span className="sphere-hint"><Hand size={15} aria-hidden="true"/>Drag to look around</span>;

const SLICES=48;
/** A strip of joined photos wrapped round the inside of a cylinder of thin CSS 3D slices, with the eye at its centre. */
function PhotoRing({src,width,height,label}:{src:string;width:number;height:number;label:string}){
 const {box,size,view,touched,turn,handlers}=useLook();
 // The strip is drawn a little taller than the box so it can tilt up and down without showing its edges.
 const h=Math.round(size.h*1.22),circumference=h*width/height,slice=circumference/SLICES;
 const radius=slice/(2*Math.tan(Math.PI/SLICES));
 const maxPitch=size.h?Math.atan(((h-size.h)/2)/radius)*180/Math.PI:0;
 const yaw=((view.yaw%360)+360)%360;
 return <div className="sphere">
  <div ref={box} className="sphere-view" role="img" aria-label={`360° view of ${label}. Drag or use the arrow keys to look around.`} tabIndex={0} {...handlers(radius,maxPitch)} style={{perspective:`${radius}px`}}>
   {size.w>0&&<div className="sphere-ring" style={{transform:`translateZ(${radius}px) rotateX(${-view.pitch}deg) rotateY(${view.yaw}deg)`}}>
    {Array.from({length:SLICES},(_,i)=>{
     const angle=i*360/SLICES,away=Math.abs(((angle-yaw+540)%360)-180);
     return <div key={i} className="sphere-slice" style={{width:slice+1.5,height:h,marginLeft:-slice/2,marginTop:-h/2,visibility:away>110?'hidden':'visible',
      backgroundImage:`url(${src})`,backgroundSize:`${circumference}px ${h}px`,backgroundPosition:`${-i*slice}px 0`,
      transform:`rotateY(${-angle}deg) translateZ(${-radius}px)`}}/>;
    })}
   </div>}
   {!touched&&<Hint/>}
  </div>
  <Controls yaw={view.yaw} turn={turn}/>
 </div>;
}

/** Where each cube face sits round the eye: front, right, back, left, up, down. */
const FACES:[string,string][]=[['f','rotateY(0deg)'],['r','rotateY(-90deg)'],['b','rotateY(180deg)'],['l','rotateY(90deg)'],['u','rotateX(-90deg)'],['d','rotateX(90deg)']];
/** A full sphere from a cube panorama: six square faces round the eye, each drawn from its tiles. */
function CubeView({base,level,grid,label}:{base:string;level:number;grid:number;label:string}){
 const {box,size,view,touched,turn,handlers}=useLook();
 // A cube as wide as the box's longer side shows a 90° field of view across it.
 const side=Math.max(size.w,size.h),half=side/2;
 const tiles=(face:string)=>{
  const urls:string[]=[],positions:string[]=[];
  for(let row=0;row<grid;row++)for(let col=0;col<grid;col++){urls.push(`url(${base}/${face}/${level}/${row}_${col}.webp)`);positions.push(`${grid>1?col*100/(grid-1):0}% ${grid>1?row*100/(grid-1):0}%`);}
  return {backgroundImage:urls.join(','),backgroundPosition:positions.join(','),backgroundSize:`${100/grid+0.2}% ${100/grid+0.2}%`};
 };
 return <div className="sphere">
  <div ref={box} className="sphere-view" role="img" aria-label={`360° view of ${label}. Drag or use the arrow keys to look around.`} tabIndex={0} {...handlers(half,85)} style={{perspective:`${half}px`}}>
   {size.w>0&&<div className="sphere-ring" style={{transform:`translateZ(${half}px) rotateX(${-view.pitch}deg) rotateY(${view.yaw}deg)`}}>
    {FACES.map(([face,place])=><div key={face} className="cube-face" style={{width:side+2,height:side+2,marginLeft:-half-1,marginTop:-half-1,transform:`${place} translateZ(${-half}px)`,...tiles(face)}}/>)}
   </div>}
   {!touched&&<Hint/>}
  </div>
  <Controls yaw={view.yaw} turn={turn}/>
 </div>;
}

function TourView({tour}:{tour:RoomTour}){
 return tour.kind==='photos'
  ?<PhotoRing src={tour.src} width={tour.width} height={tour.height} label={tour.name}/>
  :<CubeView base={tour.base} level={tour.level} grid={tour.grid} label={tour.name}/>;
}

/** The demo rooms the guide asked for: one classroom and one lab, each in 360°. */
export default function RoomTours(){
 const [current,setCurrent]=useState(ROOM_TOURS[0].id);
 const tour=ROOM_TOURS.find(t=>t.id===current)??ROOM_TOURS[0];
 return <section className="tours">
  <div className="tours-head">
   <div><p className="eyebrow">Demo rooms</p><h2>Look around in 360°</h2><p className="body-copy">The classroom and lab we use to show CampusCare working.</p></div>
   <div className="tours-tabs" role="tablist" aria-label="Room">
    {ROOM_TOURS.map(t=><button key={t.id} type="button" role="tab" aria-selected={t.id===tour.id} onClick={()=>setCurrent(t.id)}><b>{t.name}</b><small>{t.place}</small></button>)}
   </div>
  </div>
  <div role="tabpanel" aria-label={tour.name}>
   <TourView key={tour.id} tour={tour}/>
   <p className="tours-credit">{tour.credit}{tour.link&&<> <a href={tour.link} target="_blank" rel="noreferrer">Source<ExternalLink size={12} aria-hidden="true" style={{display:'inline',marginLeft:3,verticalAlign:'-1px'}}/></a></>}</p>
  </div>
 </section>;
}
