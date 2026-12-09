/** The rooms in the guide's demo, each with a 360° view. */
export type RoomTour={
 id:string;name:string;place:string;credit:string;link?:string;
 /** How to find this room in the workspace's building, floor and room lists when its QR code is scanned. */
 match:{building:RegExp;floor?:RegExp;room?:RegExp};
} & (
 /** One wide strip of joined photos, wrapped round a cylinder. */
 {kind:'photos';src:string;width:number;height:number}|
 /** A cube panorama: six faces (f r b l u d), each split into grid × grid tiles at {base}/{face}/{level}/{row}_{col}.webp. */
 {kind:'cube';base:string;level:number;grid:number}
);

export const ROOM_TOURS:RoomTour[]=[
 {
  id:'bsn-cr-303',name:'Classroom BSN-CR-303',place:'BSN Block, third floor · Department of ISE',match:{building:/bsn/i,floor:/third|\b3/i,room:/classroom|303/i},
  kind:'photos',src:'/rooms/bsn-cr-303/tour.jpg?v=2',width:3530,height:1000,
  credit:'Made from our own photos of the room, joined into one view. Faces are blurred.',
 },
 {
  id:'charles-babbage-lab',name:'Charles Babbage Lab',place:'Computer lab · CSBS department',match:{building:/babbage|csbs/i,room:/lab/i},
  kind:'cube',base:'https://www.immersivetourz.com/bmsitm/media/panorama_ABA54470_B93E_8425_41C0_4C94E0ED316A_0',level:3,grid:2,
  link:'https://bmsit.ac.in/network-infrastructure.php',
  credit:'The lab’s 360° photo comes from BMSIT’s official virtual tour.',
 },
];

/** The QR code at a room's door opens the site with ?room=<id>: this keeps that room across sign-in. */
const ROOM_KEY='campuscare-room';
export function takeRoomFromLink():void{
 const url=new URL(window.location.href),id=url.searchParams.get('room');
 if(!id)return;
 if(ROOM_TOURS.some(r=>r.id===id))sessionStorage.setItem(ROOM_KEY,id);
 url.searchParams.delete('room');
 window.history.replaceState(null,'',url.pathname+url.search+url.hash);
}
/** The scanned room, still waiting for sign-in (left in place for pendingRoom to take). */
export function peekRoom():RoomTour|null{
 const id=sessionStorage.getItem(ROOM_KEY);
 return ROOM_TOURS.find(r=>r.id===id)??null;
}
export function pendingRoom():RoomTour|null{
 const id=sessionStorage.getItem(ROOM_KEY);
 if(id)sessionStorage.removeItem(ROOM_KEY);
 return ROOM_TOURS.find(r=>r.id===id)??null;
}
