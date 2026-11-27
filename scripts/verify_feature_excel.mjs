import assert from 'node:assert/strict';
import path from 'node:path';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const ExcelJS = require('../tools/node_modules/exceljs/excel.js');

const ROOT_DIR = 'C:\\Users\\Levent\\.gemini\\antigravity\\scratch\\etk800_ev';
const XLSX_PATH = path.join(ROOT_DIR, 'ETK800_EV_Ozellik_Listesi.xlsx');

async function verify() {
  const wb = new ExcelJS.Workbook();
  await wb.xlsx.readFile(XLSX_PATH);

  const expectedSheets = [
    'Özet & Nasıl Kullanılır',
    'Özellik Listesi',
    'Hazır Araç (.pc) Fikirleri',
    'Percheron Dersleri & Eşleme',
    '_Listeler',
  ];
  const actualSheets = wb.worksheets.map((ws) => ws.name);
  assert.deepEqual(actualSheets, expectedSheets, `Sheet list mismatch: ${actualSheets.join(', ')}`);

  // Hidden list sheet
  const wsLists = wb.getWorksheet('_Listeler');
  assert.equal(wsLists.state, 'veryHidden', '_Listeler should be veryHidden');
  const listVals = [1, 2, 3, 4].map((r) => wsLists.getCell(`A${r}`).value);
  assert.deepEqual(listVals, ['Olsun', 'Olmasın', 'Şu an değil', 'Tartışalım']);

  // Sheet 2: Özellik Listesi (rows 4..139 = 136 items)
  const wsFeatures = wb.getWorksheet('Özellik Listesi');
  const ids = new Set();
  const categories = new Set();
  let turkishCharsFound = new Set();
  const turkishChars = ['ğ', 'ü', 'ş', 'ı', 'İ', 'ö', 'ç', 'Ğ', 'Ü', 'Ş', 'Ö', 'Ç'];

  for (let r = 4; r <= 139; r++) {
    for (let c = 1; c <= 11; c++) {
      const val = wsFeatures.getCell(r, c).value;
      assert.ok(val !== null && val !== undefined && String(val).trim() !== '', `Missing cell at Özellik Listesi R${r}C${c}`);
      const str = String(val);
      for (const ch of turkishChars) {
        if (str.includes(ch)) turkishCharsFound.add(ch);
      }
    }
    const id = String(wsFeatures.getCell(r, 1).value);
    assert.ok(!ids.has(id), `Duplicate ID: ${id}`);
    ids.add(id);
    categories.add(String(wsFeatures.getCell(r, 2).value));

    const decCell = wsFeatures.getCell(r, 12);
    const noteCell = wsFeatures.getCell(r, 13);
    assert.equal(decCell.value, null, `Row ${r} decision should be empty`);
    assert.equal(noteCell.value, null, `Row ${r} note should be empty`);
    assert.ok(decCell.dataValidation && decCell.dataValidation.type === 'list', `Row ${r} missing list dataValidation`);
    const fStr = String(decCell.dataValidation.formulae?.[0] || '');
    assert.ok(
      fStr.includes('_Listeler!$A$1:$A$4'),
      `Row ${r} unexpected dataValidation formula: ${fStr}`
    );
  }
  assert.equal(ids.size, 136, 'Expected 136 unique feature IDs');
  assert.equal(categories.size, 13, `Expected 13 categories, got ${categories.size}`);
  for (const reqCh of ['ğ', 'ü', 'ş', 'ı', 'İ', 'ö', 'ç']) {
    assert.ok(turkishCharsFound.has(reqCh), `Turkish char missing: ${reqCh}`);
  }
  assert.equal(wsFeatures.getCell(140, 1).value, null, 'Unexpected extra row at 140 in Özellik Listesi');

  // Sheet 3: Hazır Araç (.pc) Fikirleri (rows 4..19 = 16 configs)
  const wsConfigs = wb.getWorksheet('Hazır Araç (.pc) Fikirleri');
  const codes = new Set();
  for (let r = 4; r <= 19; r++) {
    for (let c = 1; c <= 8; c++) {
      const val = wsConfigs.getCell(r, c).value;
      assert.ok(val !== null && val !== undefined && String(val).trim() !== '', `Missing cell at Configs R${r}C${c}`);
    }
    const code = String(wsConfigs.getCell(r, 1).value);
    assert.ok(!codes.has(code), `Duplicate config code: ${code}`);
    codes.add(code);

    const decCell = wsConfigs.getCell(r, 9);
    assert.equal(decCell.value, null, `Config row ${r} decision should be empty`);
    assert.equal(wsConfigs.getCell(r, 10).value, null, `Config row ${r} note should be empty`);
    assert.ok(decCell.dataValidation && decCell.dataValidation.type === 'list', `Config row ${r} missing list dataValidation`);
    const fStr = String(decCell.dataValidation.formulae?.[0] || '');
    assert.ok(fStr.includes('_Listeler!$A$1:$A$4'), `Config row ${r} unexpected dataValidation formula: ${fStr}`);
  }
  assert.equal(codes.size, 16, 'Expected 16 unique config codes');
  assert.equal(wsConfigs.getCell(20, 1).value, null, 'Unexpected extra row at 20 in Configs');

  // Sheet 4: Percheron Dersleri & Eşleme (rows 4..18 = 15 rows)
  const wsLessons = wb.getWorksheet('Percheron Dersleri & Eşleme');
  for (let r = 4; r <= 18; r++) {
    for (let c = 1; c <= 4; c++) {
      const val = wsLessons.getCell(r, c).value;
      assert.ok(val !== null && val !== undefined && String(val).trim() !== '', `Missing cell at Lessons R${r}C${c}`);
    }
  }
  assert.equal(wsLessons.getCell(19, 1).value, null, 'Unexpected extra row at 19 in Lessons');

  // Sheet 1: Summary formulas check
  const wsSummary = wb.getWorksheet('Özet & Nasıl Kullanılır');
  const b12 = wsSummary.getCell('B12').value;
  assert.equal(b12.formula, "COUNTA('Özellik Listesi'!A4:A139)");
  assert.equal(b12.result, 136);

  const f12 = wsSummary.getCell('F12').value;
  assert.equal(f12.formula, "COUNTA('Hazır Araç (.pc) Fikirleri'!A4:A19)");
  assert.equal(f12.result, 16);

  const b34 = wsSummary.getCell('B34').value;
  assert.equal(b34.formula, 'SUM(B21:B33)');
  assert.equal(b34.result, 136);

  for (let r = 21; r <= 33; r++) {
    const fCell = wsSummary.getCell(`B${r}`).value;
    assert.ok(fCell && fCell.formula && fCell.formula.includes('$B$4:$B$139'), `Row ${r} summary formula mismatch: ${fCell?.formula}`);
  }

  console.log('VERIFICATION PASSED:');
  console.log(`- Sheets (${actualSheets.length}): ${actualSheets.join(' | ')}`);
  console.log(`- Features: ${ids.size} unique IDs across ${categories.size} categories`);
  console.log(`- Config Ideas: ${codes.size} unique codes`);
  console.log(`- Percheron Lessons: 15 rows`);
  console.log(`- Turkish characters verified: ${Array.from(turkishCharsFound).join(', ')}`);
}

verify().catch((err) => {
  console.error('VERIFICATION FAILED:', err);
  process.exit(1);
});
