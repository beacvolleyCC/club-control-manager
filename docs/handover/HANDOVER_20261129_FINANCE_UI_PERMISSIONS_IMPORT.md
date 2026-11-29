# CLUB CONTROL – LIVE kiadás: Player/Manager pénzügyi finomítások (2026-11-29)

**LIVE KIADVA:** Manager [PR #108](https://github.com/beacvolleyCC/club-control-manager/pull/108) squash merge `80e80368fc29fe8a23e0400dd97297bb13635ae5`; Player [PR #40](https://github.com/beacvolleyCC/player_application/pull/40) squash merge `7c739ae78884c8070a723cd53e4de2f7299550bd`. GitHub Pages éles deploy **sikeres**: [Manager Pages run 46289810925](https://github.com/beacvolleyCC/club-control-manager/actions/runs/46289810925), [Player Pages run 46289826105](https://github.com/beacvolleyCC/player_application/actions/runs/46289826105). Az eredeti PR-okban szereplő „TEST/draft/nem telepített” állapot **történeti, felülírja ez a LIVE bejegyzés**.

**LIVE Supabase:** `snqsxlyhontaepembaic`, célzott `cc_live_player_finance_competition_pass_refresh_v1_20261129` migráció sikeresen alkalmazva. `cc_player_finance_editor_refresh_passes_v1(uuid,text)`: `authenticated` EXECUTE=igen, `anon`=nem; nem jogosult bejelentkezett fiók hívására 42501 (rollbackes, adatot nem módosító ellenőrzés). Migráció előtt és után: 246 pénzügyi sor, 2773 audit, 3 csapatgrant, 447 forrásbérlet; a telepítés nem futtatta a frissítést. Az import gomb a már felvett `mass_passes` forrást egyezteti a versenyzői `beac_pass` tételekkel, kézi zárolásokat megőrizve. Külső munkafüzetet nem tölt le automatikusan.

**Felület:** Player Profil → Díjak és fizetési módok első elem az önálló, csak feljogosítottnak látható pénzügyi táblázatgomb. Külön ablak: kisebb cellák, olvashatóbb név/e-mail, kereső, nyitható szűrők, törlés, egy csapatnál rejtett választó; Frissítés célzott bérlet-egyeztetés. Manager Beállítások → Adminok és jogosultságok az eddigi adminadatlapban plusz Player pénzügyi checkbox és csapatscope; külön pénzügyi jogpanel nincs. A pénzügyi checkbox aktiválásához azonosított és aktív Player Auth-fiók kell.

**QA:** Manager PR 10/10 + Player PR 5/5 CI SUCCESS. TEST tranzakcióval visszagörgetett 1 bérlet létrehozás, idempotencia, 42501 cross-team tilalom, zárolt kézi adat megőrzése PASS. LIVE éles merge/build/Pages deploy SUCCESS. **Bejelentkezett valódi böngészős/iPhone UI E2E NINCS igazolva**; külön végigellenőrzendő a gomb, admin-mentés, team scope, Frissítés és az adatok egyezése. Nem állítjuk azt, hogy végponttól végpontig minden működést teszteltünk.

**Visszaállítás:** vészhelyzetben `REVOKE EXECUTE` az új LIVE frissítő RPC-nél és/vagy csapatgrantok célzott visszavonása; frontend PR revert új Pages kiadással. A meglévő pénzügyi rekordok és audit nem törlendők. A PIN-es külön Cloudflare TEST Worker-feladat változatlanul önálló.

---

# Club Control — Pénzügyek UI, admin-jogosultság és versenyzői BEAC-frissítés
**Dátum:** 2026-11-29
**Manager:** beacvolleyCC/club-control-manager · ág `fix/finance-ui-permissions-import-20261129` · draft PR #108
**Player:** beacvolleyCC/player_application · ág `fix/finance-ui-permissions-import-20261129` · draft PR #40

## Kért működés és kód
- Player Profil → Díjak és fizetési módok: csak a szerver által engedélyezett, önmagában álló „Pénzügyi táblázat” gomb a lenyitott panel első eleme; nincs magyarázó bekezdés, és az eredeti díj-/fizetési tájékoztatók a gomb alatt maradnak.
- A külön `finance-editor.html` nyitott ablakban kisebb, jobban olvasható táblázat; kereső állandóan elérhető, nyitható szűrők, szűrőtörlés; egyetlen engedélyezett csapat esetén nincs csapatválasztó, több esetén külön csapat vagy összes engedélyezett csapat.
- „Frissítés”: az új `cc_player_finance_editor_refresh_passes_v1(p_team_id,p_season)` RPC. Csak az engedélyezett csapat aktív játékosainak `beac_pass` soraival dolgozik, a rendszerben **már importált** `mass_passes` állományból. Nem tölti le önállóan a külső BEAC munkafüzetet, nem frissít más fee type-ot vagy tömegsport-bérletrekordot. Mentési és újraolvasási státusz külön ellenőrzött.
- Manager → Beállítások → Adminok és jogosultságok: ugyanabban az admin-szerkesztőben Player pénzügyi megjelenítés checkbox és csapatscope; külön pénzügyi jogpanel eltávolítva. Mentés a meglévő `cc_manager_finance_editor_grants_set_v1` szerveroldali Auth UID/grant logikán át. Admin törlése előtt az ismert Player-pénzügyi scope visszavonása is megtörténik.
- Az új pénzügyi szerep csak **már létező és aktív Player Auth-fiókhoz** aktiválható. Más e-mail-cím először létrehozható Manager-fiókként, de a checkbox későbbi aktiválásához az Auth/Player-fióknak léteznie kell. Hibára nincs jogosultsági megkerülés. Két külön RPC-mentés nem atomi; részleges hibára külön, egyértelmű üzenet van.

## SQL és biztonság
- Új verziózott SQL: `sql/20261129_player_finance_competition_pass_refresh_v1.sql`.
- TEST Supabase: `szzoubvhlwnojtzqjebc`; `cc_player_finance_competition_pass_refresh_v1_20261129` migráció sikeresen alkalmazva.
- Csak `authenticated` EXECUTE, `anon` tiltva; minden meghívás saját `auth.uid()` + Auth UID-hoz és aktív teamhez kötött `private.cc_player_finance_editor_can_v1` ellenőrzés.
- Kézi, `override_active=true` zárolt adatot nem ír felül; automatikus importot naplózza a közös `cc_player_fee_audit_v2382` táblába.
- **TEST tranzakcióval visszagörgetve:** 1 előkészített versenyzői bérlet létrejött; ugyanazon adatok ismételt frissítése idempotens. Másik csapat frissítése 42501 hibával tiltott. Zárolt kézi bérlet változatlan. Tranzakciók után 0 QA seed/0 tesztgrant/0 QA audit rekord.
- **LIVE Supabase:** `snqsxlyhontaepembaic`, ezen körben semmilyen SQL vagy új RPC telepítés NEM történt. A jelenlegi LIVE pénzügyi adatok változatlanok.

## QA és kiadás
- Manager PR #108 head `469ae8fa056282c69d0812cc6e5afd4b21847864`: 10/10 GitHub Actions workflow SUCCESS (beleértve LIVE debug safety gate, finance regression). 
- Player PR #40 head `0d64a39519c51458ab6067b8ddfb11f8fa49b5a3`: 5/5 GitHub Actions workflow SUCCESS (finance editor, PWA regressziók).
- **Még nincs bejelentkezett TEST böngészős E2E, iPhone UI ellenőrzés vagy publikált frontend TEST build.** A Cloudflare TEST Worker PIN-bejelentkezési gondja ettől független feladat.
- **Kiadási kapu:** friss TEST felület → jogosult/jogosulatlan belépési E2E → 1 és több csapatos szűrő, kézi zárolás és sorírás, a Manager/Player egyezése → célzott LIVE SQL review és telepítés → ennek igazolása után kontrollált Manager/Player PR merge → publikus host & mobil QA. LIVE főágba addig tilos merge.
- Rollback: először a grantok visszavonása, új refresh RPC `EXECUTE` megvonása szükség esetén; frontend változások PR revert-tel. Pénzügyi auditadat és meglévő díjrekord nem törlendő.
- Handover karbantartása kötelező minden további fejlesztési kör után.
