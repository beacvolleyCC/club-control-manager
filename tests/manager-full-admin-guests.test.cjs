'use strict';
const fs=require('node:fs');
const {test}=require('node:test');
const assert=require('node:assert/strict');

const manager=fs.readFileSync('app.js','utf8');
const sql=fs.readFileSync('sql/20261130_manager_full_admin_mass_guests_v1.sql','utf8');
test('Every Manager admin permission module exists in the server allowlist',()=>{
  const front=manager.match(/const ADMIN_MODULES=\[([\s\S]*?)\];/);
  const allow=sql.match(/v_allowed text\[\]:=array\[([\s\S]*?)\];/);
  assert.ok(front,'ADMIN_MODULES missing');
  assert.ok(allow,'Backend allowlist missing');
  const frontend=new Set([...front[1].matchAll(/\['((?:mass|competition)\.[^']+|settings)','[^']+'\]/g)].map(m=>m[1]));
  const backend=new Set([...allow[1].matchAll(/'([^']+)'/g)].map(m=>m[1]));
  assert.equal(frontend.size,16);
  assert.deepEqual([...frontend].sort(),[...backend].sort());
  assert.ok(backend.has('mass.guests'));
});
test('Full admin selects rights globally and the RPC remains an audited replacement',()=>{
  assert.match(manager,/\$\('#adminFullBtn'\)\?\.addEventListener/);
  assert.match(manager,/r\.querySelectorAll\('\[data-right\]'\)/);
  assert.match(sql,/MANAGER_SELF_SETTINGS_EDIT_REQUIRED/);
  assert.match(sql,/insert into public\.audit_log/);
  assert.match(sql,/delete from public\.manager_module_permissions where manager_id=p_manager_id/);
  assert.doesNotMatch(sql,/truncate|drop table|alter table/i);
});
