/** The rooms in the guide's demo, each with a 360° view. */
export type RoomTour={
 id:string;name:string;place:string;credit:string;link?:string;
} & (
 /** One wide strip of joined photos, wrapped round a cylinder. */
 {kind:'photos';src:string;width:number;height:number}|
 /** A cube panorama: six faces (f r b l u d), each split into grid × grid tiles at {base}/{face}/{level}/{row}_{col}.webp. */
 {kind:'cube';base:string;level:number;grid:number}
);

export const ROOM_TOURS:RoomTour[]=[
 {
  id:'bsn-cr-303',name:'Classroom BSN-CR-303',place:'BSN Block, third floor · Department of ISE',
  kind:'photos',src:'/rooms/bsn-cr-303/tour.jpg?v=2',width:3530,height:1000,
  credit:'Made from our own photos of the room, joined into one view. Faces are blurred.',
 },
 {
  id:'charles-babbage-lab',name:'Charles Babbage Lab',place:'Computer lab · CSBS department',
  kind:'cube',base:'https://www.immersivetourz.com/bmsitm/media/panorama_ABA54470_B93E_8425_41C0_4C94E0ED316A_0',level:3,grid:2,
  link:'https://bmsit.ac.in/network-infrastructure.php',
  credit:'The lab’s 360° photo comes from BMSIT’s official virtual tour.',
 },
];
