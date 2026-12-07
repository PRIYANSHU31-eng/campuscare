// Minimal RFC 4180 CSV reading and writing for the complaint datasets (quoted cells, doubled quotes, CRLF or LF).

/** Parse CSV text into objects keyed by the header row. Blank lines are skipped. */
export function parseCsv(text) {
 const rows = []; let row = [], cell = '', quoted = false;
 const end = () => { row.push(cell); cell = ''; if (row.some((c) => c.trim() !== '')) rows.push(row); row = []; };
 for (let i = 0; i < text.length; i++) {
  const ch = text[i];
  if (quoted) { if (ch === '"' && text[i + 1] === '"') { cell += '"'; i++; } else if (ch === '"') quoted = false; else cell += ch; }
  else if (ch === '"') quoted = true;
  else if (ch === ',') { row.push(cell); cell = ''; }
  else if (ch === '\n' || ch === '\r') { if (ch === '\r' && text[i + 1] === '\n') i++; end(); }
  else cell += ch;
 }
 if (cell !== '' || row.length) end();
 const [head = [], ...body] = rows;
 const keys = head.map((h) => h.replace(/^﻿/, '').trim());
 return body.map((r) => Object.fromEntries(keys.map((k, i) => [k, (r[i] ?? '').trim()])));
}

/** Write objects as CSV with the given columns. */
export function toCsv(columns, rows) {
 const cell = (v) => /[",\r\n]/.test(v) ? `"${v.replace(/"/g, '""')}"` : v;
 return [columns.join(','), ...rows.map((r) => columns.map((c) => cell(String(r[c] ?? ''))).join(','))].join('\n') + '\n';
}
