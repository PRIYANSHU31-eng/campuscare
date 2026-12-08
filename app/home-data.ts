'use client';
import {useEffect,useState} from 'react';
import {statusLabel} from '@/lib/domain';
import type {Complaint,Workspace} from '@/lib/models';

/** The four steps a reporter sees on every complaint. */
export const STAGES=['Sent','Checked','On it','Fixed'] as const;

/** How far a complaint has come, 0 to 3: sent, checked by staff, with a technician, fixed. */
export function stage(t:Pick<Complaint,'status'|'verification'>){
 if(['resolved','closed'].includes(t.status))return 3;
 if(['assigned','in_progress','on_hold'].includes(t.status))return 2;
 if(t.verification==='verified')return 1;
 return 0;
}

/** Status words for the person who reported it; staff keep statusLabel's words. */
export function plainStatus(t:Complaint){
 if(t.reopen==='pending')return 'Asked to reopen';
 if(t.verification==='pending')return 'Waiting to be checked';
 if(t.verification==='needs_info')return 'Needs more detail';
 if(t.verification==='not_confirmed')return 'Not confirmed';
 if(t.verification==='duplicate')return 'Already reported';
 const words:Record<string,string>={awaiting_assignment:'Checked, waiting for a technician',assigned:'A technician has it',in_progress:'Being fixed',on_hold:'Paused for now',resolved:'Fixed. Working now?',closed:'Fixed and closed'};
 return words[t.status]??statusLabel(t);
}

export const isOpen=(t:Complaint)=>!['resolved','closed'].includes(t.status)&&!['duplicate','not_confirmed'].includes(t.verification);
export const needsReview=(t:Complaint)=>['pending','needs_info'].includes(t.verification)||t.reopen==='pending';
export const withTechnicians=(t:Complaint)=>t.verification==='verified'&&['assigned','in_progress','on_hold'].includes(t.status);
export const isFixed=(t:Complaint)=>['resolved','closed'].includes(t.status);
/** A fixed report whose owner can still say whether it works. */
export const awaitingConfirmation=(t:Complaint)=>!!t.own&&t.status==='resolved'&&t.reopen!=='pending';
export const newestFirst=(a:Complaint,b:Complaint)=>b.created_at-a.created_at;

const DAY=86_400_000;
const clockFormat=new Intl.DateTimeFormat('en-GB',{hour:'2-digit',minute:'2-digit',hour12:false});
const weekdayFormat=new Intl.DateTimeFormat('en-GB',{weekday:'short'});
const dateFormat=new Intl.DateTimeFormat('en-GB',{weekday:'short',day:'numeric',month:'short'});
const longFormat=new Intl.DateTimeFormat('en-GB',{weekday:'long',day:'numeric',month:'short'});
export const clock=(ms:number)=>clockFormat.format(ms);
export const longDate=(ms:number)=>longFormat.format(ms);
export const shortDate=(ms:number)=>dateFormat.format(ms);
export function sameDay(a:number,b:number){const x=new Date(a),y=new Date(b);return x.getFullYear()===y.getFullYear()&&x.getMonth()===y.getMonth()&&x.getDate()===y.getDate();}
/** "Today", "Yesterday", a weekday within the week, else a date. Before the clock is known, a date. */
export function dayWord(ms:number,now:number){
 if(!now)return shortDate(ms);
 if(sameDay(ms,now))return 'Today';
 if(sameDay(ms,now-DAY))return 'Yesterday';
 return now-ms<6*DAY?weekdayFormat.format(ms):shortDate(ms);
}
export const startOfDay=(ms:number)=>{const d=new Date(ms);d.setHours(0,0,0,0);return d.getTime();};

/** The building a complaint was filed in, by its room, else by the building's name on the same site. */
export function buildingOf(t:Complaint,ws:Workspace){
 const room=ws.locations.find(location=>location.id===t.location_id);
 return room?.building_id??ws.buildings.find(b=>b.site_id===t.site_id&&b.name===t.building)?.id??null;
}

/** The current time, refreshed every minute. Zero during the first render, so rendering stays pure. */
export function useNow(){
 const [now,setNow]=useState(0);
 useEffect(()=>{const first=window.setTimeout(()=>setNow(Date.now()),0),every=window.setInterval(()=>setNow(Date.now()),60_000);return()=>{window.clearTimeout(first);window.clearInterval(every);};},[]);
 return now;
}

const WORDS=['No','One','Two','Three','Four','Five','Six','Seven','Eight','Nine','Ten','Eleven','Twelve'];
export const numberWord=(n:number)=>WORDS[n]??String(n);
export const firstName=(name:string)=>(name||'').trim().split(/\s+/)[0]||'there';
export const plural=(n:number,one:string,many:string)=>`${n} ${n===1?one:many}`;

/** How busy a building is, as weather: clear when nothing is open, stormy when four or more are. */
export function weather(open:number){
 if(open===0)return {word:'Clear',tone:'clear'} as const;
 if(open===1)return {word:'Mostly clear',tone:'mostly'} as const;
 if(open<=3)return {word:'Cloudy',tone:'cloudy'} as const;
 return {word:'Stormy',tone:'storm'} as const;
}

/** Hours, or days past two days, for a duration in milliseconds. */
export function span(ms:number){const h=ms/3_600_000;return h<48?`${Math.max(1,Math.round(h))} h`:`${Math.round(h/24)} days`;}
