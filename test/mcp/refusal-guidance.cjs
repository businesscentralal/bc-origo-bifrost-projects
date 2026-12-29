#!/usr/bin/env node
// Issue 304: own-tenant bilingual refusal evidence with synthetic fixtures and unconditional cleanup.
// Usage: MCP_CONNECTION=<own tenant> node test/mcp/refusal-guidance.cjs <results.json>
'use strict';
const fs = require('node:fs');
const assert = require('node:assert/strict');
const SDK = '/usr/local/lib/node_modules/origo-bc-mcp-server/node_modules/@modelcontextprotocol/sdk/dist/cjs/client/';
const { Client } = require(SDK + 'index.js');
const { StdioClientTransport } = require(SDK + 'stdio.js');
const tenant = process.env.MCP_CONNECTION;
if (!tenant) throw new Error('Set MCP_CONNECTION to your own test tenant.');
const out = process.argv[2] || 'refusal-guidance-results.json';
const prefix = 'XW1304-';
function leadingJson(text) {
  let depth = 0, quoted = false, escaped = false;
  for (let i = text.indexOf('{'); i < text.length; i++) {
    const ch = text[i];
    if (quoted) { if (escaped) escaped = false; else if (ch === '\\') escaped = true; else if (ch === '"') quoted = false; continue; }
    if (ch === '"') quoted = true;
    else if (ch === '{') depth++;
    else if (ch === '}' && --depth === 0) return JSON.parse(text.slice(text.indexOf('{'), i + 1));
  }
  throw new Error('Tool did not return JSON.');
}
(async () => {
  const client = new Client({ name: 'projects-304-refusals', version: '1' });
  await client.connect(new StdioClientTransport({ command: 'node', args: ['/workspace/tools/origo-mcp.cjs', tenant], stderr: 'ignore' }), { timeout: 300000 });
  const result = { tenant, cases: [], help: [], cleanup: [], guardOrApprovalChanged: false };
  let originalSetup, created = false;
  const call = async (name, args) => {
    const r = await client.callTool({ name, arguments: args }, undefined, { timeout: 180000 });
    return leadingJson(r.content.find(c => c.type === 'text').text);
  };
  const invoke = (type, data, lcid = 1033) => call('invoke_message_type', { type, data, lcid });
  const success = r => { assert.equal(r.status, 'Success', r.error || JSON.stringify(r)); return r; };
  const set = async (tableName, fields) => success(await invoke('Test.Records.Set', { tableName, records: fields.map(fields => ({ fields })) }));
  const read = async (table, filter, fields) => {
    const r = await call('get_records', { table, filter, fields, take: 100 });
    assert.ok(Array.isArray(r.records), r.error || JSON.stringify(r)); return r.records;
  };
  const remove = async (tableName, tableView) => {
    const r = success(await invoke('Test.Records.Delete', { tableName, tableView }));
    result.cleanup.push({ table: tableName, deleted: r.deleted });
  };
  const check = async (lcid, type, data, parameter, received, enError, isError, enStep, isStep, code = 'RecordNotFound') => {
    const r = await invoke(type, data, lcid);
    result.cases.push({ lcid, type, data, response: Object.fromEntries(['status', 'code', 'error', 'parameter', 'received', 'expected', 'nextStep'].filter(k => k in r).map(k => [k, r[k]])) });
    assert.equal(r.status, 'Error'); assert.equal(r.code, code); assert.equal(r.parameter, parameter);
    if (received !== undefined) assert.equal(r.received, received);
    assert.equal(r.error, lcid === 1039 ? isError : enError);
    assert.equal(r.nextStep, lcid === 1039 ? isStep : enStep);
    return r;
  };
  try {
    for (const type of ['Projects.TimeSheet.Reject', 'Projects.TimeSheet.Approve', 'Projects.TimeSheet.Create', 'Projects.ProjectArchive.Get', 'Projects.Project.Archive']) {
      for (const lcid of [1033, 1039]) {
        const h = await call('get_message_type_help', { messageType: type, lcid });
        assert.ok(h.catalogue && h.chapters, JSON.stringify(h));
        if (lcid === 1039) {
          const english = result.help.find(x => x.type === type && x.lcid === 1033);
          assert.notEqual(h.catalogue.description, english.description, 'Catalogue description is Icelandic.');
          assert.deepEqual(h.chapters.errors, english.errors, 'Errors help stays English in both locales.');
        }
        result.help.push({ type, lcid, description: h.catalogue.description, errors: h.chapters.errors });
      }
    }
    assert.equal((await read('Resource', `WHERE(No.=FILTER(${prefix}*))`, ['No.'])).length, 0, 'Fixture namespace must be empty.');
    assert.equal((await read('Job', `WHERE(No.=FILTER(${prefix}*))`, ['No.'])).length, 0);
    assert.equal((await read('Job Archive', `WHERE(No.=FILTER(${prefix}*))`, ['No.', 'Version No.'])).length, 0);
    originalSetup = await read('Projects Setup ori', '', ['Primary Key', 'Enabled', 'Project Operations', 'Time Sheets']);
    created = true;
    await set('Projects Setup ori', [{ 'Primary Key': '', Enabled: true, 'Project Operations': true, 'Time Sheets': true }]);
    await set('Resource', [
      { 'No.': prefix + 'RESOURCE', Name: 'X issue 304 resource', 'Use Time Sheet': true },
      { 'No.': prefix + 'BLOCKED', Name: 'X issue 304 blocked resource', Blocked: true, 'Use Time Sheet': true },
      { 'No.': prefix + 'DISABLED', Name: 'X issue 304 disabled resource', 'Use Time Sheet': false }
    ]);
    await set('Time Sheet Header', [{ 'No.': prefix + 'SHEET', 'Resource No.': prefix + 'RESOURCE', 'Starting Date': '2030-01-07', 'Ending Date': '2030-01-13', 'Owner User ID': 'X304OWNER', 'Approver User ID': 'X304APPROVER' }]);
    await set('Job', [{ 'No.': prefix + 'ARCHIVED', Description: 'X issue 304 project' }, { 'No.': prefix + 'EMPTY', Description: 'X issue 304 unarchived project' }]);
    await set('Job Archive', [{ 'No.': prefix + 'ARCHIVED', 'Version No.': 1, Description: 'X issue 304 archived project' }, { 'No.': prefix + 'DELETED', 'Version No.': 1, Description: 'X issue 304 deleted project archive' }]);
    for (const lcid of [1033, 1039]) {
      const missingProject = ['The project does not exist.', 'Verkefnið er ekki til.', 'Send the number of an existing project.', 'Sendu númer verkefnis sem er til.'];
      await check(lcid, 'Projects.TimeSheet.Reject', { timeSheetNo: prefix + 'SHEET' }, 'timeSheetNo', undefined,
        'The caller is not the approver named on the time sheet.', 'Kallandinn er ekki samþykktaraðilinn sem er nefndur á tímaskýrslunni.',
        'Only the approver named on the time sheet can reject.', 'Aðeins samþykktaraðilinn sem er nefndur á tímaskýrslunni getur hafnað.', 'PermissionDenied');
      await check(lcid, 'Projects.TimeSheet.Approve', { timeSheetNo: prefix + 'SHEET' }, 'timeSheetNo', undefined,
        'The caller is not the approver named on the time sheet.', 'Kallandinn er ekki samþykktaraðilinn sem er nefndur á tímaskýrslunni.',
        'Only the approver named on the time sheet can approve.', 'Aðeins samþykktaraðilinn sem er nefndur á tímaskýrslunni getur samþykkt.', 'PermissionDenied');
      const comment = 'X'.repeat(81);
      const long = await check(lcid, 'Projects.TimeSheet.Reject', { timeSheetNo: prefix + 'SHEET', comment }, 'comment', comment,
        'The comment exceeds the maximum length of 80 characters.', 'Athugasemdin er lengri en hámarkslengdin, 80 stafir.',
        'Shorten comment to at most 80 characters.', 'Styttu comment í mest 80 stafi.', 'InvalidParameterFormat');
      assert.equal(long.expected, lcid === 1039 ? 'JSON-strengur með mest 80 stöfum.' : 'A JSON string with at most 80 characters.');
      for (const [suffix, en, is, next, nextIs] of [
        ['MISSING', 'The resource does not exist.', 'Forðinn er ekki til.', 'Send the number of an existing resource.', 'Sendu númer forða sem er til.'],
        ['BLOCKED', 'The resource is blocked.', 'Forðinn er læstur.', 'Unblock the resource or choose another resource.', 'Aflæstu forðanum eða veldu annan forða.'],
        ['DISABLED', 'The resource does not use time sheets.', 'Forðinn notar ekki tímaskýrslur.', 'Turn on Use Time Sheet on the resource.', 'Kveiktu á Notaðu tímaskýrslu á forðanum.']]) {
        await check(lcid, 'Projects.TimeSheet.Create', { startingDate: '2030-01-07', resourceNo: prefix + suffix }, 'resourceNo', prefix + suffix, en, is, next, nextIs);
      }
      await check(lcid, 'Projects.ProjectArchive.Get', { projectNo: prefix + 'MISSING' }, 'projectNo', prefix + 'MISSING', ...missingProject);
      await check(lcid, 'Projects.Project.Archive', { projectNo: prefix + 'MISSING' }, 'projectNo', prefix + 'MISSING', ...missingProject);
      await check(lcid, 'Projects.ProjectArchive.Get', { projectNo: prefix + 'ARCHIVED', versionNo: 99 }, 'versionNo', '99',
        'The archived version does not exist.', 'Vistaða útgáfan er ekki til.', 'List versions with Projects.ProjectArchive.Get.', 'Sýndu útgáfur með Projects.ProjectArchive.Get.');
      await check(lcid, 'Projects.ProjectArchive.Get', { projectNo: prefix + 'EMPTY' }, 'projectNo', prefix + 'EMPTY',
        'The project has no archived versions.', 'Verkefnið hefur engar vistaðar útgáfur.', 'Archive the project with Projects.Project.Archive, then read its versions.', 'Vistaðu útgáfu af verkefninu með Projects.Project.Archive og lestu síðan útgáfur þess.');
      for (const version of [false, true]) {
        const r = success(await invoke('Projects.ProjectArchive.Get', { projectNo: prefix + 'DELETED', ...(version ? { versionNo: 1 } : {}) }, lcid));
        assert.equal(r.versions.length, 1);
        result.cases.push({ lcid, type: 'Projects.ProjectArchive.Get', deletedProject: true, versionSpecified: version, status: r.status, versions: r.versions.length });
      }
    }
    result.passed = true;
  } catch (e) {
    result.passed = false; result.error = e.message; process.exitCode = 1;
  } finally {
    if (created) {
      try {
        for (const table of ['Time Sheet Header', 'Job Archive', 'Job', 'Resource']) await remove(table, `WHERE(No.=FILTER(${prefix}*))`);
        if (originalSetup.length) await set('Projects Setup ori', originalSetup.map(r => r.fields));
        else await remove('Projects Setup ori', 'WHERE(Primary Key=CONST())');
        for (const table of ['Resource', 'Job', 'Job Archive']) assert.equal((await read(table, `WHERE(No.=FILTER(${prefix}*))`, ['No.'])).length, 0);
        result.cleanupVerified = true;
      } catch (e) { result.cleanupVerified = false; result.cleanupError = e.message; process.exitCode = 1; }
    }
    fs.writeFileSync(out, JSON.stringify(result, null, 2));
    await client.close();
    console.log(JSON.stringify({ passed: result.passed, cases: result.cases.length, cleanupVerified: result.cleanupVerified, error: result.error, cleanupError: result.cleanupError }));
  }
})().catch(e => { console.error(e.message); process.exitCode = 1; });
