'use strict';
const fs=require('node:fs');
const {test}=require('node:test');
const assert=require('node:assert/strict');
const app=fs.readFileSync('app.js','utf8');
const sql=fs.readFileSync('sql/20261129_player_finance_editor_scoped_v1.sql','utf8');
test('Manager grants remain restricted to global settings.edit and are team-scoped',()=>{
 assert.match(app,/ccAdminPlayerFinanceEditorHtml_/);
 assert.match(app,/canAction\('settings','edit'\)/);
 assert.match(app,/cc_manager_finance_editor_grants_get_v1/);
 assert.match(app,/cc_manager_finance_editor_grants_set_v1/);
 assert.match(app,/p_team_ids:newIds/);
 assert.match(sql,/cc_manager_can_v1\('settings','edit',null\)/);
 assert.match(sql,/auth_user_id uuid not null references auth\.users/);
 assert.match(sql,/team_id uuid not null references public\.teams/);
});
test('Player table reads and writes fail closed against team scope and current identity',()=>{
 assert.match(sql,/private\.cc_player_finance_editor_can_v1\(p_team_id\)/);
 assert.match(sql,/g\.auth_user_id=auth\.uid\(\) and g\.team_id=p_team_id/);
 assert.match(sql,/tm\.team_id=p_team_id/);
 assert.match(sql,/PLAYER_TEAM_NOT_ALLOWED/);
 assert.match(sql,/revoke all on function public\.cc_player_finance_editor_save_v1\(.+ from public,anon/);
 assert.match(sql,/revoke all on private\.cc_player_finance_editor_grants_v1 from public, anon, authenticated/);
});
test('Audit is server-created, and non-manager cannot set grants',()=>{
 assert.match(sql,/insert into public\.cc_player_fee_audit_v2382/);
 assert.match(sql,/actor_email/);
 assert.match(sql,/finance_editor_access_change/);
 assert.doesNotMatch(sql,/trust.*p_actor_email|user_metadata/);
});

test('Finance grants live inside the standard admin editor with restricted team selection',()=>{
 assert.match(app,/adminPlayerFinanceEnabled/);
 assert.match(app,/adminPlayerFinanceTeam/);
 assert.match(app,/ccAdminPlayerFinanceEditorHtml_\(admin\)/);
 assert.match(app,/financeEditorGrantsLoadError_/);
 assert.doesNotMatch(app,/ccFinanceEditorSettingsHtml_/);
});
test('Player refresh has a server-side team permission gate, competition-only source and immutable audit',()=>{
 const refresh=fs.readFileSync('sql/20261129_player_finance_competition_pass_refresh_v1.sql','utf8');
 assert.match(refresh,/private\.cc_player_finance_editor_can_v1\(p_team_id\)/);
 assert.match(refresh,/private\.cc_beac_is_competition_pass_v1\(mp.product,mp.pass_group\)/);
 assert.match(refresh,/tm\.team_id=p_team_id and tm.active/);
 assert.match(refresh,/m\.fee_type='beac_pass'/);
 assert.match(refresh,/override_active is true/);
 assert.match(refresh,/insert into public\.cc_player_fee_audit_v2382/);
 assert.match(refresh,/revoke all on function public\.cc_player_finance_editor_refresh_passes_v1\(uuid,text\) from public,anon,authenticated/);
 assert.doesNotMatch(refresh,/\btruncate\b|\bdrop table\b|\bdelete from public\.mass_passes\b/i);
});
