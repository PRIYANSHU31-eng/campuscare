// Builds the campus-style complaint dataset that trains and tests the category classifier.
//   node scripts/build-complaint-dataset.mjs
// Writes data/complaints/train.csv and test.csv, lib/complaint-corpus.ts (the training set the browser
// learns from) and lib/complaint-testset.ts (the held-out sets, loaded only when someone runs the
// evaluation). The hand-written hard set, data/complaints/hard.csv, is read, never generated.
//
// Synthetic, not collected: every complaint below was written for this project in the way students
// type (short forms, typos, Hindi, Kannada and Telugu words in Latin script, BMSIT place names).
// data/complaints/README.md states the method, the labelling rules and the limits.
//
// Method: about 500 distinct base complaints, 9 categories. Each category's bases are split 75 / 25
// into train and test BEFORE any variation is generated, so no variant of a test complaint is ever
// seen in training. Variants then add places, times, consequences, greetings, short forms and typos.
// The greetings, times, consequences and short-form spellings are themselves split, so the test set's
// wording around the complaint is new as well. The PRNG is seeded: the output is identical every run.
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { parseCsv, toCsv } from './csv.mjs';

const SEED = 20261206;
function mulberry32(seed) { return () => { seed |= 0; seed = seed + 0x6d2b79f5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
const rand = mulberry32(SEED);
const pick = (a) => a[Math.floor(rand() * a.length)], chance = (p) => rand() < p;
const shuffle = (a) => { const b = [...a]; for (let i = b.length - 1; i > 0; i--) { const j = Math.floor(rand() * (i + 1)); [b[i], b[j]] = [b[j], b[i]]; } return b; };
/** Alternate items between the two splits: even positions train, odd positions test. */
const halves = (a) => ({ train: a.filter((_, i) => i % 2 === 0), test: a.filter((_, i) => i % 2 === 1) });

/* ------------------------------------------------------------------ places (BMSIT names, docs/bmsit-campus-research.md) */
const roomNo = () => `${pick(['1', '2', '3', '4', 'G'])}${pick(['0', '0', '1'])}${1 + Math.floor(rand() * 9)}`;
const PLACES = {
 room: () => pick(['room ', 'room ', 'rm ', 'classroom ', 'class ', 'CR ', 'room no ', '']) + roomNo(),
 lab: () => pick(['CSE lab 2', 'CSE lab', 'ECE lab', 'EEE lab', 'AIML lab', 'CSBS lab', 'MCA lab', 'networks lab', 'CAD lab', 'mech workshop', 'civil lab', 'physics lab', 'chem lab', 'Aryabhata MATLAB lab', 'central computing lab', 'Savitribai Phule computing lab', 'project lab', 'IoT lab', 'DBMS lab', 'language lab']),
 hostel: () => pick(['hostel A block', 'A block hostel', 'B block hostel', 'C block', 'boys hostel B block', 'girls hostel', `hostel room ${roomNo()}`, `A-${roomNo()}`, `B block rm ${roomNo()}`, `C-${roomNo()}`, 'girls hostel 3rd floor', 'hostel']),
 wash: () => pick(['boys washroom', 'girls washroom', 'gents toilet', 'ladies toilet', 'staff washroom', 'washroom near library', '2nd floor washroom', 'ground floor toilet', 'hostel bathroom', 'common bathroom', 'washroom near the canteen', 'boys toilet near the staircase', 'labs block washroom']),
 place: () => pick(['library', 'reading hall', 'food court', 'canteen', 'seminar hall', 'B S Narayan auditorium', 'auditorium', 'TV hall', 'health centre', 'amphitheatre', 'badminton court', 'placement cell', 'CDC', 'corridor', 'staircase', 'lobby', 'admin block', 'exam section', 'digital library', 'mess']),
 floor: () => pick(['ground floor', '1st floor', 'first floor', '2nd floor', '2nd flr', '3rd floor', 'third floor', '4th floor', '4th flr', 'top floor']),
 block: () => pick(['academic block', 'BSN block', 'labs block', 'lab block', 'A block', 'B block', 'C block', 'admin block', 'main block']),
};

/* ------------------------------------------------------------------ base complaints */
// Styles: E plain English, C casual or texting, H Hinglish, K Kannada-English, T Telugu-English,
// S very short, L long and formal. {slot} marks a place; {time} a duration.
const BASES = {
 Electrical: {
  E: ['fan not working in {room}', 'the fan in {room} rotates very slowly even at top speed', 'tube light in {room} keeps flickering', 'two tubelights are not working in the {lab}', 'switch board near the door is sparking', 'socket next to the window has no power', 'no power supply in {hostel} {time}', 'regulator not working, fan stuck at one speed', 'lights in the {floor} corridor are not switching on', 'loose wires hanging near the switch board in {room}', 'plug point is loose and the charger keeps falling out', 'MCB trips whenever all the fans are switched on in {lab}', 'burning smell coming from the switch board in {lab}', 'street light near the {place} is not working at night', 'bulb fused in the staircase of {block}', 'fan is making a loud rattling noise in {room}', 'charging points in the {place} are not working', 'frequent power cuts in {hostel} and the backup does not work', 'light switch is broken and stuck in the on position', 'half the lights in the {place} are off', 'got a small shock from the switch in {hostel}', 'fan blade is bent and it wobbles while rotating', 'electric board cover is missing and the wires are open', 'inverter backup not working, lights go off during power cuts', 'voltage fluctuation, lights keep dimming in {lab}', 'corridor light keeps blinking on and off'],
  C: ['fan nt working in {room} pls check', '{room} fan not working since 2 days its so hot', 'lights gone in {hostel}', 'no current in our room {time}', 'tubelight blinking non stop in {room} cant focus', 'switch sparked when i plugged in my charger', 'plug point dead near my bed', 'fan making khat khat sound', 'corridor lights off, its pitch dark at night', 'fan speed very slow even at 5', 'socket burnt black near the window', 'light in the {wash} is not working, very dark inside'],
  H: ['{room} me pankha nahi chal raha', 'fan nahi chal raha hai {time}', 'light nahi jal rahi {hostel} me', 'bijli nahi hai {hostel} me {time}', 'switch board se current lag raha hai, khatarnak hai', 'tubelight kharab ho gayi hai {room} me', 'fan bahut awaaz kar raha hai', 'plug point kaam nahi kar raha', 'light baar baar ja rahi hai {lab} me'],
  K: ['{room} alli fan work aagtilla', 'fan tirugtilla {time}', 'current illa {hostel} alli {time}', 'light barthilla {floor} corridor alli', 'tubelight hogide {room} alli, bega change maadi', 'switch board inda spark bartide, dangerous agide', 'plug point work aagtilla machaa', 'fan tumba sound maadtide'],
  T: ['fan pani cheyyatledu {room} lo', 'light raavatledu {hostel} lo', 'current ledu {time}'],
  S: ['fan not working', 'no power', 'tubelight fused', 'light flickering', 'switch sparking', '{room} fan'],
  L: ['Sir, the ceiling fan and two tube lights in {room} have not been working {time}. It is very hot and we cannot attend classes properly. Kindly send the electrician.', 'This is my third complaint about the power socket near my bed in {hostel}. It is loose and sparks whenever I plug in my laptop charger. Please fix it before someone gets hurt.'],
 },
 Plumbing: {
  E: ['tap in the {wash} keeps leaking', 'flush in the {wash} does not work', 'wash basin drain is blocked and water is collecting', 'water is leaking from the pipe under the sink', 'no water supply in the {wash} {time}', 'urinals are blocked and stinking', 'shower in the {hostel} bathroom has very low pressure', 'water dripping from the ceiling in {room}', 'commode is blocked in the {wash}', 'tap handle broken, water is not stopping', 'drainage overflowing near the {place}', 'sink drain is choked in the {lab}', 'toilet cistern keeps running all night', 'pipe burst behind the {block}, water is flowing out', 'water tank on the terrace is overflowing', 'bathroom floor drain is blocked and water stagnates', 'western toilet seat is loose and the flush leaks', 'no water in the taps of the {floor} washroom', 'sewage smell from the drain near the {place}', 'bucket tap in the {hostel} bathroom is broken', 'water leaking from the wall next to the washroom', 'flush tank is leaking water onto the floor', 'the jet spray pipe has come off'],
  C: ['tap leakng in {wash} pls fix', 'flush not wrking in {wash}, its disgusting', 'no water in bathroom since morng', 'toilet blocked again', 'water everywhere on the washroom floor coz of a leak', 'sink is choked, water not going down', 'tap wont close fully, water wasting', 'pipe leaking under the basin, floor always wet', 'shower not working in our block', 'urinals stinking and blocked'],
  H: ['{wash} me nal se paani tapak raha hai', 'toilet ka flush kharab hai', 'bathroom me paani nahi aa raha {time}', 'pipe se paani leak ho raha hai', 'nali band ho gayi hai, paani bhar raha hai', 'washroom ka nal toot gaya hai', 'shower me paani nahi aa raha'],
  K: ['{wash} alli tap inda neeru sorutide', 'bathroom alli neeru barthilla {time}', 'flush work aagtilla, tumba smell', 'toilet block aagide, bega sari maadi', 'pipe leak aagtide, neeru waste aagtide', 'sink alli neeru hogtilla, choke aagide'],
  T: ['bathroom lo neellu raavatledu', 'tap leak avthundi {wash} lo', 'toilet block ayyindi'],
  S: ['tap leaking', 'no water in washroom', 'flush broken', 'drain blocked', 'pipe leak', 'toilet clogged'],
  L: ['Respected sir, the toilets on the {floor} of {block} have had no water {time}. The flush does not work and the smell is spreading to the classrooms. Please arrange a plumber urgently.', 'The tap near the last basin in the {wash} has been leaking for two weeks. A lot of water is wasted every day and the floor is slippery. Kindly repair it.'],
 },
 Furniture: {
  E: ['chair in {room} is broken', 'one leg of the desk is shorter so it keeps rocking', 'bench plank cracked in {room}', 'cupboard hinge rusted and the door hangs', 'chair back is loose and bends backwards', 'wardrobe handle came off in my room', 'cot frame cracked in {hostel}', 'curtain rail in {room} came down', 'drawer of the desk is jammed', 'nail sticking out of the bench, tore my pants', 'chair armrest is broken in the {lab}', 'classroom door does not close properly', 'bookshelf in the {place} is tilting and may fall', 'the study table in {hostel} is broken', 'several benches in {room} are shaking', 'plastic chair cracked, someone may fall', 'door handle of {room} came off', 'cupboard hinge and latch both broken', 'rack in the {lab} has collapsed', 'sofa in the {place} is torn', 'the cot in {hostel} creaks and one leg is broken', 'shoe rack outside {hostel} is broken', 'desks in {room} have loose screws'],
  C: ['chair brokn in {room}', 'desk shaking like crazy cant write', 'bench has a nail sticking out, tore my jeans', 'my cupboard door fell off', 'bed broke last night lol', 'half the chairs in {lab} r broken', 'table wobbles, pls fix', 'door wont close in our room', 'drawer stuck cant open'],
  H: ['{room} me kursi tooti hui hai', 'bench hil raha hai, baith nahi sakte', 'almari ka darwaza toot gaya', 'bed ka pair toot gaya hai', 'table ka top nikal gaya hai', '{room} ka darwaza band nahi ho raha'],
  K: ['{room} alli kurchi muridide', 'bench shake aagtide, kootkoloke aagtilla', 'cupboard door kittu hogide', 'meju kaalu muridide', '{room} alli bagilu close aagtilla'],
  T: ['chair virigipoyindi {room} lo', 'table kaalu virigindi'],
  S: ['broken chair', 'desk loose', 'bench broken', 'cupboard hinge', 'chair'],
  L: ['Sir, more than ten chairs in {room} are broken and students are standing during lectures. The broken ones have sharp edges. Please replace them before the internals.', 'My cupboard door in {hostel} came off its hinge and I cannot lock my things. It has been like this {time}. Please send the carpenter.'],
 },
 'Classroom technology': {
  E: ['projector in {room} is not displaying anything', 'smart board does not respond when we touch it', 'speakers in the seminar hall give no sound', 'computer in the {lab} does not start', 'the HDMI cable at the teacher desk is damaged', 'mic in the {place} has no sound', 'projector image is very faint', 'some keys on the lab PC keyboard do not work', 'wifi not working in {room}', 'internet very slow in the {lab}, cannot download software', 'printer in the {place} is jammed', 'projector remote is missing', 'mouse not working on system 14 in the {lab}', 'lab computers keep restarting', 'LAN port not working in the {lab}', 'no internet in {hostel} {time}', 'projector screen is torn and cannot be pulled down', 'sound from the PC does not come through the classroom speakers', 'smart class panel not turning on in {room}', 'lab monitors flicker and go black', 'wifi keeps disconnecting in the {place}', 'projector lamp is blinking red', 'laptop not detected by the projector in {room}', 'visualiser camera is not detected by the PC'],
  C: ['projecter not working again in {room}', 'wifi down in {hostel} cant submit assignment', 'no net in library', 'lab pc not turning on', 'mic not wrking, sir cant be heard at the back', 'smartboard frozen', 'ppt not showing on screen, no signal', 'system 23 in the {lab} has no internet', 'wifi not connecting since the password change', 'speaker crackling in {room}'],
  H: ['{room} me projector chal nahi raha', 'wifi nahi chal raha {hostel} me', 'lab ka computer on nahi ho raha', 'net bahut slow hai, kuch load nahi ho raha', 'mic me awaaz nahi aa rahi'],
  K: ['{room} alli projector on aagtilla', 'wifi barthilla {hostel} alli', 'lab alli system boot aagtilla', 'net tumba slow ide', 'speaker sound barthilla seminar hall alli'],
  T: ['wifi raavatledu hostel lo', 'projector pani cheyyatledu'],
  S: ['projector', 'wifi not working', 'no signal', 'pc dead', 'printer jam'],
  L: ['Respected sir, the projector in {room} has shown no signal in every lecture {time}. Faculty are using only the whiteboard and we are missing the slides. Kindly get it checked.', 'The wifi in {hostel} drops every few minutes in the evening. We cannot attend online assessments or submit assignments on time. Please look into the access point on our floor.'],
 },
 'Drinking water': {
  E: ['water cooler on the {floor} gives warm water', 'drinking water tastes salty', 'RO purifier is dripping from the bottom', 'water dispenser in the {place} has been empty {time}', 'cooler tap is broken in the corridor', 'water purifier shows a red error light', 'drinking water looks yellow', 'cooler filter has not been changed for months', 'no drinking water on the {floor}', 'water cooler is leaking and the floor is wet', 'drinking water in {hostel} smells bad', 'RO water is coming very slowly', 'the cooler near the {place} gives warm water', 'drinking water can has not been refilled in the {lab}', 'water from the purifier is cloudy', 'cooler is switched off, no cold water', 'drinking water tap near the canteen is broken', 'water bottle refill station not working', 'students are falling sick after drinking water from the cooler', 'green deposits inside the cooler tank', 'RO plant in {hostel} is off'],
  C: ['cooler water is warm, pls fix', 'no drinking water on our floor again', 'water from RO tastes weird', 'cooler empty since morng', 'purifier not working, we r buying bottles', 'drinking water dirty, saw particles', 'cooler tap leaking'],
  H: ['peene ka paani nahi hai {floor} pe', 'cooler ka paani garam aa raha hai', 'RO ka paani ganda aa raha hai', 'water cooler kharab hai {time}', 'paani me kachra hai, peene layak nahi'],
  K: ['kudiyo neeru illa {floor} alli', 'cooler alli neeru tannage illa', 'RO neeru taste chennagilla', 'cooler kettu hogide {time}', 'neeru tumba dirty agide, kudiyoke aagalla'],
  T: ['manchi neellu raavatledu', 'cooler lo neellu challaga levu'],
  S: ['no drinking water', 'cooler not cooling', 'RO leaking', 'dirty drinking water', 'cooler'],
  L: ['The water cooler near the {place} has been giving warm water {time}. Since it is very hot, many students are buying bottled water. Please repair the cooler or arrange cans.', 'Sir, the drinking water from the purifier in {hostel} smells strange and some students have stomach problems. Kindly get the filter changed and the water tested.'],
 },
 Appliances: {
  E: ['fridge in the {hostel} common room is not cooling', 'microwave gives sparks inside when switched on', 'air conditioner not cooling in the {lab}', 'AC remote is missing and the AC cannot be switched off', 'geyser not heating water in {hostel}', 'washing machine drum does not rotate', 'exhaust fan in the {wash} is not working', 'water heater in {hostel} is leaking', 'induction stove in the mess does not heat', 'AC is dripping water inside {room}', 'AC making a loud noise in the {place}', 'fridge smells and is warm inside', 'geyser is switched on but there is no hot water', 'washing machine leaking water on the floor', 'AC in the seminar hall does not turn on', 'air cooler in the {place} is not working', 'microwave in the {place} does not heat food', 'exhaust fan in the mess kitchen is very noisy', 'AC thermostat stuck at 16 degrees, too cold', 'geyser takes an hour to heat', 'split AC outdoor unit making a grinding noise', 'hostel washing machine shows an error code', 'water heater trips the MCB when switched on'],
  C: ['AC nt cooling at all in the {lab}, its like an oven', 'no hot water, geyser dead', 'washing machine stuck mid wash with our clothes inside', 'fridge not cold, milk got spoiled', 'AC leaking on my desk', 'microwave not wrking in {place}', 'exhaust not working, washroom smells'],
  H: ['AC thanda nahi kar raha {lab} me', 'geyser se garam paani nahi aa raha', 'washing machine kharab hai {hostel} me', 'fridge band pada hai', 'AC se paani tapak raha hai'],
  K: ['{lab} alli AC cooling illa', 'geyser work aagtilla, bisi neeru illa', 'washing machine kettu hogide {hostel} alli', 'fridge cooling aagtilla', 'AC inda neeru biltide'],
  T: ['AC pani cheyyatledu lab lo', 'geyser lo vedi neellu raavatledu'],
  S: ['AC not cooling', 'geyser not working', 'washing machine broken', 'fridge warm', 'AC'],
  L: ['The AC in the {lab} has not been cooling {time} and the computers are overheating in the afternoon session. Please send someone to service it.', 'Sir, the geyser in the {floor} bathroom of {hostel} gives no hot water in the morning. It is very cold and students are bathing with cold water. Kindly repair it.'],
 },
 Lifts: {
  E: ['lift is stuck between the second and third floor', 'elevator doors stay open and do not shut', 'pressing the lift buttons does nothing', 'lift makes a scraping sound while moving', 'elevator stops at a floor nobody pressed', 'lift in {block} is not working', 'lift display shows the wrong floor number', 'students got stuck in the lift for 20 minutes', 'lift door opens between floors', 'lift emergency phone does not work', 'lift is very slow and shakes', 'lift goes down by itself', 'lift call button on the ground floor is broken', 'lift doors open and close again and again', 'lift in {hostel} stops at every floor', 'lift has been shut {time}'],
  C: ['lift stuck again in {block}', 'elevater not wrking, climbing 4 floors daily', 'lift door wont close', 'lift buttons dead', 'lift jerking, scary', 'got stuck in the lift today, pls fix'],
  H: ['lift band hai {block} me', 'lift beech me atak gayi', 'lift ka darwaza band nahi ho raha', 'lift bahut jhatke de rahi hai'],
  K: ['{block} lift work aagtilla', 'lift madhyadalli nintu hoytu', 'lift bagilu close aagtilla', 'lift tumba jerk aagtide'],
  T: ['lift pani cheyyatledu', 'lift madhyalo aagipoyindi'],
  S: ['lift stuck', 'lift not working', 'elevator broken', 'lift'],
  L: ['The lift in {block} has been out of order {time}. Faculty with knee problems and a student on crutches have to climb four floors. Please get it repaired urgently.', 'This morning the lift in {block} stopped between floors with six students inside for about fifteen minutes and the alarm did not ring. Please inspect the lift before it is used again.'],
 },
 'Gym equipment': {
  E: ['treadmill belt slips when running', 'dumbbell stand in the gym is broken', 'pedal of the exercise bike fell off', 'cushion on the bench press is ripped', 'pulley on the cable machine is stuck', 'mirror in the gym has a big crack', 'seat of the rowing machine does not slide', 'some weight plates are missing', 'treadmill screen does not switch on', 'pull up bar is shaking on the wall', 'leg press machine makes a loud noise', 'lat pulldown cable is frayed and may snap', 'smith machine safety hook not working', 'dumbbell handle is loose, the plates rotate', 'elliptical trainer is stuck', 'barbell clips are missing', 'gym mats are torn', 'resistance knob on the spin bike is broken', 'chest press seat adjustment pin is missing', 'treadmill stops suddenly while running', 'kettlebell handle is cracked', 'punching bag chain broke in the gym'],
  C: ['treadmill nt working in gym', 'gym cycle pedal broke', 'dumbells missing, only 2 pairs left', 'bench in the gym wobbling, unsafe for heavy lifts', 'lat machine cable about to snap', 'treadmill belt slips when u run fast'],
  H: ['gym me treadmill kharab hai', 'dumbbell ka handle toot gaya', 'cycle machine ka pedal nikal gaya', 'gym ki bench hil rahi hai'],
  K: ['gym alli treadmill work aagtilla', 'dumbbell handle muridide', 'cycle pedal kittu hogide'],
  T: ['gym lo treadmill pani cheyyatledu'],
  S: ['treadmill broken', 'gym cycle', 'dumbbells missing', 'cable snapped'],
  L: ['Sir, the cable on the lat pulldown machine in the gym is frayed and could snap while someone is using it. Please replace it and keep the machine closed until then.', 'The only working treadmill in the gym hall stops suddenly in the middle of a run. Someone nearly fell yesterday. Kindly get it serviced.'],
 },
 Other: {
  E: ['garbage has not been picked up near the {place}', 'glass on the notice board is shattered', 'pigeons have made nests above the corridor', 'paint coming off the walls in {room}', 'lock on the main gate does not work', 'the signboard near {block} fell down', 'glass of the {place} window has a crack', 'tiles in the corridor are broken and uneven', 'there is no dustbin on the {floor}', 'stray dogs inside the hostel', 'toilets are dirty and nobody has swept {time}', 'mosquitoes everywhere in {hostel}, need fogging', 'rats seen in the mess', 'ceiling paint is falling in flakes in {room}', 'dried leaves and garbage piled behind the {block}', 'classroom is very dirty, not swept', 'window does not close in {hostel}, rain comes in', 'broken glass pieces on the stairs', 'beehive near the {place} window', 'cobwebs and dust all over the {place}', 'cracks and damp patches on the wall', 'the gate near the {place} does not lock at night', 'dustbins are overflowing near the {place}', 'snake seen near the {block}'],
  C: ['dustbin overflowing pls clear', 'so many mosquitoes cant sleep', 'dogs roaming in the hostel at night, scary', 'washroom super dirty, no one cleaned', 'pigeon poop all over the benches', 'window glass broke in our room', 'garbage smell near the canteen'],
  H: ['kachra nahi uthaya {time}', 'machhar bahut hai {hostel} me', 'washroom ki safai nahi hui', 'khidki ka kaanch toot gaya', 'kutte ghoom rahe hain hostel me'],
  K: ['kasa tumba ide {place} hatra', 'solle tumba ide {hostel} alli', 'washroom clean maadilla {time}', 'kitaki glass odedide', 'naayi hostel olage bandide'],
  T: ['chetha ekkuva undi', 'dommalu chala unnayi hostel lo'],
  S: ['garbage', 'dustbin full', 'mosquitoes', 'broken window', 'dirty classroom'],
  L: ['The garbage near the {place} has not been cleared {time} and it smells terrible. Stray dogs are tearing the bags and spreading waste across the path. Kindly arrange daily pickup.', 'Sir, pigeons have made nests above the corridor in {block} and their droppings fall on students and benches. Please put nets on the openings.'],
 },
};
const STYLE_NAMES = { E: 'english', C: 'casual', H: 'hinglish', K: 'kannada-english', T: 'telugu-english', S: 'short', L: 'long' };

/* ------------------------------------------------------------------ wording around the complaint, each list split train / test */
const TIMES = halves(['since morning', 'since yesterday', 'since 2 days', 'from 3 days', 'for a week now', 'since last week', 'from last monday', 'for 2 weeks', 'from past 10 days', 'since sem start', 'again', 'from past one month', 'since 4 days', 'since friday', 'from yesterday night', 'for 3 days']);
const PREFIXES = halves(['sir ', 'sir pls ', 'hello, ', 'hi, ', 'respected sir, ', 'dear team, ', 'maam ', 'bro ', 'complaint: ', 'urgent: ', 'plz help ', 'kindly note ', 'guys ', 'machaa ', 'hello sir ', 'good morning, ', 'excuse me, ', 'sir urgent ']);
const SUFFIXES = halves([' pls fix', ' plz fix asap', ' please look into it', ' kindly do the needful', ' pls do something', ' asap', ' its very urgent', ' please repair at the earliest', ' pls send someone', ' nobody is responding', ' complained already twice', ' this is the 3rd time', ' fix it fast', ' thanks', ' thank u', ' bega maadi', ' jaldi karo', ' sari maadi', ' theek karwao', ' please', ' kindly check', ' waiting since long', ' pls sir', ' sort it out']);
// What the fault is doing to people, matched to the object in the base complaint (first rule that matches).
const effects = (...rules) => rules.map(([pattern, list]) => [pattern, halves(list)]);
const CONSEQUENCES = {
 Electrical: effects([/fan|pankha|regulator/i, ['its very hot', 'sweating in class', 'cant sleep at night', 'no air at all', 'too hot to sit', 'mosquitoes biting without the fan']], [/light|tube|bulb/i, ['cant see the board', 'we are sitting in the dark', 'cant study at night', 'its pitch dark', 'cant read anything', 'scary at night']], [/switch|socket|plug|wire|board|spark|shock|mcb|burn|charg/i, ['its dangerous', 'someone will get a shock', 'cant charge our phones', 'scared to touch it', 'smells like burning plastic', 'laptops are dead']], [null, ['cant study', 'phones are dead', 'everything is off', 'cant charge laptops', 'whole floor is dark', 'cant do assignments']]),
 Plumbing: effects([/tap|nal|pipe|leak|drip|tank|cistern|wall|ceiling|shower|spray/i, ['floor is wet', 'so much water wastage', 'someone will slip', 'water everywhere', 'floor is slippery', 'water is being wasted']], [/toilet|flush|commode|urinal|sewage|drain|nali|sink|basin|choke|block/i, ['very bad smell', 'cant use the toilet', 'whole corridor smells', 'had to use another floor', 'its unhygienic', 'smell reaching the classrooms']], [null, ['cant even wash hands', 'cant take a bath', 'had to use another floor', 'cant use the toilet', 'its unhygienic', 'carrying buckets from downstairs']]),
 Furniture: effects([/chair|kursi|kurchi|bench|desk|seat|table|meju|armrest|cot|bed/i, ['students have to stand', 'cant sit properly', 'someone will fall', 'got hurt on my leg', 'cant write in the exam', 'my clothes got torn']], [/cupboard|wardrobe|almari|drawer|door|darwaza|bagilu|handle|hinge|latch/i, ['cant lock my things', 'its unsafe', 'cant keep anything inside', 'it hits whoever passes', 'no privacy', 'things will get stolen']], [null, ['its unsafe', 'no place to keep books', 'someone will get hurt', 'cant use it', 'looks very bad', 'its dangerous']]),
 'Classroom technology': effects([/projector|projecter|screen|smart|ppt|hdmi|signal|visualiser|panel|laptop/i, ['teacher cant show the ppt', 'lecture got delayed', 'we are missing the slides', 'whole class is wasting time', 'sir is using the board only', 'cant see anything']], [/wifi|net|lan/i, ['cant attend the online test', 'cant submit the assignment', 'cant download anything', 'online class keeps dropping', 'cant register for placements', 'cant do the lab']], [/mic|speaker|sound/i, ['cant hear anything', 'back benches cant hear', 'event is tomorrow', 'sir has to shout', 'nobody can hear the speaker', 'the program is tomorrow']], [null, ['cant do the lab', 'lost my work', 'exam is next week', 'have to share systems', 'cant print the record', 'internals are coming']]),
 'Drinking water': effects([null, ['we have to buy bottles', 'students are falling sick', 'very thirsty', 'had to go to the canteen for water', 'its not safe to drink', 'no water during lab', 'everyone is complaining', 'very hot day and no water']]),
 Appliances: effects([/\bac\b|air conditioner|air cooler|thermostat/i, ['very hot in the lab', 'computers are overheating', 'too hot to sit', 'cant concentrate', 'sweating in the lab', 'water dripping on desks']], [/geyser|heater|garam|bisi|vedi|hot water/i, ['no hot water for bath', 'bathing in cold water', 'its very cold in the morning', 'cant take a bath', 'everyone is late for class', 'getting sick from cold water']], [/exhaust/i, ['smell inside', 'room is full of smoke', 'washroom smells', 'very stuffy', 'humid and smelly', 'kitchen is smoky']], [/fridge|microwave|oven|stove|induction/i, ['food is getting spoiled', 'cant heat food', 'milk got spoiled', 'mess food is late', 'smell inside', 'cant store anything']], [/washing|machine/i, ['clothes are still wet', 'no clean clothes', 'clothes are stuck inside', 'have to wash by hand', 'long queue for the other machine', 'clothes smell']], [null, ['cant use it', 'smell inside', 'please check', 'it is wasting power', 'not usable', 'making noise all day']]),
 Lifts: effects([null, ['have to climb 4 floors', 'disabled students cant go up', 'people got stuck', 'its scary', 'faculty are struggling', 'late for class', 'heavy things cant be moved', 'very unsafe']]),
 'Gym equipment': effects([/mirror|mat/i, ['someone will get cut', 'looks unsafe', 'cant check my form', 'its dangerous']], [null, ['someone will get injured', 'cant work out', 'long queue for the other machine', 'its unsafe', 'nobody can use it', 'had to skip leg day', 'very dangerous', 'whole gym is waiting']]),
 Other: effects([/garbage|kachra|kasa|chetha|dustbin|leaves|dirty|clean|swept|safai|cobweb|toilets/i, ['smell is unbearable', 'health hazard', 'flies everywhere', 'looks very bad', 'dogs are spreading it', 'very unhygienic']], [/mosquito|machhar|solle|dommalu|rat|dog|kutte|naayi|pigeon|snake|bee/i, ['students are scared', 'cant sleep', 'health hazard', 'someone will get bitten', 'too many of them', 'very unsafe at night']], [/glass|window|khidki|kitaki|kaanch|tile|gate|lock|wall|paint|crack|sign/i, ['someone will get hurt', 'unsafe at night', 'rain water comes in', 'looks very bad', 'someone will trip', 'its dangerous']], [null, ['looks very bad', 'someone will get hurt', 'health hazard', 'cant sit there', 'unsafe at night', 'students are scared']]),
};
const consequence = (category, base, split) => pick(CONSEQUENCES[category].find(([pattern]) => !pattern || pattern.test(base))[1][split]);

/* ------------------------------------------------------------------ short forms and misspellings, variants split train / test */
const SPELLINGS = Object.fromEntries(Object.entries({
 please: ['pls', 'plz', 'plss', 'plzz', 'pl'], not: ['nt', 'nat', 'no'], working: ['wrking', 'workng', 'wrkng', 'wrkin', 'workin', 'wrkg'], work: ['wrk', 'wrok'],
 room: ['rm', 'roon'], floor: ['flr', 'flor'], washroom: ['washrm', 'wshrm', 'washrrom', 'washrooom'], bathroom: ['bathrm', 'bathrum', 'bthroom'],
 light: ['lite', 'lyt', 'lght', 'ligt'], lights: ['lites', 'lyts', 'lghts'], because: ['bcoz', 'coz', 'cuz', 'bcz'], from: ['frm', 'fm'], since: ['snce', 'sinc'],
 are: ['r', 'r'], you: ['u', 'u'], the: ['', 'd', '', 'teh'], and: ['n', 'nd'], broken: ['brkn', 'brokn', 'borken', 'brokan'], today: ['2day', 'tday'], again: ['agn', 'agian'],
 morning: ['mrng', 'morng', 'mornin'], days: ['dys', 'dayz'], leaking: ['leakng', 'leeking', 'lekng', 'leakin'], leak: ['leek', 'lek'], toilet: ['toilt', 'toilate', 'toliet', 'toielt'],
 projector: ['projecter', 'prjctr', 'projetor', 'projectr', 'prjector'], elevator: ['elevater', 'elevatr', 'elivator'], chair: ['chiar', 'chare'], chairs: ['chiars', 'chares'],
 dumbbell: ['dumbell', 'dumbel'], dumbbells: ['dumbells', 'dumbels'], treadmill: ['tredmill', 'treadmil', 'tredmil'], fridge: ['frige', 'fridg'], geyser: ['geezer', 'gyser', 'geysor'],
 cooler: ['coolar', 'cooller', 'kooler'], purifier: ['purifer', 'purifiar', 'purifyer'], drinking: ['drinkng', 'drinkin', 'drnking'], water: ['watr', 'wter', 'watter'],
 tubelight: ['tubelite', 'tubelyt', 'tube lite'], switch: ['swich', 'swtch', 'swith'], socket: ['sockt', 'soket'], signal: ['signl', 'sigal'], internet: ['intrnet', 'internt', 'net'],
 wifi: ['wi-fi', 'wi fi', 'wify', 'wifii'], computer: ['computr', 'compter', 'comp'], system: ['systm', 'sys'], garbage: ['garbge', 'garbag', 'grbage'], mosquitoes: ['mosquitos', 'mosqitoes', 'mosquitos'],
 flush: ['flsh', 'flushh'], drain: ['drian', 'dran'], basin: ['besin', 'basen'], cupboard: ['cubboard', 'cupbord', 'cubord'], bench: ['bensh', 'bech'], table: ['tabel', 'tble'],
 stuck: ['stuk', 'stck'], noise: ['noice', 'nois'], smell: ['smel', 'smelll'], dirty: ['dirtyy', 'drty'], hostel: ['hstl', 'hostl'], classroom: ['class rm', 'clasroom', 'classrm'],
 library: ['libary', 'lib'], canteen: ['cantin', 'canteeen'], microwave: ['microwav', 'micro wave'], exhaust: ['exaust', 'exhust'], power: ['powr', 'pwr'], 
 monitor: ['moniter', 'monitr'], keyboard: ['keybord', 'kyboard'], printer: ['printr', 'priner'],
 cooling: ['coolng', 'cooling'], heating: ['heatng', 'hetaing'], spoiled: ['spoilt', 'spoild'], something: ['smthng', 'somthing'], problem: ['prob', 'prblm'], with: ['wid', 'wit'],
}).map(([word, forms]) => [word, halves(forms)]));

const NEAR = { q: 'wa', w: 'qes', e: 'wrd', r: 'etf', t: 'ryg', y: 'tuh', u: 'yij', i: 'uok', o: 'ipl', p: 'ol', a: 'qsz', s: 'adw', d: 'sfe', f: 'dgr', g: 'fht', h: 'gjy', j: 'hku', k: 'jli', l: 'ko', z: 'xa', x: 'zc', c: 'xv', v: 'cb', b: 'vn', n: 'bm', m: 'n' };
/** One keyboard slip: drop, double, swap with the next letter, hit a neighbouring key, or drop the vowels. */
function typo(word) {
 if (word.length < 4 || !/^[a-z]+$/i.test(word)) return word;
 const i = 1 + Math.floor(rand() * (word.length - 2)), op = rand();
 if (op < 0.25) return word.slice(0, i) + word.slice(i + 1);
 if (op < 0.45) return word.slice(0, i) + word[i] + word.slice(i);
 if (op < 0.65) return word.slice(0, i) + word[i + 1] + word[i] + word.slice(i + 2);
 if (op < 0.85) { const near = NEAR[word[i].toLowerCase()]; return near ? word.slice(0, i) + pick([...near]) + word.slice(i + 1) : word; }
 return word.length > 4 ? word[0] + word.slice(1).replace(/[aeiou]/g, '') : word;
}
const LEVELS = { clean: { short: 0, typo: 0, merge: 0 }, light: { short: 0.35, typo: 0.03, merge: 0 }, heavy: { short: 0.7, typo: 0.09, merge: 0.03 } };
/** Apply texting habits word by word, keeping punctuation and spacing. */
function texting(text, level, split) {
 const p = LEVELS[level];
 let out = text.replace(/[A-Za-z]+/g, (w) => {
  const forms = SPELLINGS[w.toLowerCase()]?.[split];
  if (forms?.length && chance(p.short)) return pick(forms);
  return chance(p.typo) ? typo(w) : w;
 });
 if (p.merge) out = out.replace(/([a-z]) ([a-z])/gi, (m, a, b) => chance(p.merge) ? a + b : m);
 return out;
}
const fill = (template, split) => template.replace(/\{(\w+)\}/g, (_, slot) => slot === 'time' ? pick(TIMES[split]) : PLACES[slot]());
function caseStyle(text) {
 const r = rand();
 if (r < 0.55) return text.toLowerCase();
 if (r < 0.65) return text[0].toUpperCase() + text.slice(1);
 if (r < 0.7) return text.toUpperCase();
 return text;
}

/** One realistic report from a base complaint. */
function variant(base, category, style, split) {
 const level = style === 'L' ? pick(['clean', 'clean', 'light']) : pick(['clean', 'clean', 'clean', 'light', 'light', 'light', 'light', 'heavy', 'heavy', 'heavy']);
 let text = fill(base, split);
 const plain = style !== 'S' && style !== 'L';
 if (plain && !base.includes('{time}') && chance(0.25)) text += ' ' + pick(TIMES[split]);
 if (plain && chance(0.22)) text += pick([', ', ' ', '. ', ' and ']) + consequence(category, base, split);
 text = texting(text, level, split);
 if (style !== 'L' && chance(0.3)) text = texting(pick(PREFIXES[split]), level, split) + text;
 if (style !== 'L' && chance(0.33)) text += texting(pick(SUFFIXES[split]), level, split);
 text = style === 'L' ? text : caseStyle(text);
 if (style !== 'L') text += pick(['', '', '', '', '.', '!!', '...', '?', ' !!!', '!']);
 if (chance(0.04)) text += pick([' 😡', ' 🙏', ' 😓', ' 🥵', ' 😤']);
 return text.replace(/\s+/g, ' ').trim();
}

/* ------------------------------------------------------------------ split by base complaint, then generate */
const VARIANTS = { train: 4, test: 3 };
// Two reports are the same wording when their letters and digits match, ignoring case, punctuation and spacing.
const key = (t) => t.toLowerCase().normalize('NFKD').replace(/[^a-z0-9]+/g, ' ').trim();
const rows = { train: [], test: [] }, seen = { train: new Set(), test: new Set() };
let baseId = 0;
for (const [category, styles] of Object.entries(BASES)) for (const [style, bases] of Object.entries(styles)) {
 // Stratified by style: a quarter of each style's bases (at least one when there are two or more) is held out.
 const order = shuffle(bases.map((b) => ({ b, id: `b${++baseId}` }))), nTest = bases.length >= 2 ? Math.max(1, Math.round(bases.length / 4)) : 0;
 order.forEach(({ b, id }, i) => {
  const split = i < nTest ? 'test' : 'train';
  for (let v = 0, tries = 0; v < VARIANTS[split] && tries < 40; tries++) {
   const text = variant(b, category, style, split), k = key(text);
   if (seen[split].has(k)) continue;
   seen[split].add(k); rows[split].push({ text, category, style: STYLE_NAMES[style], base: id }); v++;
  }
 });
}
// A test row whose words match a training row exactly is not new wording: drop it.
const before = rows.test.length;
rows.test = rows.test.filter((r) => !seen.train.has(key(r.text)));
const leaked = before - rows.test.length;

/* ------------------------------------------------------------------ write */
const root = new URL('../', import.meta.url);
const hard = parseCsv(readFileSync(new URL('data/complaints/hard.csv', root), 'utf8'));
mkdirSync(new URL('data/complaints/', root), { recursive: true });
writeFileSync(new URL('data/complaints/train.csv', root), toCsv(['text', 'category', 'style', 'base'], rows.train));
writeFileSync(new URL('data/complaints/test.csv', root), toCsv(['text', 'category', 'style', 'base'], rows.test));

const byLabel = (list, field = 'category') => { const m = {}; for (const r of list) (m[r[field]] ||= []).push(r.text); return m; };
const literal = (m) => '{\n' + Object.entries(m).map(([label, texts]) => ` ${JSON.stringify(label)}: [\n${texts.map((t) => '  ' + JSON.stringify(t)).join(',\n')},\n ],`).join('\n') + '\n}';
const bases = (split) => new Set(rows[split].map((r) => r.base)).size;
const header = (what) => `// Generated by scripts/build-complaint-dataset.mjs from ${what}. Do not edit by hand: change the script and run it again.\n// Synthetic complaints written for this project in the way students type; none is a real report. See data/complaints/README.md.\n\n`;
writeFileSync(new URL('lib/complaint-corpus.ts', root), header('data/complaints/train.csv') +
 `const TRAIN: Record<string, string[]> = ${literal(byLabel(rows.train))};\n\n` +
 `/** ${rows.train.length} synthetic campus complaints from ${bases('train')} base complaints: short forms, typos, Hindi, Kannada and Telugu words. */\n` +
 `export const REALISTIC_TRAIN: { text: string; label: string }[] = Object.entries(TRAIN).flatMap(([label, texts]) => texts.map(text => ({ text, label })));\n`);
writeFileSync(new URL('lib/complaint-testset.ts', root), header('data/complaints/test.csv and hard.csv') +
 `const UNSEEN: Record<string, string[]> = ${literal(byLabel(rows.test))};\n\n` +
 `const HARD: Record<string, string[]> = ${literal(byLabel(hard))};\n\n` +
 `const flat = (m: Record<string, string[]>) => Object.entries(m).flatMap(([label, texts]) => texts.map(text => ({ text, label })));\n` +
 `/** ${rows.test.length} generated complaints from ${bases('test')} base complaints the classifier never trains on. */\n` +
 `export const UNSEEN_TEST: { text: string; label: string }[] = flat(UNSEEN);\n` +
 `/** ${hard.length} hand-written hard cases: ambiguous wording, other languages, new words. */\n` +
 `export const HARD_TEST: { text: string; label: string }[] = flat(HARD);\n`);

const count = (list) => Object.fromEntries(Object.keys(BASES).map((c) => [c, list.filter((r) => r.category === c).length]));
console.log(`train: ${rows.train.length} rows from ${bases('train')} bases`, count(rows.train));
console.log(`test:  ${rows.test.length} rows from ${bases('test')} bases (${leaked} dropped as exact word matches of training rows)`, count(rows.test));
console.log(`hard:  ${hard.length} rows`, count(hard));
