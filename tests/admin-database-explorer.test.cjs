
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const ui=fs.readFileSync('admin-database-explorer.js','utf8');
const manager=fs.readFileSync('app.js','utf8');
const sql=fs.readFileSync('sql/cc_admin_database_explorer_v1_20261128.sql','utf8');

test('only Settings edit can show database tab and run the restricted reader',()=>{
  assert.match(manager,/canAction\('settings','edit'\)/);
  assert.match(manager,/state\.settingsTab==='database'&&canManage/);
  assert.match(manager,/CCAdminDbExplorer\.render/);
  assert.match(sql,/private\.cc_manager_can_v1\('settings','edit',null\)/);
  assert.match(sql,/REVOKE ALL ON FUNCTION public\.cc_admin_db_rows_v1/);
  assert.match(sql,/REVOKE ALL ON FUNCTION public\.cc_admin_db_catalog_v1/);
  assert.match(sql,/FROM PUBLIC, anon/);
  assert.doesNotMatch(sql,/INSERT INTO public\.players/i);
  assert.doesNotMatch(sql,/EXECUTE p_sql/i);
});
test('SQL explicitly projects safe columns and has bounded, parameterized filters',()=>{
  assert.match(sql,/CASE p_table/);
  assert.match(sql,/p_limit NOT BETWEEN 1 AND 100/);
  assert.match(sql,/p_offset NOT BETWEEN 0 AND 100000/);
  assert.match(sql,/jsonb_array_length\(p_filters\)>5/);
  assert.match(sql,/ADMIN_DATABASE_SORT_DENIED/);
  assert.match(sql,/ADMIN_DATABASE_COLUMN_DENIED/);
  assert.match(sql,/format\(' AND x\.%I/);
  assert.doesNotMatch(sql,/SELECT \* FROM public\./i);
  for(const field of ['pin_hash','token_hash','cancellation_token','auth_user_id','legacy_row']){
    assert.ok(!sql.includes("'"+field+"',"),field+' must not be in catalog');
  }
});
test('read-only explorer renders actual server-returned rows with HTML escaping',async()=>{
  const window={};
  const context={window,document:{},URL,Blob,setTimeout};
  vm.createContext(context);
  vm.runInContext(ui,context,{timeout:1000});
  assert.equal(typeof window.CCAdminDbExplorer.render,'function');
  const root={innerHTML:'',querySelector(){return null},querySelectorAll(){return[]}};
  const calls=[];
  const data=[
    {key:'players',label:'Játékosok',columns:[
      {key:'name',label:'Név',type:'text'},
      {key:'position',label:'Poszt',type:'text'}
    ]}
  ];
  window.CCAdminDbExplorer.render({target:root,isActive:()=>true,rpc:async(name,args)=>{
    calls.push({name,args});
    if(name==='cc_admin_db_catalog_v1')return data;
    if(name==='cc_admin_db_rows_v1')return {rows:[{name:'<script>alert(1)</script>',position:'Feladó'}],total:1};
    throw Error('not allowlisted');
  }});
  await new Promise(resolve=>setImmediate(resolve));
  await new Promise(resolve=>setImmediate(resolve));
  assert.deepEqual(calls.map(x=>x.name),['cc_admin_db_catalog_v1','cc_admin_db_rows_v1']);
  assert.ok(root.innerHTML.includes('&lt;script&gt;'));
  assert.ok(!root.innerHTML.includes('<script>'));
  assert.ok(root.innerHTML.includes('Feladó'));
  assert.ok(root.innerHTML.includes('ADMIN · OLVASÁS'));
  assert.ok(root.innerHTML.includes('CSV · aktuális oldal'));
  assert.ok(root.innerHTML.includes('Oszlopok megjelenítése'));
  const rpcCall=calls[1].args;
  assert.equal(rpcCall.p_table,'players');
  assert.equal(rpcCall.p_limit,25);
  assert.equal(rpcCall.p_sort,'name');
});

