// Manager finance audit history is paged, month-scoped, and kept behind the existing manager permissions.
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const vm=require('node:vm');
const root=path.join(__dirname,'..');
const app=fs.readFileSync(path.join(root,'app.js'),'utf8');
const css=fs.readFileSync(path.join(root,'styles.css'),'utf8');
const html=fs.readFileSync(path.join(root,'index.html'),'utf8');
const sw=fs.readFileSync(path.join(root,'sw.js'),'utf8');
const sql=fs.readFileSync(path.join(root,'sql/20261203_finance_audit_page_v1.sql'),'utf8');
new vm.Script(app);
new vm.Script(sw);
assert.match(app,/rpc\('cc_manager_finance_audit_(page|search)_v1'/);
assert.match(app,/p_offset:state\.financeAuditOffset/);
assert.match(app,/p_month:state\.financeAuditMonth\|\|null/);
assert.match(app,/financeAuditPageSize:100/);
for(const id of ['financeAuditMonth','financeAuditAllMonths','financeAuditPrev','financeAuditNext','financeAuditRefresh']){
  assert.ok(app.includes('id="'+id+'"'),'Missing '+id);
  assert.ok(app.includes("$('#"+id+"')?.addEventListener"),'Missing handler for '+id);
}
assert.match(css,/\.finance-audit-toolbar\{/);
assert.match(css,/\.finance-audit-pagination\{/);
assert.match(html,/app\.js\?v=20261203-(finance-audit-v1|player-fee-history-v2)/);
assert.match(html,/styles\.css\?v=20261203-(finance-audit-v1|player-fee-history-v2)/);
assert.match(sw,/CACHE='cc-manager-20261203-(finance-audit-v1|player-fee-history-v2)'/);
assert.match(sql,/cc_manager_finance_audit_page_v1/);
assert.match(sql,/auth\.uid\(\) is null/);
assert.match(sql,/private\.cc_manager_can_v1\('competition\.fees','view',null\)/);
assert.match(sql,/revoke all on function.*from public, anon/i);
assert.match(sql,/grant execute on function.*to authenticated, service_role/i);
console.log('PASS: manager finance audit history paging and access protections');
