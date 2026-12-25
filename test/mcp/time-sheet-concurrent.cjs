#!/usr/bin/env node
// Issue 172 round 4 question 5: two independent MCP server processes (two BC sessions) call
// Projects.TimeSheet.TransferToJournal for the same source day into two different journal batches at the same time.
// Own-tenant acceptance harness, not part of CI. Usage: MCP_CONNECTION=<tenant> node time-sheet-concurrent.cjs [outFile]
// Needs the Projects Tests app (97147 seed/cleanup helpers) and Foundation Tests (Test.Eula.Set) on the tenant.
'use strict';
const fs = require('node:fs');
const SDK = '/usr/local/lib/node_modules/origo-bc-mcp-server/node_modules/@modelcontextprotocol/sdk/dist/cjs/client/';
const { Client } = require(SDK + 'index.js');
const { StdioClientTransport } = require(SDK + 'stdio.js');
const TESTS_APP = 'f8c2c4ed-28c1-4a34-af45-61d25968298b';
const TYPE = 'Projects.TimeSheet.TransferToJournal';
const conn = process.env.MCP_CONNECTION;
if (!conn) throw new Error('Set MCP_CONNECTION to your own tenant, for example w129-48.');
const out = process.argv[2] || 'concurrent-results.json';

async function open() {
  const c = new Client({ name: 'ts-concurrent', version: '1' });
  await c.connect(new StdioClientTransport({ command: 'node', args: ['/workspace/tools/origo-mcp.cjs', conn], stderr: 'ignore' }), { timeout: 300000 });
  return c;
}
// A tool result is {content:[{type:'text',text:'<JSON>'}]}. A refusal sets isError and carries the JSON object followed by
// plain help text, so the leading JSON object is parsed on its own. Non-JSON text is a transport/validation failure.
function leadingJson(text) {
  let depth = 0, inStr = false, esc = false;
  for (let i = 0; i < text.length; i++) {
    const ch = text[i];
    if (inStr) { if (esc) esc = false; else if (ch === '\\') esc = true; else if (ch === '"') inStr = false; continue; }
    if (ch === '"') inStr = true; else if (ch === '{') depth++; else if (ch === '}' && --depth === 0) return JSON.parse(text.slice(text.indexOf('{'), i + 1));
  }
  throw new Error('no JSON object');
}
async function call(c, name, args) {
  const r = await c.callTool({ name, arguments: args }, undefined, { timeout: 600000 });
  const text = r && r.content && r.content[0] && r.content[0].text;
  if (typeof text !== 'string') throw new Error(`${name}: no content[0].text`);
  try { return leadingJson(text); } catch { throw new Error(`${name} ${r.isError ? 'transport/validation failure' : 'result is not JSON'}: ${text.slice(0, 300)}`); }
}
async function records(c, table, filter, fields) {
  const b = await call(c, 'get_records', { table, filter, fields, take: 100 });
  if (b.status === 'Error' || !Array.isArray(b.records)) throw new Error(`get_records ${table} failed: ${JSON.stringify(b).slice(0, 300)}`);
  return b;
}
async function runFixture(c, fn) {
  const r = await call(c, 'bc_dev_run_tests', { extensionId: TESTS_APP, testCodeunit: '97147', testFunction: fn, testIsolation: 'Disabled', mode: 'local', tenant: conn });
  if (!r.ok || r.passed !== 1 || r.failed) throw new Error(`fixture ${fn} failed: ${JSON.stringify(r).slice(0, 300)}`);
}
const lineCount = async (c, sheet) => {
  const b = await records(c, 'Job Journal Line', `WHERE(Time Sheet No.=CONST(${sheet}))`, ['Time Sheet No.', 'Journal Template Name', 'Journal Batch Name']);
  for (const r of b.records) if (r.fields.TimeSheetNo_ !== sheet) throw new Error('get_records ignored the filter: row for another time sheet returned');
  return { n: b.noOfRecords, rows: b.records.map(r => `${r.fields.JournalTemplateName ?? r.primaryKey.JournalTemplateName}/${r.fields.JournalBatchName ?? r.primaryKey.JournalBatchName}`) };
};
const created = r => (r && Number.isInteger(r.created) ? r.created : (r.status === 'Error' ? 0 : NaN));

(async () => {
  const admin = await open(), a = await open(), b = await open();
  const results = []; let failed = false;
  const check = (c, ok, msg) => { c.checks.push({ ok: !!ok, msg }); if (!ok) failed = true; };
  try {
    await runFixture(admin, 'Mcp172CleanupOwnedFixture');
    for (const lcid of [1033, 1039]) for (const withCount of [false, true]) {
      const c = { lcid, withExpectedCount: withCount, checks: [] };
      await runFixture(admin, 'Mcp172CleanupOwnedFixture');
      await runFixture(admin, 'Mcp172SeedConcurrent');
      const bt = await records(admin, 'Job Journal Batch', 'WHERE(Description=FILTER(W7TS172-X*))', ['Description']);
      if (bt.noOfRecords !== 2) throw new Error(`seed produced ${bt.noOfRecords} batches, expected 2`);
      const sheet = bt.records[0].fields.Description.split(':')[1];
      const batches = bt.records.map(r => ({ journalTemplate: r.primaryKey.JournalTemplateName, journalBatch: r.primaryKey.Name }));
      const req = x => ({ ...x, timeSheetNo: sheet, ...(withCount ? { expectedCount: 1 } : {}) });
      check(c, (await lineCount(admin, sheet)).n === 0, 'no journal line before the race');
      // The race: both calls start together on two independent sessions.
      const [ra, rb] = await Promise.all([
        call(a, 'invoke_message_type', { type: TYPE, data: req(batches[0]), lcid }),
        call(b, 'invoke_message_type', { type: TYPE, data: req(batches[1]), lcid })]);
      const after = await lineCount(admin, sheet);
      c.responses = [ra, rb]; c.persisted = after;
      check(c, after.n <= 1, `at most one persisted line for the source day across both batches (found ${after.n})`);
      check(c, after.n === 1, 'the source day is transferred once (one line persisted)');
      const created1 = [ra, rb].filter(r => r.status !== 'Error' && created(r) === 1);
      check(c, created1.length === 1, `exactly one call reports the line created (${created1.length})`);
      const loserIdx = created1.length === 1 ? ([ra, rb].indexOf(created1[0]) === 0 ? 1 : 0) : -1;
      if (loserIdx >= 0) {
        const loser = [ra, rb][loserIdx], winnerBatch = batches[1 - loserIdx];
        if (withCount) {
          check(c, loser.status === 'Error', 'with expectedCount the other call is refused atomically');
          check(c, !after.rows.includes(`${batches[loserIdx].journalTemplate}/${batches[loserIdx].journalBatch}`), 'the refused call left no line in its batch');
        } else {
          check(c, loser.status !== 'Error' && created(loser) === 0, 'without expectedCount the other call creates nothing');
          check(c, JSON.stringify(loser).includes(winnerBatch.journalTemplate), 'the skipped source names the other batch');
        }
        // Retry with the corrected count: nothing left to create, still one persisted line.
        const retry = await call([a, b][loserIdx], 'invoke_message_type', { type: TYPE, data: { ...batches[loserIdx], timeSheetNo: sheet, ...(withCount ? { expectedCount: 0 } : {}) }, lcid });
        c.retry = retry;
        check(c, retry.status !== 'Error' && created(retry) === 0, 'the retry creates nothing');
        check(c, (await lineCount(admin, sheet)).n === 1, 'still exactly one persisted line after the retry');
      }
      results.push(c);
      console.log(`lcid ${lcid} expectedCount=${withCount}: persisted ${after.n}, ` + c.checks.map(k => (k.ok ? 'PASS ' : 'FAIL ') + k.msg).join(' | '));
    }
  } finally {
    try { await runFixture(admin, 'Mcp172CleanupOwnedFixture'); } catch (e) { console.error('cleanup failed: ' + e.message); failed = true; }
    fs.writeFileSync(out, JSON.stringify({ tenant: conn, cases: results, failed }, null, 1));
    await Promise.allSettled([admin.close(), a.close(), b.close()]);
  }
  process.exitCode = failed ? 1 : 0;
})().catch(e => { console.error(e.message); process.exit(2); });
