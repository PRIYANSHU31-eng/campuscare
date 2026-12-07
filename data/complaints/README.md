# Campus complaint dataset

Training and test data for CampusCare's category classifier (`lib/algorithms.ts` § 2; method in [docs/ALGORITHMS.md](../../docs/ALGORITHMS.md) § 3; results in [docs/ALGORITHMS-EVALUATION.md](../../docs/ALGORITHMS-EVALUATION.md) § 1).

**Synthetic, not collected.** Every complaint here was written for this project. None came from a student or from the CampusCare pilot. The texts imitate how students write to a maintenance desk: short forms (*pls*, *nt*, *wrking*), typos, missing punctuation, capitals, Hindi, Kannada and Telugu words in Latin script (*pankha nahi chal raha*, *neeru barthilla*, *pani cheyyatledu*), and BMSIT place names taken from [docs/bmsit-campus-research.md](../../docs/bmsit-campus-research.md). Results on this data show how the classifier copes with that kind of writing. They are not a measurement on real complaints; the last section says how to make one.

## Files

| File | Rows | What it is |
|---|---|---|
| `train.csv` | 1,320 | Training set, generated from 330 base complaints |
| `test.csv` | 372 | *Unseen wording*: generated from 124 other base complaints, never trained on |
| `hard.csv` | 180 | Hard cases written by hand, 20 per category, before any model was run on them |

`train.csv` and `test.csv` have the columns `text`, `category`, `style` (english, casual, hinglish, kannada-english, telugu-english, short, long) and `base` (the base complaint the row came from). `hard.csv` has `text`, `category` and `why`, the trap each case was written to test (for example *gym suggests Gym equipment* for a broken fan in the gym).

The browser trains on `train.csv` through `lib/complaint-corpus.ts`, and loads `test.csv` and `hard.csv` from `lib/complaint-testset.ts` only when someone presses *Evaluate on held-out complaints* in Insights. Both modules are generated: after changing `scripts/build-complaint-dataset.mjs` or `hard.csv`, run

```
node scripts/build-complaint-dataset.mjs
node --test tests/algorithms.test.mjs
node scripts/evaluate-algorithms.mjs
```

The generator is seeded, so it writes the same files every time.

## How the generated sets were made

1. **Base complaints.** 454 short complaints, written by hand in seven styles: plain English, casual texting, Hinglish, Kannada-English, Telugu-English, very short (*lift stuck*), and long formal letters. Places are slots such as `{room}` or `{wash}`, filled from BMSIT-style names (*CSE lab 2*, *BSN block*, *boys hostel B block*, *girls washroom*).

   | Category | Base complaints | Train rows | Test rows | Hard cases |
   |---|---|---|---|---|
   | Electrical | 66 | 192 | 54 | 20 |
   | Plumbing | 57 | 160 | 51 | 20 |
   | Furniture | 52 | 152 | 42 | 20 |
   | Classroom technology | 53 | 156 | 42 | 20 |
   | Drinking water | 47 | 140 | 36 | 20 |
   | Appliances | 49 | 144 | 39 | 20 |
   | Lifts | 38 | 108 | 33 | 20 |
   | Gym equipment | 42 | 120 | 36 | 20 |
   | Other | 50 | 148 | 39 | 20 |

2. **Split before anything else.** Within each category and style, the bases are shuffled with a fixed seed and a quarter is set aside for testing. No variant of a test complaint is ever in training.
3. **Variants.** Each training base becomes 4 rows and each test base 3. A variant may add a duration (*since 2 days*), a consequence that fits the object (*floor is wet* for a leak, *cant see the board* for a light), a greeting or a sign-off (*sir pls*, *kindly do the needful*, *bega maadi*). Then it gets texting habits at one of three levels: clean (30%); light (40%: 35% of known words swapped for a short form, 3% of words with one keyboard slip); heavy (30%: 70%, 9%, and 3% of spaces dropped). Finally a case style (55% lower-case, 5% capitals), end punctuation, and sometimes an emoji.
4. **New wording around test complaints too.** Durations, greetings, sign-offs, consequences and short-form spellings are split between the two sets (alternate items of each list), so a test complaint's surrounding words are new as well as its content.
5. **No copies.** Duplicates are removed within each set, and any test row whose letters match a training row is dropped (none were).

## Labelling rules

Label a complaint by the thing that is faulty, not by where it is or what it causes.

| Category | Includes | Edge cases |
|---|---|---|
| Electrical | Building wiring, lights, ceiling and wall fans, switches, sockets, power supply, MCB, inverter | A light or fan inside a lift is Lifts; an exhaust fan is Appliances |
| Plumbing | Taps, pipes, drains, toilets, flushes, showers, washroom water supply, leaks from pipes or ceilings | A leaking water cooler is Drinking water; a leaking AC or geyser is Appliances |
| Furniture | Chairs, desks, benches, tables, cupboards, beds, racks, shelves, doors, hinges, handles, drawers | A bench in the gym is Gym equipment |
| Classroom technology | Projectors, screens, smart boards, speakers, microphones, computers, keyboards, printers, wifi and LAN | |
| Drinking water | Coolers, RO purifiers, dispensers, drinking water quality and availability | An *air* cooler is Appliances |
| Appliances | AC, fridge, microwave, geyser and water heater, washing machine, exhaust fan, induction stove, oven | |
| Lifts | Lifts and everything in them: doors, buttons, lights, fans, alarms, displays | |
| Gym equipment | Machines, weights, benches, mats and mirrors in the gym | |
| Other | Cleaning, garbage, pests and animals, paint, walls, tiles, windows and glass, gates and locks, signboards, roads | A dirty washroom is Other; a blocked one is Plumbing |

## Limits

- One author wrote the bases, the generator and the hard set, and later added Hindi, Kannada and Telugu words to the classifier's word list. Real students use words and spellings none of these contain. 10 of the 180 hard cases contain a word that was later added to the word list.
- The 372 test rows come from 124 bases, so they are 124 independent complaints, not 372.
- Hindi, Kannada and Telugu are transliterated as the author would type them; real spelling varies more.
- Category shares follow how many bases were written, not how often each fault happens.
- Each text is a single complaint. Real reports in CampusCare have a title, an item and a description, and sometimes describe two faults.

## Measuring on real complaints

The numbers that matter come from real text. Two ways to get them:

**1. The pilot's own complaints.** In CampusCare, open *Insights*, switch to *How it works*, choose the *Classifier* tab and press *Evaluate on held-out complaints*. Besides the two synthetic sets, it scores every complaint on the campus that was not rejected or merged, each predicted by a model that learnt from all the others (exact leave-one-out), and lists the ones it got wrong. It runs in the browser on what the signed-in staff member may already see.

**2. A short survey.** Ask students to describe problems in their own words, then score the classifier on the answers. A Google Form with three questions is enough:

1. *Describe one maintenance problem you have seen on campus, the way you would text it to a friend or the warden.* (paragraph, required)
2. *Which category fits it best?* (one choice: Electrical, Plumbing, Furniture, Classroom technology, Drinking water, Appliances, Lifts, Gym equipment, Other)
3. *Where was it?* (short answer, optional)

Say in the form that answers are used only to test the classifier, and do not ask for names, USNs or email addresses. Export the responses as CSV and run

```
node scripts/evaluate-classifier-csv.mjs responses.csv --out docs/REAL-COMPLAINTS-EVALUATION.md
```

The script finds the text and category columns by their headers (or take `--text` and `--category`), and reports the starter model, CampusCare as shipped, and CampusCare learning from the other responses, with each mistake listed. Fifty responses give an accuracy to within about ±5 points; the category each student picked is the label, so some disagreement is about labelling rather than the model.
