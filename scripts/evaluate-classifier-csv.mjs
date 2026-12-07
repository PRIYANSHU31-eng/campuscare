// Measure the category classifier on real complaints from a CSV file: a survey export, or complaints copied from
// the pilot. Nothing is uploaded anywhere; the file is read locally.
//   node scripts/evaluate-classifier-csv.mjs responses.csv
//   node scripts/evaluate-classifier-csv.mjs responses.csv --text "Describe the problem" --category "Category" --out docs/REAL-COMPLAINTS-EVALUATION.md
// The text column defaults to the first header that mentions describe, complaint, problem, issue or text; the
// category column to the first that mentions category. Category names match without case and by their start
// ("classroom tech" → Classroom technology). Rows with no text or an unknown category are skipped and counted.
import { readFileSync, writeFileSync } from 'node:fs';
import { parseCsv } from './csv.mjs';
import { trainStarter } from './classifier-baselines.mjs';
import { SEED_CORPUS, trainNaiveBayes, scoreClassifier, evaluateClassifier } from '../lib/algorithms.ts';
import { REALISTIC_TRAIN } from '../lib/complaint-corpus.ts';
import { categories } from '../lib/domain.ts';

const args = process.argv.slice(2), file = args.find((a, i) => !a.startsWith('--') && !args[i - 1]?.startsWith('--'));
const option = (name) => { const i = args.indexOf(`--${name}`); return i >= 0 ? args[i + 1] : undefined; };
if (!file) { console.error('Usage: node scripts/evaluate-classifier-csv.mjs responses.csv [--text column] [--category column] [--out report.md]'); process.exit(1); }

const rows = parseCsv(readFileSync(file, 'utf8'));
const headers = Object.keys(rows[0] || {});
const textColumn = option('text') || headers.find((h) => /describe|complaint|problem|issue|text/i.test(h));
const categoryColumn = option('category') || headers.find((h) => /categor/i.test(h));
if (!textColumn || !categoryColumn) { console.error(`Could not find the text and category columns in: ${headers.join(', ')}. Name them with --text and --category.`); process.exit(1); }
const toCategory = (value) => { const v = value.trim().toLowerCase(); return v && categories.find((c) => c.toLowerCase() === v || c.toLowerCase().startsWith(v) || v.startsWith(c.toLowerCase())); };

let blank = 0; const unknown = new Map(), real = [];
for (const r of rows) {
 const text = (r[textColumn] || '').trim(), label = toCategory(r[categoryColumn] || '');
 if (!text) { blank++; continue; }
 if (!label) { unknown.set(r[categoryColumn], (unknown.get(r[categoryColumn]) || 0) + 1); continue; }
 real.push({ text, label });
}
if (!real.length) { console.error('No usable rows.'); process.exit(1); }

const pc = (x) => (100 * x).toFixed(1) + '%', f2 = (x) => x.toFixed(2);
const base = [...SEED_CORPUS, ...REALISTIC_TRAIN];
const starter = scoreClassifier(trainStarter(), real);
const campusCare = scoreClassifier(trainNaiveBayes(base), real);
// What the app does as complaints are confirmed: each real complaint predicted by a model that also learnt from all the others.
const learning = evaluateClassifier([...base, ...real], undefined, undefined, undefined, undefined, (i) => i >= base.length);

const out = [];
const md = (line = '') => { out.push(line); console.log(line); };
const table = (head, body) => { md('| ' + head.join(' | ') + ' |'); md('|' + head.map(() => '---').join('|') + '|'); for (const r of body) md('| ' + r.join(' | ') + ' |'); md(); };
md('# Category classifier on real complaints');
md();
const rowsText = (n) => `${n} ${n === 1 ? 'row' : 'rows'}`;
md(`Source: \`${file.split(/[\\/]/).pop()}\`, text column "${textColumn}", category column "${categoryColumn}". ${real.length} complaints used; ${rowsText(blank)} had no text and ${rowsText([...unknown.values()].reduce((a, b) => a + b, 0))} an unknown category${unknown.size ? ` (${[...unknown.keys()].map((k) => `"${k}"`).join(', ')})` : ''}. The category is the one each respondent chose, so some disagreement is labelling, not the model.`);
md();
table(['Model', 'Accuracy', 'Top 2', 'Macro F1'], [
 ['Starter (before the campus-style dataset)', pc(starter.accuracy), pc(starter.top2), f2(starter.macroF1)],
 ['CampusCare as shipped (seed reports and campus-style dataset)', pc(campusCare.accuracy), pc(campusCare.top2), f2(campusCare.macroF1)],
 ['CampusCare learning from these complaints too (leave-one-out)', pc(learning.accuracy), pc(learning.top2), f2(learning.macroF1)],
]);
const se = Math.sqrt(campusCare.accuracy * (1 - campusCare.accuracy) / real.length);
md(`With ${real.length} complaints, an accuracy carries a standard error of about ${(100 * se).toFixed(1)} points.`);
md();
md('Per category, CampusCare as shipped:');
md();
table(['Category', 'Complaints', 'Precision', 'Recall', 'F1'], campusCare.perClass.map((c) => [c.label, String(c.support), f2(c.precision), f2(c.recall), f2(c.f1)]));
if (campusCare.mistakes.length) {
 md('Complaints it got wrong:');
 md();
 table(['Complaint', 'Chosen category', 'Suggested'], campusCare.mistakes.map((m) => ['*' + m.text.replace(/\|/g, '/').replace(/\s+/g, ' ').slice(0, 160) + '*', m.label, `${m.guess} (${pc(m.probability)})`]));
}
const target = option('out');
if (target) { writeFileSync(target, out.join('\n') + '\n'); console.error(`\nWrote ${target}`); }
