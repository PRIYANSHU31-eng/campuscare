'use client';
import {useCallback,useEffect,useRef,useState} from 'react';
import {ChevronLeft,ChevronRight,ExternalLink,Hand} from 'lucide-react';
import {ROOM_TOURS,type RoomTour} from './rooms';

const SLICES=48;

/**
 * A 360° view of one strip image: the strip is wrapped round the inside of a cylinder of thin CSS 3D slices,
 * with the camera at its centre. Drag, swipe or use the arrow keys to turn; it turns slowly on its own until touched.
 */
function PhotoSphere({src,width,height,label}:{src:string;width:number;height:number;label:string}){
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

 // Turn slowly until someone takes over, unless they asked for less motion.
 useEffect(()=>{
  if(touched||window.matchMedia('(prefers-reduced-motion: reduce)').matches)return;
  let frame=0,last=performance.now();
  const step=(now:number)=>{const dt=Math.min(64,now-last);last=now;setView(v=>({...v,yaw:v.yaw+dt*0.006}));frame=requestAnimationFrame(step);};
  frame=requestAnimationFrame(step);
  return()=>cancelAnimationFrame(frame);
 },[touched]);

 // The strip is drawn a little taller than the box so it can tilt up and down without showing its edges.
 const h=Math.round(size.h*1.22),circumference=h*width/height,slice=circumference/SLICES;
 const radius=slice/(2*Math.tan(Math.PI/SLICES));
 const maxPitch=size.h?Math.atan(((h-size.h)/2)/radius)*180/Math.PI:0;
 const turn=useCallback((by:number)=>{setTouched(true);setView(v=>({...v,yaw:v.yaw+by}))},[]);

 function down(e:React.PointerEvent){setTouched(true);drag.current={x:e.clientX,y:e.clientY,yaw:view.yaw,pitch:view.pitch};(e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);}
 function move(e:React.PointerEvent){
  const d=drag.current;if(!d||!radius)return;
  const perPixel=180/(Math.PI*radius);
  setView({yaw:d.yaw-(e.clientX-d.x)*perPixel,pitch:Math.max(-maxPitch,Math.min(maxPitch,d.pitch+(e.clientY-d.y)*perPixel))});
 }
 function key(e:React.KeyboardEvent){if(e.key==='ArrowLeft'){e.preventDefault();turn(-15)}if(e.key==='ArrowRight'){e.preventDefault();turn(15)}}

 const yaw=((view.yaw%360)+360)%360;
 return <div className="sphere">
  <div ref={box} className="sphere-view" role="img" aria-label={`360° view of ${label}. Drag or use the arrow keys to look around.`} tabIndex={0} onKeyDown={key}
   onPointerDown={down} onPointerMove={move} onPointerUp={()=>{drag.current=null}} onPointerCancel={()=>{drag.current=null}} style={{perspective:`${radius}px`}}>
   {size.w>0&&<div className="sphere-ring" style={{transform:`translateZ(${radius}px) rotateX(${-view.pitch}deg) rotateY(${view.yaw}deg)`}}>
    {Array.from({length:SLICES},(_,i)=>{
     const angle=i*360/SLICES,away=Math.abs(((angle-yaw+540)%360)-180);
     return <div key={i} className="sphere-slice" style={{width:slice+1.5,height:h,marginLeft:-slice/2,marginTop:-h/2,visibility:away>110?'hidden':'visible',
      backgroundImage:`url(${src})`,backgroundSize:`${circumference}px ${h}px`,backgroundPosition:`${-i*slice}px 0`,
      transform:`rotateY(${-angle}deg) translateZ(${-radius}px)`}}/>;
    })}
   </div>}
   {!touched&&<span className="sphere-hint"><Hand size={15} aria-hidden="true"/>Drag to look around</span>}
  </div>
  <div className="sphere-controls">
   <button type="button" onClick={()=>turn(-30)} aria-label="Turn left"><ChevronLeft size={18}/></button>
   <span className="num">{Math.round(yaw)}°</span>
   <button type="button" onClick={()=>turn(30)} aria-label="Turn right"><ChevronRight size={18}/></button>
  </div>
 </div>;
}

function TourView({tour}:{tour:RoomTour}){
 if(tour.kind==='photos')return <PhotoSphere src={tour.src} width={tour.width} height={tour.height} label={tour.name}/>;
 return <div className="sphere">
  <div className="sphere-view sphere-embed"><iframe src={tour.src} title={`360° view of ${tour.name}`} allow="fullscreen; gyroscope; accelerometer" allowFullScreen loading="lazy" referrerPolicy="no-referrer"/></div>
  <div className="sphere-controls"><a href={tour.src} target="_blank" rel="noreferrer">Open full screen<ExternalLink size={14} aria-hidden="true"/></a></div>
 </div>;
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
   <p className="tours-credit">{tour.credit}{tour.kind==='embed'&&<> <a href={tour.link} target="_blank" rel="noreferrer">Source</a></>}</p>
  </div>
 </section>;
}
