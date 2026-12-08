'use client';
import {useEffect} from 'react';

/**
 * The scroll feel from the design canvas, for the signed-in app:
 * - eased wheel scrolling: each wheel step sets where the page should end up and the page glides there;
 * - blocks below the fold rise and fade in as they reach the screen, a beat apart when several arrive together;
 * - the header turns into a floating bar once the page moves (html[data-cc-scrolled], styled in redesign.css);
 * - the home page's contour layer drifts slower than the page ([data-cc-par], via --cc-sy).
 * Nothing is hidden on a page too short to scroll, touch scrolling stays native, and people who ask their
 * system for reduced motion get plain scrolling with nothing hidden. Runs again whenever `key` changes,
 * so each page's blocks are found afresh.
 */
export function useScrollFeel(key:string,ready:boolean){
 useEffect(()=>{if(!ready)return;return startScrollFeel();},[key,ready]);
}

const SKIP=/^(SCRIPT|STYLE|LINK|META|TEMPLATE|NOSCRIPT|SVG|BR|HR|HEADER|FOOTER|DIALOG)$/;
const UNIT=/^(H1|H2|H3|H4|H5|H6|P|LI|A|BUTTON|ARTICLE|FIGURE|IMG|TABLE|DL|LABEL|FORM|INPUT|SELECT|TEXTAREA|BLOCKQUOTE|FIGCAPTION|DETAILS)$/;

function startScrollFeel(){
 const win=window,doc=document,html=doc.documentElement,se=doc.scrollingElement||html;
 if(!win.requestAnimationFrame||!doc.body)return undefined;
 const calm=!!win.matchMedia?.('(prefers-reduced-motion: reduce)').matches;
 const timers:number[]=[];
 const safe=<A extends unknown[]>(fn:(...args:A)=>void,done?:()=>void)=>(...args:A)=>{try{fn(...args);}catch{done?.();}};
 const later=(fn:()=>void,ms:number)=>{timers.push(win.setTimeout(safe(fn),ms));};
 const maxY=()=>Math.max(0,se.scrollHeight-win.innerHeight);
 const unmark=(el:Element)=>{el.removeAttribute('data-rv');el.removeAttribute('data-rv-i');};
 html.setAttribute('data-cc-fx','');
 doc.querySelectorAll('[data-rv]').forEach(unmark);

 // The blocks that rise in: from <main> down to cards, headings, list rows and buttons.
 const boxed=(cs:CSSStyleDeclaration)=>{
  const bg=cs.backgroundColor;
  if(bg&&bg!=='transparent'&&!/^rgba\(.*,\s*0\)$/.test(bg))return true;
  if(cs.boxShadow&&cs.boxShadow!=='none')return true;
  return (['Top','Right','Bottom','Left'] as const).some(side=>cs.getPropertyValue(`border-${side.toLowerCase()}-style`)!=='none'&&parseFloat(cs.getPropertyValue(`border-${side.toLowerCase()}-width`))>0);
 };
 const collect=()=>{
  const root=doc.querySelector('main.main-content');
  const out:Element[]=[];
  const walk=(el:Element,depth:number)=>{
   for(const child of Array.from(el.children)){
    const tag=child.tagName.toUpperCase();
    if(SKIP.test(tag))continue;
    const cs=win.getComputedStyle(child);
    if(cs.display==='none'||/^(absolute|fixed|sticky)$/.test(cs.position))continue;
    if(cs.display==='contents'){walk(child,depth);continue;}
    if((tag==='UL'||tag==='OL')&&child.children.length>1&&depth<6){walk(child,depth+1);continue;}
    const words=Array.from(child.childNodes).some(n=>n.nodeType===3&&!!n.textContent?.trim());
    const blocky=Array.from(child.children).some(k=>!SKIP.test(k.tagName.toUpperCase())&&!/^(inline|none)/.test(win.getComputedStyle(k).display));
    if(depth>=5||UNIT.test(tag)||words||!blocky||boxed(cs))out.push(child);
    else walk(child,depth+1);
   }
  };
  if(root)walk(root,0);
  return out;
 };

 let active=false,pending:Element[]=[];
 const settle=(el:Element,ms:number)=>later(()=>unmark(el),ms);
 const reveal=(instant:boolean)=>{
  if(!pending.length)return;
  const vh=win.innerHeight,end=se.scrollTop>=maxY()-2,now:{el:Element;r:DOMRect}[]=[];
  pending=pending.filter(el=>{
   if(!el.isConnected)return false;
   const r=el.getBoundingClientRect();
   if(r.top<vh*0.9||(end&&r.top<vh)){now.push({el,r});return false;}
   return true;
  });
  now.sort((a,b)=>(a.r.top-b.r.top)||(a.r.left-b.r.left));
  now.forEach(({el,r},i)=>{
   if(instant||r.bottom<0){el.setAttribute('data-rv','2');settle(el,60);return;}
   const beat=Math.min(i,7);
   el.setAttribute('data-rv-i',String(beat));
   el.setAttribute('data-rv','1');
   settle(el,1200+beat*80);
  });
 };
 const activate=()=>{
  if(active||calm||maxY()<200)return;
  active=true;
  const vh=win.innerHeight;
  pending=collect().filter(el=>{if(el.getBoundingClientRect().top<=vh-8)return false;el.setAttribute('data-rv','0');return true;});
 };
 const deactivate=()=>{if(!active)return;active=false;pending.forEach(el=>{el.setAttribute('data-rv','2');settle(el,60);});pending=[];};

 // The header floats once the page moves; the home page's contour layer follows at a slower pace.
 let lifted=false;
 const drift=!calm&&!!doc.querySelector('[data-cc-par]');
 const paint=()=>{
  const y=se.scrollTop,on=y>24;
  if(on!==lifted){lifted=on;if(on)html.setAttribute('data-cc-scrolled','');else html.removeAttribute('data-cc-scrolled');}
  if(drift&&y<2400)html.style.setProperty('--cc-sy',String(Math.round(y)));
  if(active)reveal(false);
 };
 let queued=false;
 const onScroll=()=>{if(queued)return;queued=true;win.requestAnimationFrame(safe(()=>{queued=false;paint();},()=>{queued=false;}));};

 // Eased wheel scrolling: each wheel step moves the target, and the page glides there.
 const glide={on:false,to:0,at:0,put:0,last:0,id:0};
 const stop=()=>{if(glide.id)win.cancelAnimationFrame(glide.id);glide.on=false;glide.id=0;glide.last=0;html.style.removeProperty('scroll-behavior');};
 const frame=(t:number)=>{
  glide.id=0;
  if(Math.abs(se.scrollTop-glide.put)>3){stop();return;}
  const dt=glide.last?Math.min(48,t-glide.last):16;
  glide.last=t;
  glide.to=Math.min(glide.to,maxY());
  glide.at+=(glide.to-glide.at)*(1-Math.exp(-dt/105));
  if(Math.abs(glide.to-glide.at)<0.5)glide.at=glide.to;
  se.scrollTop=glide.at;
  glide.put=se.scrollTop;
  if(glide.at===glide.to){stop();return;}
  glide.id=win.requestAnimationFrame(step);
 };
 const step=safe(frame,stop);
 const nested=(node:EventTarget|null,dy:number)=>{
  for(let el=node instanceof Element?node:null;el&&el!==se&&el!==doc.body;el=el.parentElement){
   const tag=el.tagName.toUpperCase();
   if(tag==='TEXTAREA'||tag==='SELECT')return true;
   const cs=win.getComputedStyle(el);
   if(cs.position==='fixed')return true;
   if(/(auto|scroll|overlay)/.test(cs.overflowY)&&el.scrollHeight>el.clientHeight+1&&(dy>0?el.scrollTop+el.clientHeight<el.scrollHeight-1:el.scrollTop>0))return true;
  }
  return false;
 };
 const onWheel=(e:WheelEvent)=>{
  if(calm||e.defaultPrevented||e.ctrlKey||e.metaKey||e.shiftKey)return;
  const max=maxY();
  if(max<40)return;
  let dy=e.deltaY,dx=e.deltaX;
  if(e.deltaMode===1){dy*=18;dx*=18;}else if(e.deltaMode===2){dy*=win.innerHeight;dx*=win.innerWidth;}
  if(!dy||Math.abs(dx)>Math.abs(dy)||nested(e.target,dy))return;
  const from=glide.on?glide.to:se.scrollTop,to=Math.max(0,Math.min(max,from+dy));
  if(Math.abs(to-from)<0.5){if(glide.on)e.preventDefault();return;}
  e.preventDefault();
  glide.to=to;
  if(!glide.on){glide.on=true;glide.at=se.scrollTop;glide.put=glide.at;glide.last=0;html.style.setProperty('scroll-behavior','auto');glide.id=win.requestAnimationFrame(step);}
 };

 // Wakes up or settles down as the page changes size, and once fonts and data have landed.
 let refitQueued=false;
 const refit=()=>{refitQueued=false;if(maxY()<200)deactivate();else activate();if(glide.on)glide.to=Math.min(glide.to,maxY());paint();};
 const onResize=()=>{if(refitQueued)return;refitQueued=true;win.requestAnimationFrame(safe(refit,()=>{refitQueued=false;}));};
 const wheel=safe(onWheel,stop),scroll=safe(onScroll),resize=safe(onResize);
 const ro=typeof ResizeObserver==='function'?new ResizeObserver(resize):null;
 win.addEventListener('wheel',wheel,{passive:false});
 win.addEventListener('scroll',scroll,{passive:true});
 win.addEventListener('resize',resize);
 ro?.observe(doc.body);
 safe(()=>{activate();paint();})();
 later(refit,450);
 later(refit,1400);
 return ()=>{
  win.removeEventListener('wheel',wheel);
  win.removeEventListener('scroll',scroll);
  win.removeEventListener('resize',resize);
  ro?.disconnect();
  stop();
  timers.forEach(id=>win.clearTimeout(id));
  doc.querySelectorAll('[data-rv]').forEach(unmark);
  html.removeAttribute('data-cc-fx');
  html.removeAttribute('data-cc-scrolled');
  html.style.removeProperty('--cc-sy');
 };
}
