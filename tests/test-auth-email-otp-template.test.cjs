'use strict';
const fs=require('node:fs');
const assert=require('node:assert/strict');
const test=require('node:test');
const magic=fs.readFileSync('auth/templates/TEST_MAGIC_LINK_OTP.html','utf8');
const confirm=fs.readFileSync('auth/templates/TEST_CONFIRM_SIGNUP_OTP.html','utf8');
const manager=fs.readFileSync('app.js','utf8');
const index=fs.readFileSync('index.html','utf8');

test('TEST email templates show an OTP code instead of login hyperlinks',()=>{
  for(const [name,content] of [['Magic Link',magic],['Confirmation',confirm]]){
    assert.ok(content.includes('{{ .Token }}'),name+' must include the numeric OTP variable');
    assert.ok(!content.includes('{{ .ConfirmationURL }}'),name+' must not include the one-click sign-in link');
    assert.ok(!content.includes('{{ .TokenHash }}'),name+' must not include a tokenized URL');
    assert.ok(!/<a\s+[^>]*href=/i.test(content),name+' must not contain external sign-in link');
    assert.ok(content.includes('CLUB CONTROL · TEST'));
  }
});

test('Manager login verifies the typed email token via Supabase Auth',()=>{
  assert.match(manager,/auth\.verifyOtp\(\{email:state\.pendingEmail,token,type:'email'\}\)/);
  assert.match(manager,/auth\.signInWithOtp\(\{email,options:/);
  assert.match(index,/id="loginCode"/);
});
