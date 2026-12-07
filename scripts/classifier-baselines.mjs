// The category classifier as it was before the campus-style dataset (90 seed reports, the original English word
// list, α = 1, words only), kept so every evaluation can show the change on the same data.
import { SEED_CORPUS, trainNaiveBayes } from '../lib/algorithms.ts';

export const STARTER_LEXICON = {
 Electrical: 'fan light bulb tube switch socket plug wire wiring power electric electricity mcb fuse spark shock voltage regulator panel current bulb led tripping',
 Plumbing: 'tap leak leaking pipe drain flush toilet washroom bathroom sink basin shower urinal clog blocked choked overflow sewage commode valve',
 Furniture: 'chair desk table bench cupboard wardrobe door hinge drawer bed shelf rack leg backrest seat wood broken furniture locker',
 'Classroom technology': 'projector screen hdmi cable computer pc laptop speaker microphone mic audio smart board wifi network internet printer display signal',
 'Drinking water': 'drinking cooler purifier ro dispenser filter bottle potable taste dirty cold water',
 Appliances: 'ac air conditioner refrigerator fridge microwave geyser heater washing machine exhaust oven stove induction cooling',
 Lifts: 'lift elevator stuck floor door button cabin alarm jerk',
 'Gym equipment': 'gym treadmill dumbbell weights bench press cycle rowing pulley machine plate pull bar exercise',
 Other: 'garbage dustbin paint wall tile glass window gate lock sign notice pigeon dog cleaning broom',
};

/** The starter model. It uses today's text handling; the code as it was scored 69.1% and 78.3% on the two test sets. */
export const trainStarter = () => trainNaiveBayes(SEED_CORPUS, 1, STARTER_LEXICON, 2, 0);
