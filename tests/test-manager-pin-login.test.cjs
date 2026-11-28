'use strict';
const fs=require('node:fs');
const {test}=require('node:test');
const assert=require('node:assert/strict');
const app=fs.readFileSync('app.js','utf8');
const html=fs.readFileSync('index.html','utf8');
const config=fs.readFileSync('config.js','utf8');

test('TEST PIN sign-in is only enabled when the configured URL is the dedicated TEST Supabase',()=>{
  assert.match(app,/ccTestPinLogin_=cfg\.DATA_MODE==='supabase'/);
  assert.match(app,/cfg\.TEST_PIN_LOGIN===true/);
  assert.match(app,/\/test\/i\.test\(String\(cfg\.BUILD\|\|''\)\)/);
  assert.doesNotMatch(app,/szzoubvhlwnojtzqjebc\.supabase\.co/);
  assert.match(config,/snqsxlyhontaepembaic/);
  assert.doesNotMatch(config,/TEST_PIN_SECRET|TEST_MANAGER_PIN/);
});
test('TEST PIN authenticates through Supabase Auth and then the original Manager bootstrap',()=>{
  assert.match(app,/auth\.signInWithPassword\(\{email,password:pin\}\)/);
  assert.match(app,/if\(!\/\^\\d\{6\}\$\/\.test\(pin\)\)/);
  assert.match(app,/state\.session=data\?\.session/);
  assert.match(app,/try\{await loadLiveData\(\);\}/);
  assert.match(app,/auth\.signOut\(\{scope:'local'\}\)/);
  assert.match(html,/id="loginPinField"/);
  assert.match(html,/id="loginPin" type="password"/);
  assert.match(html,/minlength="6" maxlength="6"/);
});
test('LIVE still uses original OTP flow, no static PIN and no secret in localStorage',()=>{
  assert.match(app,/auth\.signInWithOtp\(\{email,options:/);
  assert.match(app,/auth\.verifyOtp\(\{email:state\.pendingEmail,token,type:'email'\}\)/);
  assert.match(app,/if\(ccTestPinLogin_\)\{/);
  assert.doesNotMatch(app,/localStorage\.setItem\([^\n]*pin\)/i);
  assert.doesNotMatch(app,/localStorage\.getItem\([^\n]*pin\)/i);
  assert.match(app,/cc-manager-test-remembered-email/);
});
