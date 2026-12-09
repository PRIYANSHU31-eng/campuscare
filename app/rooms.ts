/** The rooms in the guide's demo, each with a 360° view. */
export type RoomTour={
 id:string;name:string;place:string;credit:string;
} & ({kind:'photos';src:string;width:number;height:number}|{kind:'embed';src:string;link:string});

export const ROOM_TOURS:RoomTour[]=[
 {
  id:'bsn-cr-303',name:'Classroom BSN-CR-303',place:'BSN Block, third floor · Department of ISE',
  kind:'photos',src:'/rooms/bsn-cr-303/tour.jpg?v=2',width:3530,height:1000,
  credit:'Made from our own photos of the room, joined into one view. Faces are blurred.',
 },
 {
  id:'charles-babbage-lab',name:'Charles Babbage Lab',place:'Computer lab · CSBS department',
  kind:'embed',src:'https://www.immersivetourz.com/bmsitm/index.html#media-name=Charles%20Babbage%20Lab',
  link:'https://bmsit.ac.in/network-infrastructure.php',
  credit:'BMSIT’s official 360° virtual tour, shown from bmsit.ac.in.',
 },
];
