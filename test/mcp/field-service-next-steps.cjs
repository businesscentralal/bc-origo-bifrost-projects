#!/usr/bin/env node
// Own-tenant MCP acceptance for issue 294. Needs the Projects Tests fixture helpers.
'use strict';
const fs = require('node:fs');
const assert = require('node:assert/strict');
const SDK = '/usr/local/lib/node_modules/origo-bc-mcp-server/node_modules/@modelcontextprotocol/sdk/dist/cjs/client/';
const { Client } = require(SDK + 'index.js');
const { StdioClientTransport } = require(SDK + 'stdio.js');
const connection = process.env.MCP_CONNECTION;
if (!connection) throw new Error('Set MCP_CONNECTION to your own tenant.');
const output = process.argv[2] || 'field-service-next-steps-results.json';
const results = { tenant: connection, cases: [], cleanup: false };
const client = new Client({ name: 'field-service-294', version: '1' });

async function call(name, args) {
  const r = await client.callTool({ name, arguments: args }, undefined, { timeout: 600000 });
  const text = r.content?.find(x => x.type === 'text')?.text;
  if (!text) throw new Error(name + ': no JSON response');
  // Refusals can append help after the leading JSON object.
  let depth = 0, quoted = false, escape = false;
  const start = text.indexOf('{');
  for (let i = start; i < text.length && start >= 0; i++) {
    const ch = text[i];
    if (quoted) { if (escape) escape = false; else if (ch === '\\') escape = true; else if (ch === '"') quoted = false; }
    else if (ch === '"') quoted = true;
    else if (ch === '{') depth++;
    else if (ch === '}' && --depth === 0) return JSON.parse(text.slice(start, i + 1));
  }
  throw new Error(name + ': invalid JSON response');
}
async function fixture(testFunction) {
  const r = await call('bc_dev_run_tests', { mode: 'local', tenant: connection, testCodeunit: '97184', testFunction, testIsolation: 'Disabled' });
  assert.equal(r.ok, true, testFunction + ': ' + JSON.stringify(r.failures));
  assert.equal(r.passed, 1);
  assert.equal(r.failed, 0);
}
async function records(table, filter, fields) {
  const r = await call('get_records', { table, filter, fields, take: 100 });
  assert.ok(Array.isArray(r.records), 'records response');
  return r.records;
}
async function invoke(type, data, lcid) {
  return call('invoke_message_type', { type, data, lcid });
}

(async () => {
  await client.connect(new StdioClientTransport({ command: 'node', args: ['/workspace/tools/origo-mcp.cjs', connection], stderr: 'ignore' }), { timeout: 300000 });
  const englishHelp = new Map();
  const englishRefusal = new Map();
  try {
    for (const lcid of [1033, 1039]) {
      for (const type of ['Projects.MyDay.Get', 'Projects.VisitBrief.Get']) {
        let resourceNo, projectNo;
        try {
          await fixture('Mcp294SeedOwnedFixture');
          const resources = await records('Resource', 'WHERE(Name=CONST(X294 MCP next steps))', ['No.']);
          assert.equal(resources.length, 1);
          resourceNo = resources[0].fields.No_ ?? resources[0].primaryKey.No_;
          assert.ok(resourceNo?.startsWith('X82'), 'own synthetic resource');
          projectNo = resourceNo + '1';
          const data = { resourceNo };
          if (type === 'Projects.VisitBrief.Get') Object.assign(data, { projectNo, taskNo: 'X1' });
          const response = await invoke(type, data, lcid);
          assert.equal(response.status, 'Success');
          assert.equal(response.nextSteps.length, type === 'Projects.MyDay.Get' ? 2 : 1);
          if (type === 'Projects.MyDay.Get') assert.equal(response.visits.length, 3, 'duplicate planning row stays visible');
          const before = await invoke('Projects.MyTimeSheet.Get', { timeSheetNo: resourceNo }, lcid);
          assert.equal(before.status, 'Success');
          assert.equal(before.timeSheets[0].lines.length, 0, 'read writes nothing');
          for (const step of response.nextSteps) {
            assert.equal(step.type, 'Projects.MyTimeSheetLine.Set');
            assert.deepEqual(Object.keys(step.parameters).sort(), ['lines', 'timeSheetNo']);
            assert.equal(step.parameters.lines.length, 1);
            assert.deepEqual(Object.keys(step.parameters.lines[0]).sort(), ['projectNo', 'taskNo', 'type']);
            const written = await invoke(step.type, step.parameters, lcid);
            assert.equal(written.status, 'Success', JSON.stringify(written));
            assert.equal(written.lines[0].totalHours, 0);
          }
          const after = await invoke('Projects.MyTimeSheet.Get', { timeSheetNo: resourceNo }, lcid);
          assert.equal(after.status, 'Success');
          assert.equal(after.timeSheets[0].lines.length, response.nextSteps.length);
          for (const line of after.timeSheets[0].lines) {
            assert.equal(line.totalHours, 0);
            assert.deepEqual(line.days, []);
          }
          const reread = await invoke(type, data, lcid);
          assert.equal(reread.status, 'Success');
          assert.deepEqual(reread.nextSteps, []);
          const invalid = type === 'Projects.MyDay.Get' ? { ...data, date: 42 } : { ...data, taskNo: 'XUNKNOWN' };
          const refusal = await invoke(type, invalid, lcid);
          assert.equal(refusal.code, type === 'Projects.MyDay.Get' ? 'InvalidParameterFormat' : 'RecordNotFound');
          assert.ok(refusal.error && refusal.nextStep, 'localized refusal and nextStep read back');
          if (lcid === 1033) englishRefusal.set(type, refusal.nextStep);
          else assert.notEqual(refusal.nextStep, englishRefusal.get(type), 'Icelandic nextStep');
          const help = await call('get_message_type_help', { messageType: type, chapters: ['overview', 'parameters', 'response', 'errors', 'notes'], lcid });
          const catalogue = await call('list_message_types', { search: type, lcid });
          assert.ok(help.chapters, 'help chapters read back');
          if (lcid === 1033) englishHelp.set(type, help.chapters);
          else assert.deepEqual(help.chapters, englishHelp.get(type), 'help stays English');
          results.cases.push({ type, lcid, status: 'PASS', stepsDispatched: response.nextSteps.length, refusal: { code: refusal.code, error: refusal.error, nextStep: refusal.nextStep }, catalogue, help: help.chapters });
        } finally {
          await fixture('Mcp294CleanupOwnedFixture');
          if (resourceNo) {
            assert.equal((await records('Resource', `WHERE(No.=CONST(${resourceNo}))`, ['No.'])).length, 0);
            assert.equal((await records('Job', `WHERE(No.=FILTER(${resourceNo}*))`, ['No.'])).length, 0);
            const removed = await invoke('Projects.MyTimeSheet.Get', { timeSheetNo: resourceNo }, lcid);
            assert.equal(removed.code, 'RecordNotFound');
          }
        }
      }
    }
    results.cleanup = true;
  } catch (e) {
    results.error = e.message;
    process.exitCode = 1;
  } finally {
    fs.writeFileSync(output, JSON.stringify(results, null, 2));
    await client.close();
    console.log(JSON.stringify({ tenant: connection, passed: results.cases.length, cleanup: results.cleanup, error: results.error }));
  }
})().catch(e => { console.error(e.message); process.exitCode = 1; });
