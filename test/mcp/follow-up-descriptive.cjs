#!/usr/bin/env node
// Own-tenant MCP acceptance for issue 295. Needs the Projects Tests fixture helpers.
'use strict';
const fs = require('node:fs');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const SDK = '/usr/local/lib/node_modules/origo-bc-mcp-server/node_modules/@modelcontextprotocol/sdk/dist/cjs/client/';
const { Client } = require(SDK + 'index.js');
const { StdioClientTransport } = require(SDK + 'stdio.js');
const connection = process.env.MCP_CONNECTION;
if (!connection) throw new Error('Set MCP_CONNECTION to your own tenant.');
const output = process.argv[2] || 'follow-up-descriptive-results.json';
const results = { tenant: connection, cases: [], cleanup: false };
const client = new Client({ name: 'follow-up-295', version: '1' });
async function call(name, args) {
  const r = await client.callTool({ name, arguments: args }, undefined, { timeout: 600000 });
  const text = r.content?.find(x => x.type === 'text')?.text;
  if (!text) throw new Error(name + ': no JSON response');
  // A refusal may append help after the leading JSON object.
  let depth = 0, quoted = false, escape = false;
  for (let i = text.indexOf('{'); i < text.length; i++) {
    const ch = text[i];
    if (quoted) { if (escape) escape = false; else if (ch === '\\') escape = true; else if (ch === '"') quoted = false; }
    else if (ch === '"') quoted = true;
    else if (ch === '{') depth++;
    else if (ch === '}' && --depth === 0) return JSON.parse(text.slice(text.indexOf('{'), i + 1));
  }
  throw new Error(name + ': invalid JSON response');
}
async function fixture(testFunction) {
  const r = await call('bc_dev_run_tests', { mode: 'local', tenant: connection, testCodeunit: '97198', testFunction, testIsolation: 'Disabled' });
  assert.equal(r.ok, true, testFunction + ' succeeded');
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
  let projectNo;
  try {
    await fixture('Mcp295SeedOwnedFixture');
    const projects = await records('Job', 'WHERE(Description=CONST(X295 MCP descriptive parts))', ['No.']);
    assert.equal(projects.length, 1);
    projectNo = projects[0].fields.No_ ?? projects[0].primaryKey.No_;
    assert.ok(projectNo?.startsWith('X87'), 'owned project');
    const view = `WHERE(Job No.=CONST(${projectNo}))`;
    for (const lcid of [1033, 1039]) {
      for (const [quantity, description] of [[2, 'Hose 3 m'], [1.5, 'Hose 3 m'], [1, 'Hose 3 m'], [2, 'X'.repeat(100)]]) {
        const expected = `${quantity} x ${description}`.slice(0, 100);
        const request = await invoke('Projects.FollowUp.Request', { projectNo, taskNo: '1000', description: 'X295 quantity preservation', items: [{ itemNo: projectNo, quantity: 1.5 }, { description, quantity }] }, lcid);
        assert.equal(request.status, 'Success');
        const data = { requestId: request.requestId, target: 'existingTask', taskNo: '1000' };
        const before = await records('Job Planning Line', view, ['Description', 'Quantity']);
        const preview = await invoke('Projects.FollowUp.Convert', { ...data, preview: true }, lcid);
        assert.equal(preview.status, 'Success');
        assert.equal(preview.created.planningLines[1].description, expected);
        assert.equal((await records('Job Planning Line', view, ['Description'])).length, before.length, 'preview rolls back');
        const converted = await invoke('Projects.FollowUp.Convert', data, lcid);
        assert.equal(converted.status, 'Success');
        assert.deepEqual(converted.created.planningLines, preview.created.planningLines);
        const stored = await records('Job Planning Line', `WHERE(Job No.=CONST(${projectNo}),Line No.=CONST(${converted.created.planningLines[1].lineNo}))`, ['Description', 'Quantity']);
        assert.equal(stored.length, 1);
        assert.equal(stored[0].fields.Description, expected);
        assert.equal(Number(stored[0].fields.Quantity), 0);
        assert.equal(converted.request.items[1].description, description);
        assert.equal(converted.request.items[1].quantity, quantity);
        assert.equal(converted.created.planningLines[0].quantity, 1.5);
        assert.equal(converted.created.planningLines[0].description, 'X Replacement valve');
        const retry = await invoke('Projects.FollowUp.Convert', data, lcid);
        assert.equal(retry.code, 'PreconditionFailed');
        assert.ok(retry.error && retry.nextStep, 'refusal and nextStep read back');
        results.cases.push({ lcid, quantity, descriptionLength: description.length, expected, status: 'PASS', refusal: retry.error, nextStep: retry.nextStep });
      }
      const help = await call('get_message_type_help', { messageType: 'Projects.FollowUp.Convert', chapters: ['notes'], lcid });
      assert.ok(JSON.stringify(help).includes('2 x Hose 3 m'));
      const catalogue = await call('list_message_types', { search: 'Projects.FollowUp.Convert', lcid });
      results.cases.push({ lcid, kind: 'help/catalogue', status: 'PASS', help: help.chapters, catalogue });
    }
    if (process.env.BIFROST_UI_SCRIPT) {
      const r = spawnSync(process.execPath, [process.env.BIFROST_UI_SCRIPT, projectNo], { stdio: 'pipe', env: process.env });
      assert.equal(r.status, 0, 'owned Web Client check: ' + r.stdout + r.stderr);
      results.ui = JSON.parse(r.stdout.toString());
    }
  } catch (e) {
    results.error = e.message;
    process.exitCode = 1;
  } finally {
    try {
      await fixture('Mcp295CleanupOwnedFixture');
      if (projectNo) {
        assert.equal((await records('Job', `WHERE(No.=CONST(${projectNo}))`, ['No.'])).length, 0);
        assert.equal((await records('Job Planning Line', `WHERE(Job No.=CONST(${projectNo}))`, ['Description'])).length, 0);
      }
      results.cleanup = true;
    } catch (e) { results.cleanupError = e.message; process.exitCode = 1; }
    fs.writeFileSync(output, JSON.stringify(results, null, 2));
    console.log(JSON.stringify({ passed: results.cases.filter(x => x.status === 'PASS').length, failed: results.error ? 1 : 0, cleanup: results.cleanup, error: results.error, cleanupError: results.cleanupError }));
    await client.close();
  }
})().catch(e => { console.error(e.message); process.exitCode = 1; });
