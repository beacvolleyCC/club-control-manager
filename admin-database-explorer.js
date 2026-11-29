(function dbBrowserModule(){
  'use strict';
  const view={tables:[],ready:false,catalogLoading:false,loading:false,error:'',table:'',rows:[],total:0,sort:'',desc:false,page:0,size:25,filters:[],quickField:'',quickText:'',hiddenCols:new Set(),serial:0};
  let host=null;
  const $=(s)=>host?.target?.querySelector(s);
  const $$=(s)=>Array.from(host?.target?.querySelectorAll(s)||[]);
  const esc=(v)=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  const current=()=>view.tables.find(x=>x.key===view.table)||null;
  const cols=()=>current()?.columns||[];
  const enabled=()=>!!host?.isActive?.();
  const raw=(v)=>v===null||v===undefined?'':typeof v==='object'?JSON.stringify(v):String(v);
  const printable=(v)=>{
    const text=raw(v);
    return text.length>110?text.slice(0,107)+'…':text;
  };
  function tableColumns(){return cols().filter(c=>!view.hiddenCols.has(c.key))}
  function options(list,value){return list.map(x=>'<option value="'+esc(x.key)+'" '+(x.key===value?'selected':'')+'>'+esc(x.label)+'</option>').join('')}
  function selectTable(key){
    const t=view.tables.find(x=>x.key===key);
    if(!t)return;
    view.table=key;
    view.sort=(t.columns.find(x=>['name','event_date','starts_at','submitted_at','created_at'].includes(x.key))||t.columns[0])?.key||'';
    view.desc=['created_at','submitted_at'].includes(view.sort);
    view.filters=[];view.hiddenCols=new Set();view.page=0;view.quickField=view.sort;
    view.quickText='';view.rows=[];view.total=0;view.error='';
  }
  function filtersForServer(){
    const items=view.filters.filter(f=>f.field&&f.op&&(f.op==='empty'||f.op==='not_empty'||String(f.value??'').trim()!=='')).map(f=>({...f,value:String(f.value??'').trim()}));
    if(view.quickText.trim()&&view.quickField)items.push({field:view.quickField,op:'contains',value:view.quickText.trim()});
    return items;
  }
  function ensureVisible(){
    if(!enabled())return false;
    return !!host?.target;
  }
  function header(){
    return '<div class="page-intro"><div><h2>Adatbázis</h2><p>Klubadatok böngészése táblázatként, csak olvasásra. Rendezés, szűrés és CSV-kimentés.</p></div><span class="read-only-badge">ADMIN · OLVASÁS</span></div>';
  }
  function filterHtml(f,i){
    const field=cols().find(c=>c.key===f.field)||cols()[0];
    const ops=[
      {key:'contains',label:'Tartalmazza'},
      {key:'eq',label:'Egyenlő'},
      {key:'neq',label:'Nem egyenlő'},
      ...(field&&['number','date'].includes(field.type)?[{key:'gt',label:'Nagyobb mint'},{key:'gte',label:'Legalább'},{key:'lt',label:'Kisebb mint'},{key:'lte',label:'Legfeljebb'}]:[]),
      {key:'empty',label:'Üres'},{key:'not_empty',label:'Nem üres'}
    ];
    return '<div class="cc-db-filter-row" data-db-filter-row="'+i+'">'
      +'<select data-db-filter-field="'+i+'" aria-label="Szűrő oszlop">'+options(cols(),f.field)+'</select>'
      +'<select data-db-filter-op="'+i+'" aria-label="Szűrő feltétel">'+options(ops,f.op)+'</select>'
      +((f.op==='empty'||f.op==='not_empty')?'<span class="cc-db-filter-placeholder">Nincs érték</span>'
        :'<input data-db-filter-value="'+i+'" maxlength="200" value="'+esc(f.value||'')+'" placeholder="Érték" aria-label="Szűrő érték">')
      +'<button type="button" class="button quiet small" data-db-filter-remove="'+i+'" aria-label="Szűrő törlése">×</button></div>';
  }
  function grid(){
    const shown=tableColumns(),start=view.page*view.size;
    if(!view.rows.length)return '<p class="cc-db-empty">'+(view.loading?'Lekérdezés…':'Nincs a feltételeknek megfelelő rekord.')+'</p>';
    return '<div class="cc-db-grid-scroll" role="region" aria-label="Adatbázis eredménytábla" tabindex="0">'
      +'<table class="cc-db-grid"><thead><tr><th class="cc-db-rownum">#</th>'+shown.map(c=>
        '<th><button type="button" data-db-sort="'+esc(c.key)+'" title="Rendezés: '+esc(c.label)+'" aria-label="Rendezés: '+esc(c.label)+'">'+esc(c.label)
        +(view.sort===c.key?'<span class="cc-db-sort-icon">'+(view.desc?' ↓':' ↑')+'</span>':'')+'</button></th>'
      ).join('')+'</tr></thead><tbody>'
      +view.rows.map((r,i)=>'<tr><th class="cc-db-rownum">'+(start+i+1)+'</th>'
        +shown.map(c=>'<td title="'+esc(raw(r[c.key]))+'"><span>'+esc(printable(r[c.key]))+'</span></td>').join('')+'</tr>').join('')
      +'</tbody></table></div>';
  }
  function content(){
    if(!view.ready)return header()+'<article class="panel"><p>'+(view.catalogLoading?'Táblakatalógus betöltése…':esc(view.error||'A táblák még nem érhetők el.'))+'</p><button class="button quiet" id="ccDbRetry" type="button">Újrapróbálás</button></article>';
    const shown=tableColumns();
    const start=view.total?view.page*view.size+1:0;
    const end=Math.min((view.page+1)*view.size,view.total);
    return header()+'<div class="cc-db-shell">'
    +'<div class="cc-db-toolbar"><label class="cc-db-table-picker"><span>Adattábla</span><select id="ccDbTable">'+options(view.tables,view.table)+'</select></label>'
    +'<label class="cc-db-quick-field"><span>Keresés oszlopban</span><select id="ccDbQuickField">'+options(cols(),view.quickField)+'</select></label>'
    +'<label class="cc-db-quick"><span>Szöveg keresése</span><input id="ccDbQuickText" type="search" maxlength="200" placeholder="Keresés..." value="'+esc(view.quickText)+'"></label>'
    +'<button class="button primary small" id="ccDbFind" type="button">Keresés</button>'
    +'<button class="button quiet small" id="ccDbRefresh" type="button">Frissítés</button>'
    +'</div>'
    +'<details class="cc-db-filter-panel"><summary>Feltételes szűrés <small>('+view.filters.length+'/4)</small></summary><div class="cc-db-filter-stack">'
    +view.filters.map(filterHtml).join('')
    +'<div class="cc-db-filter-actions"><button class="button quiet small" type="button" id="ccDbAddFilter" '+(view.filters.length>=4?'disabled':'')+'>+ Feltétel</button>'
    +'<button class="button primary small" type="button" id="ccDbApplyFilters">Szűrés alkalmazása</button>'
    +'<button class="button quiet small" type="button" id="ccDbClearFilters">Szűrők törlése</button></div></div></details>'
    +'<div class="cc-db-statusbar"><strong>'+esc(current()?.label||'')+'</strong><span>'+view.total.toLocaleString('hu-HU')+' sor · '+shown.length+' oszlop</span>'
    +'<details class="cc-db-columns"><summary>Oszlopok megjelenítése</summary><div class="cc-db-columns-menu">'
    +cols().map(c=>'<label><input type="checkbox" data-db-column="'+esc(c.key)+'" '+(!view.hiddenCols.has(c.key)?'checked':'')+'> '+esc(c.label)+'</label>').join('')
    +'</div></details><button type="button" class="button quiet small" id="ccDbCsv" '+(!view.rows.length?'disabled':'')+'>CSV · aktuális oldal</button></div>'
    +(view.error?'<div role="alert" class="cc-db-error">'+esc(view.error)+'</div>':'')
    +grid()
    +'<div class="cc-db-footer"><label>Oldalméret <select id="ccDbPageSize">'+[25,50,100].map(n=>'<option value="'+n+'" '+(n===view.size?'selected':'')+'>'+n+'</option>').join('')+'</select></label>'
    +'<span>'+start+'–'+end+' / '+view.total.toLocaleString('hu-HU')+'</span>'
    +'<button type="button" class="button quiet small" id="ccDbPrev" '+(view.page===0||view.loading?'disabled':'')+'>Előző</button>'
    +'<button type="button" class="button quiet small" id="ccDbNext" '+(end>=view.total||view.loading?'disabled':'')+'>Következő</button></div>'
    +'<p class="cc-db-footnote">Csak a kiválasztott, engedélyezett oszlopok jelennek meg. A szerkesztés és az adatbázis-konzol nem érhető el ebben a nézetben. A CSV export az aktuálisan betöltött oldalt tartalmazza.</p>'
    +'</div>';
  }
  function draw(){
    if(!ensureVisible())return;
    host.target.innerHTML=content();
    bind();
  }
  function updateFilterRow(i,field,op,value){
    const item=view.filters[i];if(!item)return;
    if(field!==undefined)item.field=field;
    if(op!==undefined)item.op=op;
    if(value!==undefined)item.value=value;
  }
  function bind(){
    if(!view.ready){
      $('#ccDbRetry')?.addEventListener('click',()=>loadCatalog(true));
      return;
    }
    $('#ccDbTable')?.addEventListener('change',e=>{selectTable(e.target.value);draw();void loadRows()});
    $('#ccDbQuickField')?.addEventListener('change',e=>{view.quickField=e.target.value});
    $('#ccDbQuickText')?.addEventListener('input',e=>{view.quickText=e.target.value});
    $('#ccDbQuickText')?.addEventListener('keydown',e=>{if(e.key==='Enter'){view.page=0;void loadRows()}});
    $('#ccDbFind')?.addEventListener('click',()=>{view.page=0;void loadRows()});
    $('#ccDbRefresh')?.addEventListener('click',()=>void loadRows());
    $('#ccDbAddFilter')?.addEventListener('click',()=>{
      if(view.filters.length>=4)return;
      view.filters.push({field:cols()[0]?.key||'',op:'contains',value:''});draw();
      $('.cc-db-filter-panel')?.setAttribute('open','');
    });
    $('#ccDbApplyFilters')?.addEventListener('click',()=>{view.page=0;void loadRows()});
    $('#ccDbClearFilters')?.addEventListener('click',()=>{
      view.filters=[];view.quickText='';view.page=0;draw();void loadRows();
    });
    $$('[data-db-filter-field]').forEach(el=>el.addEventListener('change',()=>{
      const i=Number(el.dataset.dbFilterField);
      updateFilterRow(i,el.value,undefined,undefined);
      if(!['number','date'].includes(cols().find(c=>c.key===el.value)?.type)
          &&['gt','gte','lt','lte'].includes(view.filters[i]?.op))view.filters[i].op='contains';
      draw();$('.cc-db-filter-panel')?.setAttribute('open','');
    }));
    $$('[data-db-filter-op]').forEach(el=>el.addEventListener('change',()=>{
      updateFilterRow(Number(el.dataset.dbFilterOp),undefined,el.value,undefined);
      draw();$('.cc-db-filter-panel')?.setAttribute('open','');
    }));
    $$('[data-db-filter-value]').forEach(el=>el.addEventListener('input',()=>{
      updateFilterRow(Number(el.dataset.dbFilterValue),undefined,undefined,el.value);
    }));
    $$('[data-db-filter-remove]').forEach(el=>el.addEventListener('click',()=>{
      view.filters.splice(Number(el.dataset.dbFilterRemove),1);draw();$('.cc-db-filter-panel')?.setAttribute('open','');
    }));
    $$('[data-db-sort]').forEach(el=>el.addEventListener('click',()=>{
      const key=el.dataset.dbSort;view.desc=(view.sort===key?!view.desc:false);view.sort=key;view.page=0;void loadRows();
    }));
    $$('[data-db-column]').forEach(el=>el.addEventListener('change',()=>{
      if(el.checked)view.hiddenCols.delete(el.dataset.dbColumn);
      else if(tableColumns().length>1)view.hiddenCols.add(el.dataset.dbColumn);
      draw();$('.cc-db-columns')?.setAttribute('open','');
    }));
    $('#ccDbPageSize')?.addEventListener('change',e=>{view.size=Number(e.target.value)||25;view.page=0;void loadRows()});
    $('#ccDbPrev')?.addEventListener('click',()=>{if(view.page>0){view.page--;void loadRows()}});
    $('#ccDbNext')?.addEventListener('click',()=>{if((view.page+1)*view.size<view.total){view.page++;void loadRows()}});
    $('#ccDbCsv')?.addEventListener('click',downloadCsv);
  }
  async function loadCatalog(force=false){
    if(!host?.rpc||view.catalogLoading||(!force&&view.ready))return;
    view.catalogLoading=true;view.error='';draw();
    try{
      const data=await host.rpc('cc_admin_db_catalog_v1');
      if(!Array.isArray(data)||!data.length)throw Error('Nem érhető el az adatbázis-katalógus.');
      view.tables=data.filter(t=>t&&typeof t.key==='string'&&Array.isArray(t.columns)&&t.columns.length);
      view.ready=true;
      if(!view.tables.some(t=>t.key===view.table))selectTable(view.tables[0].key);
      view.error='';
      await loadRows();
    }catch(err){
      view.error=err?.message||'A táblalista lekérdezése sikertelen.';
      view.ready=false;
    }finally{view.catalogLoading=false;draw()}
  }
  async function loadRows(){
    if(!view.ready||!host?.rpc)return;
    const id=++view.serial,table=view.table;
    view.loading=true;view.error='';draw();
    try{
      const data=await host.rpc('cc_admin_db_rows_v1',{
        p_table:table,p_sort:view.sort,p_desc:view.desc,p_filters:filtersForServer(),
        p_limit:view.size,p_offset:view.page*view.size
      });
      if(id!==view.serial)return;
      if(!data||!Array.isArray(data.rows)||!Number.isFinite(Number(data.total)))throw Error('Érvénytelen adatbázis-válasz.');
      view.rows=data.rows;view.total=Math.max(0,Number(data.total));view.error='';
    }catch(err){if(id!==view.serial)return;view.error=err?.message||'Az adatok lekérése sikertelen.';view.rows=[]}
    finally{if(id===view.serial){view.loading=false;draw()}}
  }
  function csvEsc(value){
    let s=raw(value).replace(/\r\n?/g,'\n');
    if(/^[\s]*[=+\-@]/.test(s))s="'"+s;
    return '"'+s.replace(/"/g,'""')+'"';
  }
  function downloadCsv(){
    if(!view.rows.length)return;
    const columns=tableColumns();
    const lines=[columns.map(c=>csvEsc(c.label)).join(';'),...view.rows.map(row=>columns.map(c=>csvEsc(row[c.key])).join(';'))];
    const blob=new Blob(['\ufeff'+lines.join('\r\n')],{type:'text/csv;charset=utf-8'});
    const url=URL.createObjectURL(blob);
    const link=document.createElement('a');
    link.href=url;link.download='club-control-'+view.table+'-'+(view.page+1)+'.csv';
    document.body.appendChild(link);link.click();link.remove();setTimeout(()=>URL.revokeObjectURL(url),2000);
  }
  function render(api){host=api;draw();if(!view.ready&&!view.catalogLoading)void loadCatalog()}
  function reset(){view.serial++;view.ready=false;view.tables=[];view.table='';view.rows=[];view.total=0;view.error='';host=null}
  window.CCAdminDbExplorer={render,reset};
})();
