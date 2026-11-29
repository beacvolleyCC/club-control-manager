'use strict';
// Separate TEST Manager bundle. Never mutate source or deploy to LIVE.
const fs=require('node:fs');
const path=require('node:path');
const root=path.resolve(__dirname,'..'),dist=path.join(root,'dist-test-pin');
const TEST='szzoubvhlwnojtzqjebc',LIVE='snqsxlyhontaepembaic';
const KEY='sb_publishable_1iOpBTxKteHCgJdNyzXQCA_5gxcFWZB';
const html=fs.readFileSync(path.join(root,'index.html'),'utf8');
const liveCfg=fs.readFileSync(path.join(root,'config.js'),'utf8');
const app=fs.readFileSync(path.join(root,'app.js'),'utf8');
const sw=fs.readFileSync(path.join(root,'sw.js'),'utf8');
const required=(ok,msg)=>{if(!ok)throw Error('TEST PIN BUILD BLOCKED: '+msg)};
required(liveCfg.includes('https://'+LIVE+'.supabase.co'),'source must remain LIVE-configured');
required(!liveCfg.includes(TEST),'do not commit TEST backend in source config');
required(!app.includes(TEST+'.supabase.co'),'app.js must not hardcode TEST endpoint');
required(app.includes('TEST_PIN_LOGIN===true'),'TEST PIN guard missing');
required(html.includes('./admin-database-explorer.js'),'Admin database explorer not linked');
required(!/sb_secret_|service_role/i.test(app+liveCfg),'no privileged credentials');
fs.rmSync(dist,{recursive:true,force:true});
fs.mkdirSync(dist,{recursive:true});
const copy=(rel)=>{
  const source=path.join(root,rel),target=path.join(dist,rel);
  const st=fs.lstatSync(source);
  required(st.isFile()&&!st.isSymbolicLink(),'file must be a regular file: '+rel);
  required(st.size<25*1024*1024,'oversized file: '+rel);
  fs.mkdirSync(path.dirname(target),{recursive:true});fs.copyFileSync(source,target);
};
const files=new Set(['index.html','config.js','app.js','sw.js','manifest.webmanifest','admin-database-explorer.js']);
for(const match of html.matchAll(/(?:src|href)="\.\/([A-Za-z0-9._/?=&%-]+)"/g)){
  const rel=match[1].split('?')[0].split('#')[0];files.add(rel);
}
for(const rel of files)copy(rel);
const walk=(dir)=>{
 for(const entry of fs.readdirSync(path.join(root,dir),{withFileTypes:true})){
   const rel=dir+'/'+entry.name;
   required(!entry.isSymbolicLink(),'asset symlink: '+rel);
   if(entry.isDirectory())walk(rel);
   else{required(/\.(png|jpg|jpeg|webp|svg|gif|ico|avif)$/i.test(rel),'asset type: '+rel);copy(rel);}
 }
};
for(const dir of ['assets','icons'])walk(dir);
const cspOld="connect-src 'self' https://*.supabase.co wss://*.supabase.co;";
const cspTest="connect-src 'self' https://"+TEST+".supabase.co wss://"+TEST+".supabase.co;";
required(html.includes(cspOld),'CSP not recognized');
const outHtml=html.replace(cspOld,cspTest)
  .replace('<title>Club Control – Manager</title>','<title>Club Control – Manager TEST · PIN</title>')
  .replace('<body>','<body class="cc-test-pin-mode">');
fs.writeFileSync(path.join(dist,'index.html'),outHtml);
const cfg=[
 '/* Separate Manager TEST database only. Publishable key, no secret. */',
 'window.CC_MANAGER_CONFIG=Object.freeze({',
 "  BUILD:'manager-TEST-pin-20261128',",
 '  TEST_PIN_LOGIN:true,',
 "  DATA_MODE:'supabase',",
 "  SUPABASE_URL:'https://"+TEST+".supabase.co',",
 "  SUPABASE_PUBLISHABLE_KEY:'"+KEY+"',",
 "  DEFAULT_SEASON:'2026/27',",
 "  DEFAULT_AREA:'competition'",
 '});',''
].join('\n');
fs.writeFileSync(path.join(dist,'config.js'),cfg);
let testApp=app.replaceAll('shouldCreateUser:true','shouldCreateUser:false');
fs.writeFileSync(path.join(dist,'app.js'),testApp);
let testSw=sw.replace(/^const CACHE='[^']+';/m,"const CACHE='cc-manager-TEST-pin-20261128-v1';");
required(testSw!==sw,'PWA cache must change');
testSw=testSw.replace("'./app.js','./config.js'","'./app.js','./admin-database-explorer.js','./config.js'");
required(testSw.includes("'./admin-database-explorer.js'"),'Explorer asset missing in TEST SW cache');
fs.writeFileSync(path.join(dist,'sw.js'),testSw);
const manifest=JSON.parse(fs.readFileSync(path.join(root,'manifest.webmanifest'),'utf8'));
fs.writeFileSync(path.join(dist,'manifest.webmanifest'),JSON.stringify({
  ...manifest,name:'Club Control Manager TEST – PIN',short_name:'CC TEST',
  description:'Club Control TEST environment only',id:'./club-control-manager-test-pin'
},null,2)+'\n');
fs.writeFileSync(path.join(dist,'robots.txt'),'User-agent: *\nDisallow: /\n');
fs.writeFileSync(path.join(dist,'_headers'),'/*\n  X-Robots-Tag: noindex, nofollow, noarchive\n  X-Content-Type-Options: nosniff\n');
const generated=outHtml+cfg+testApp+testSw;
required(!generated.includes('https://'+LIVE+'.supabase.co'),'LIVE API URL in TEST build');
required(!generated.includes('shouldCreateUser:true'),'TEST OTP must never auto-enroll users');
required(cfg.includes("TEST_PIN_LOGIN:true"),'TEST login unavailable');
for(const dir of ['sql','docs','tests','data','supabase']){
  required(!fs.existsSync(path.join(dist,dir)),'sensitive folder bundled '+dir);
}
console.log('PASS isolated Manager TEST PIN bundle generated: '+files.size+' core files + static assets; no deployment');
