## 2026-12-16 – Egyszeri évzáró pályaütközés kivétel

- Jóváhagyott kivétel: 2026.12.18., 3. pálya, meglévő `20261218-EDZ-01` (18:30–20:00) és egyetlen, szeptember 1-től bérletes közösségi esemény, 18:30–22:00 időablakon belül. Kizárólag tiszta pályaütközés elengedése; csapatütközés, más esemény, más nap/pálya és második közösségi esemény nincs feloldva. Nincs eseményadat-módosítás vagy általános konfliktuskikapcsolás. Migráció: `sql/year_end_one_off_court_overlap_20261218.sql`; rollback: `sql/rollback_year_end_one_off_court_overlap_20261218.sql`. LIVE alkalmazás és célzott visszaellenőrzés szükséges.

## 2026-12-16 – Közösségi esemény: nyilvános jelentkezés kiadása

- A felhasználó kérésére az új közösségi események normál publikus edzésként kerülnek létrehozásra, külön oldal és vizuális módosítás nélkül. A Manager felületi zárás és a szerver kényszerített zárása megszűnik az új eseményeknél. Korábbi események és a normál edzéslogika változatlan. A féléves feltételnél az e-mailes bérletkeresés is eseményspecifikusan a megadott kezdődátum utáni vásárlásból választ; az eredeti hónap megmarad. Mentési és bérletellenőrző RPC-jogosultságok nem változnak. A nyilvános böngészős tesztet a felhasználó végzi; a telepített publikus router külön szintellenőrzése és OPEN form viselkedése továbbra sem igazolt. Nem jött létre esemény. Migráció és visszaigazolás az alábbi kiadási körben. Rollback: `sql/rollback_community_events_public_enable.sql`.

## 2026-12-16 – Közösségi esemény: LIVE adatbázis telepítve, online jelentkezés zárva

- Supabase LIVE migráció `cc_community_events_guarded_live_20261216`: sikeres. 11 módosított függvény + privát történeti bérletellenőrző segédfüggvény visszaolvasva. Anon és authenticated közvetlen helper EXECUTE tiltva, Manager mentési RPC jogosultság változatlan. Éles adatdarabszám előtte/utána: 108 esemény, 507 bérlet, 1603 jelentkezés, 0 közösségi esemény. Tényleges bérletadatok olvasásos ellenőrzése: 394 jogosult bérlet, 166 külön e-mail 2026.09.01-től. Korábbi izolált helper QA 8/8. Külön TEST környezet a felhasználó kérésére ebben a körben kihagyva.
- Manager felület főági kiadásra: három feltétel, név, szín, dátum, normál edzéslimit 40 változatlan, közösségi eseménynél max 200, ismétlés tiltva. Új közösségi esemény menthető belső eseményként; a publikus jelentkezést a szerver zárva tartja. Nem jött létre tényleges évzáró esemény. A publikus Worker/Apps Script útvonal nem igazolt, nyilvános E2E és Pages deploy visszaigazolása hiányzik. A közösségi esemény éles online publikálása nem kész. A rollback az előző függvénydefiníciókat tartalmazza; mentett közösségi esemény esetén külön ellenőrzés szükséges.

## 2026-12-16 – LIVE részkiadás előkészítése

- Közösségi esemény Manager szerkesztő, három szabály, mentés/visszaolvasás, publikus lista adatkontraktus, közvetlen foglalás/várólista és elfogadás DB ellenőrzés. A publikus regisztráció szerveroldalon zárva marad közösségi eseményeknél, amíg az éles publikus router nem igazolt. Normál események feltételei nem változnak. Az éles SQL alkalmazását és Pages kiadását külön vissza kell igazolni. Az előző TEST helper 8/8; teljes integráció és élő UI E2E nincs igazolva. Visszaállítás: sql/rollback_community_events_live_backend.sql (a közösségi eseményadatok megtartásával, külön ellenőrzéssel).

## 2026-12-16 – Közösségi események, általánosított draft (NEM LIVE)

- Jóváhagyott irány: a normál edzéslistában Közösségi esemény, szabad név, szín, három jelentkezési feltétel, szerkeszthető félévkezdő dátum. Manager UI draft: feltételes mezők, validáció, cache token `20261216-community-event-draft-v2`. A korábbi fix évzáró SQL tervet felváltja a generikus adatkontraktus.
- Részletes adatkontraktus és release gate: `docs/handover/COMMUNITY_EVENTS_20261216_DRAFT.md`. Szerveroldali perzisztencia, teljes pass/skill/waitlist/OPEN szabály, Manager státuszjelzés, Apps Script és publikus UI integráció még nyitott. A LIVE Apps Script szerkesztési hozzáférés hiányzik. Nincs élesítés, adatbázis-változás, esemény vagy igazolt E2E. A draft ágat nem szabad önmagában merge-elni.

## 2026-12-14 – Lila Középhaladó - Haladó opció visszaállítása

- A Manager Szint választó immár öt edzésszintet tartalmaz: Kezdő, Kezdő - Középhaladó (barna), Középhaladó, Középhaladó - Haladó (lila `#8856CD`), Haladó. Mentett lila szintváltozatok kötőjellel, nagykötőjellel vagy szóközzel felismerhetők; a tiszta Középhaladó nem tévesztendő össze a vegyes szinttel. Új edzés színválasztója a kezdeti szint színét mutatja.
- LIVE read-only aggregált ellenőrzés: négy meglévő vegyes középhaladó–haladó esemény két címkeformával. A választó az adatbázisban már használt `KÖZÉPHALADÓ–HALADÓ` értéket menti. Sem eseményadat, sem jogosultság nem módosult.
- Cache: `20261214-mass-mixed-level-v2`. Forrásellenőrzés megtörtént; LIVE deploy és bejelentkezett mentési teszt nem igazolt.

## 2026-12-14 – Tömegsport edzéstípus: Kezdő - Középhaladó

- Manager edzésszerkesztő Szint listájába új `KEZDŐ - KÖZÉPHALADÓ` opció, barna `#8B5E3C` alapértelmezett szín, szintváltáskor automatikus színfrissítés. Az összetett szint normalizálása és színezése megelőzi az önálló szintek felismerését; szerkesztésnél a mentett szín megmarad, ha a szintet nem módosítják. Az egyedi színválasztás továbbra is lehetséges.
- LIVE adatbázis read-only ellenőrzés: a `mass_events` táblán nincs szint- vagy színkorlátozó CHECK; az esemény mentő RPC-k szöveges szintet és színt kezelnek. DB-adat, séma, jelentkezési jogosultság és Player kód nem módosult. Nem jött létre tényleges edzés.
- PWA cache token `20261214-mass-mixed-level-v1`. Célzott forrásellenőrzés: egy új opció, barna fallback, szintváltás eseménykezelő, normalizálás és cache token. Valós mentés, bejelentkezett E2E, Player/jelentkezési kompatibilitás és LIVE publikálás még ellenőrizendő. Actions-keret kímélése: egy összevont commit, külön CI-futtatás nélkül.

## 2026-12-05 – Manager pénzügyi e-mail keresés, díjtétel-előzmények és játékosprofil Díjak (PR #113)

- A [PR #113](https://github.com/beacvolleyCC/club-control-manager/pull/113) 13/13 PR workflow sikeres; squash merge `f6b951f147eb998aec88101d9cb0cf10575015d1`. Új PWA cache token `20261203-player-fee-history-v2`.
- E-mailes, szerveroldali részleges keresés a pénzügyi naplóban; hónapszűrő, lapozás; díjcellánként saját előzmény, közös játékosprofil Díjak fül és teljes játékosnapló. A pénzügyi táblázatból és naplóból a profil megnyitható, ha a játékos jelen van a Manager játékoslistáján.
- TEST majd LIVE: verziózott `sql/20261203_finance_audit_search_v1.sql` read-only RPC. TEST ellenőrzés: 9 összes, 3-as lapok különböznek, e-mail 9 találat, tétel 5, nem létező e-mail 0. LIVE migráció sikeres, visszaellenőrzés 3246 összes, 3-as lapok különböznek, minta e-mail 179, tétel 1, nem létező e-mail 0. Anon EXECUTE=false, authenticated=true, hitelesítetlen TEST hívás AUTH_REQUIRED, jogosulatlan szintetikus LIVE JWT kontextus MANAGER_NOT_ALLOWED (42501). A globális finance view jog kötelező; csak csapatra szűkített jogosultság nem ad hozzáférést ehhez a globális végponthoz. Valódi befizetési és játékosadatok, adminjogok változatlanok.
- **2026-12-06 – utólagos kiadásellenőrzés:** LIVE GitHub Pages [#47576076985](https://github.com/beacvolleyCC/club-control-manager/actions/runs/47576076985) SUCCESS a squash merge commiton, majd [#47576138398](https://github.com/beacvolleyCC/club-control-manager/actions/runs/47576138398) SUCCESS a handover commiton (`e06cdf3654c97db3c6a4b4cadd1bad603cff3410`). A legutóbbi igazolt publikálás 2026-12-05 23:19:15 CET. A main QA [#47576077992](https://github.com/beacvolleyCC/club-control-manager/actions/runs/47576077992) és a további nyolc push workflow egyaránt SUCCESS (9/9); PR QA 13/13. LIVE kód és adatbázis kiadva; ehhez a kiadáshoz új Actions-futtatás nem szükséges.
- **2026-12-06 – felhasználói LIVE visszaigazolás:** a felhasználó kipróbálta az új pénzügyi funkciókat, és jelezte, hogy minden új funkció működik. A PR #113 funkcionális felhasználói elfogadása lezárva, nincs jelzett hiba. Külön mobil/desktop, különböző jogosultsági szerepkörök szerinti böngészős E2E tesztjegyzőkönyv nem készült; a korábbi szerveroldali jogosultsági ellenőrzések és CI eredményei érvényesek. Új tesztfuttatás vagy új kiadás ehhez nem szükséges. LIVE: https://beacvolleycc.github.io/club-control-manager/ .
- **Actions-keret:** a felhasználó jelzése szerint kimerült; egyenlegét külön nem igazoltuk. Új workflow-t ne indítsunk szükségtelenül. Javasolt a helyi és célzott tesztelés, közvetlen read-only DB ellenőrzés, összevont kiadás, érintett modulokra korlátozott CI és dokumentáció-only build elkerülése, ahol a hosting engedi. Teljes regressziós és biztonsági QA jelentősebb kiadás előtt maradjon. A jelen dokumentációs commit esetleges automatikus Pages buildjét a `[skip ci]` jelölés nem garantáltan akadályozza meg; CI/hosting beállítások nem változtak.
- Biztonsági maradvány: Manager és Player repository a GitHub metaadatok szerint továbbra is public; privát hosting átállás és teljes történeti titokvizsgálat külön nyitott. Nem változott a hosting és belépési mód.

## 2026-12-03 – LIVE Pénzügyek → Napló teljes előzmény, lapozás és hónapszűrő (PR #112)

**Utólagos kiadásellenőrzés:** a Manager GitHub Pages build+deployment [#47100277414](https://github.com/beacvolleyCC/club-control-manager/actions/runs/47100277414) **SUCCESS** a `43edf9b0b1e454433e7cb17fe019fe7ea04e4ef7` handover+alkalmazáskód állapoton. Ugyanezen körben a `Manager finance audit history QA` main-commit workflow is SUCCESS. A publikus `github.io` HTTP oldalt közvetlenül az ellenőrző eszközből nem sikerült megnyitni; belépett, valós felhasználós vizuális E2E nincs. A LIVE-ra kiadott kód és RPC igazolt, a böngészős QA maradt hátra.



**Kiváltó ok:** Manager app `loadFinanceAudit_()` csak `cc_manager_finance_audit_v1(p_limit:150)`-et hívott. A LIVE adatbázisban 3 245 releváns bejegyzés van, ebből 3 012 több mint két napos (az ellenőrzés időpontjában). Legrégebbi: 2026-09-18; a bejegyzések **nem vesztek el**. Ellenőrzött havi darabszámok: szeptember 66, október 1 274, november 1 672, december 233 (2026-12-03-i állapot).
- **Backend TEST majd LIVE:** új `public.cc_manager_finance_audit_page_v1(p_limit int,p_offset int,p_month text)` jogosultságellenőrzött, SECURITY DEFINER, read-only RPC; 100-os oldalméret a UI-ban, szerveroldali cap 150; teljes `total`, egyértelmű `created_at desc, row_key desc` rendezés, `Europe/Budapest` havi szűrő. `anon` és `PUBLIC` EXECUTE visszavonva, `authenticated` és `service_role` hozzáfér. Régi RPC nincs módosítva, így korábbi PWA-kompatibilitás megmarad. Verziózott SQL: `sql/20261203_finance_audit_page_v1.sql`.
- **DB VALIDÁCIÓ:** TEST 9 naplósor: jogosult Manager-jogosultság kontextusban két 3-as különböző oldal, hónaplekérdezés OK. LIVE ugyanez a jogosultsági kontextus: 3 245 összesen, szeptember 66, október 1 274, november 1 672, december 233; 3-3 soros különböző oldalak. LIVE metadata: anon EXECUTE=false, authenticated EXECUTE=true; jogosultsági check `private.cc_manager_can_v1('competition.fees','view',null)` megvan. Nem történt adatírás a pénzügyi táblákra.
- **Frontend:** `Pénzügyek → Napló` hónapválasztó, `Összes hónap`, `Előző/Következő`, `X–Y / összesen` számláló; 100-as lapok. CSS reszponzív, cache verzió `20261203-finance-audit-v1` az index és SW fájlban.
- **PR #112** [Manager full finance audit history](https://github.com/beacvolleyCC/club-control-manager/pull/112), main merge `bb81e503835d7b958ad3858f8ed14428c4f63e5f`. PR-n 12 releváns QA sikeres, köztük új `tests/manager-finance-audit-history.test.cjs` workflow. Main Pages build `47100223232` és main QA-k **kezdetben queued**, a publikálás eredményét ellenőrizni kell.
- **Nyitott:** az éles Manager bejelentkezett, mobilos/desktopos tényleges megjelenítés és Pages új verziójának HTTP ellenőrzése; teljes GitHub Pages publikálás előtt nem tekinthető végleg igazoltnak.
- **Következő:** Pages run `47100223232` ellenőrzése, bejelentkezett Manager Napló összes hónap / hónapszűrő / lapozás E2E, cache frissítés ellenőrzése. Magasabb szintű biztonsági terv változatlan: a Manager és Player repók továbbra is nyilvánosak, privát hosting átállás még hátravan.

## 2026-12-01 – Club Control security hardening: anon grants, e-mail-enumeration (LIVE + TEST)

**Scope:** read-only ACL/RLS review + targeted, verified DDL hotfixes; no player/booking/finance data modifications, no login-mode switch or domain migration.

- **TEST Supabase** (`szzoubvhlwnojtzqjebc`): revoked `PUBLIC`/`anon` EXECUTE on `public.cc_manager_admin_permissions_replace_v1(uuid,jsonb)`, retained `authenticated` and `service_role`. Metadata readback: anon=false; auth=true; service=true. Versioned SQL: `sql/20261201_test_admin_permissions_exec_lockdown.sql`.
- **LIVE Supabase** (`snqsxlyhontaepembaic`): revoked unnecessary API-role EXECUTE for internal trigger functions `cc_capture_competition_standings_history_v1()` and `rls_auto_enable()`, confirmed anon/auth=false; trigger bindings unchanged. SQL: `sql/20261201_live_internal_trigger_exec_lockdown.sql`.
- **LIVE Player privacy**: legacy `cc_player_email_eligible_v1(text)` replaced with invoker, syntactic-email-only compatibility handler; never reads player membership, so anonymous email enumeration eliminated even for cached old Player clients. Confirmed synthetic valid unknown address=true, malformed=false, no `public.players` dependency, `prosecdef=false`. SQL: `sql/20261201_live_player_eligibility_no_enumeration.sql`.
- **Player PR #42**: [security Player email privacy](https://github.com/beacvolleyCC/player_application/pull/42), squash `7693a75903124d977dda205e07c83c77f02b6aa9`; the extra pre-auth email-membership RPC was removed, OTP `shouldCreateUser:true` preserved. Player app/HTML/SW cache version synced: `20261201-player-login-privacy-v1`; static checks passed. The Player GitHub Pages workflow `46650151107` concluded SUCCESS; relevant four QA workflows also success.
- **Why sign-up remains enabled:** 2026-12-01 read-only LIVE aggregate: 52 active players, 48 active players with matching Auth e-mail, 4 without; switching to `shouldCreateUser:false` would prevent first login for these players. Unknown e-mails can still request OTP through Supabase Auth, but verified Auth account alone has no Player data access without `players.auth_user_id` linkage and team RLS. Follow-up: monitor abuse/rate limits and consider CAPTCHA if exposed to automated sign-ups.
- **Supabase security advisor after fixes (LIVE):** anonymous SECURITY DEFINER executable 8→5; authenticated 134→131. Remaining flags include guest PIN-auth endpoints (intended public entry points requiring careful per-function review), leaked-password protection disabled, public `citext` extension, and 8 mutable-search-path warnings. Do not blanket-revoke guest endpoints or modify search_path without dependency QA.
- **No passkey rollout yet**: Supabase WebAuthn is experimental. Pick a stable owned domain/relying-party ID before enabling; changing RP ID invalidates existing passkeys. Keep email OTP fallback. Manager/Player GitHub repositories still PUBLIC until separate verified hosting migration/private transition.
- **Outstanding QA:** actual signed-in Player OTP end-to-end including first-time player, Guest PIN E2E, historical Git secrets scan across every commit, security definer deep audit, Auth rate-limit/CAPTCHA, GitHub private hosting plan and full data-export review. No encryption-key rotation occurred; none of the flagged warnings proves breach.

## 2026-12-01 – Vendégoldal Névsor lenyitó háromszög

- A LIVE GitHub Pages forrás `vendeg/index.html` főágában a Névsor lenyitó korábbi `⌄` szövegnyílja egységes, CSS border-alapú kis háromszögre cserélve (`5px/5px/7px`), a Manager meglévő `cc-filter-triangle` stílusával azonos geometriával.
- Zárt állapotban lefelé, nyitott állapotban 180 fokkal felfelé fordul. Nincs változás a névsor, posztbontás, RSVP, PIN és adatbázis logikájában.
- Commit: `9958732976b06268d99ab8ea257f42da005f5407`. JavaScript szintaktikai ellenőrzés sikeres. A Pages publikus deploy és bejelentkezett vizuális QA külön nem igazolt.

## 2026-12-01 – LIVE vendégoldal rendezettebb, HU/EN posztstatisztika (PR #111)

- **Elkészült, mainbe merge-elve:** [PR #111](https://github.com/beacvolleyCC/club-control-manager/pull/111), squash `68b1bad175d4d769048b3e36894aeb0a670a7110`.
- `vendeg/index.html`: a posztonkénti bontás kikerült az edzéskártya állandó létszámmezője alól; csak a lenyitott `Névsor` rész tetején látszik, kompakt 10px jelölőkkel. Az edzés címe, csapatnév, jelentkezési csúszka, megjelenő létszám változatlan.
- Magyar rövidítések: `F/SZ/C/Á/L`; angol rövidítések: `S/OH/MB/OPP/L`; nem meghatározott poszt `—`. A névsorban a játékosok posztjait is a felület nyelvének megfelelő rövidítés mutatja. A felület HU/EN kapcsolója újrarendereli a névsort.
- **Teszt:** inline JS szintaktikai ellenőrzés sikeres; a `main` fájlban az új posztelhelyezés, EN rövidítés és a PIN/RVSP kód megmaradása ellenőrizve. DB-adat és Supabase schema nem változott ebben a körben.
- **LIVE release:** a kód `main`-be került. Publikus GitHub Pages deploy és belépett mobil/desktop E2E még nincs igazolva, ezért nem állítjuk, hogy a publikus URL-en már látható.
- **Következő:** Pages deploy ellenőrzés; HU/EN váltás, keskeny képernyő, lenyitás és létszám/posztösszesítő kézi QA a publikus `/vendeg/` oldalon.

## 2026-12-01 – LIVE vendégoldali edzésnévsor, posztbontás (PR #110)

**Elkészült és mainbe merge-elve:** [Manager PR #110](https://github.com/beacvolleyCC/club-control-manager/pull/110), squash commit `70f344091d493fcbc5e9d36a138dc7f121bad094`.
- Tényleges vendégoldal: `vendeg/index.html`, publikus útvonal `https://beacvolleycc.github.io/club-control-manager/vendeg/` (GitHub Pages, NEM a régi beac-edzesek Cloudflare Worker).
- Edzésenként lenyitható, csak olvasható névsor: `going` jelentkezők, név, poszt, vendégmegjelölés, vendégek a névsor végén. Posztbontás: F/SZ/C/Á/L, ismeretlen poszthoz „—”; a lekérdezés ugyanarra a jogosultság/aktív/tagság logikára épül, mint a korábbi `goingCount`.
- HU/EN fordítások, reszponzív névsor, edzéskártya állapot frissítése után a lenyitott névsor megmarad. Nincs önálló szerkesztési lehetőség, a PIN és RSVP logika változatlan.
- LIVE Supabase: `snqsxlyhontaepembaic`, célzott `cc_guest_week_v1` függvénymódosítás ténylegesen lefuttatva. Visszaolvasással igazolva: `roster`, `position`, vendégsession-ellenőrzés a definícióban. A SQL forrás: `sql/cc_guest_week_live_roster_20261201.sql`. A korábbi PIN/session, jogosultsági és eseményszűrés megmaradt.
- Ellenőrzött teszt: az inline JavaScript szintaktikai ellenőrzés sikeres; a `main` fájlban a szükséges megjelenítő kód, LIVE Supabase projektazonosító és TEST projektazonosító hiánya ellenőrizve. DB fenti visszaolvasása sikeres.
- **Nyitott:** a GitHub Pages publikus HTTP oldal új verziója nem volt ellenőrizhető (az eszközből a github.io weboldal elérése nem sikerült); nincs igazolt valós PIN-es mobil/desktop E2E, nincs bizonyított deploy-eredmény. A főági merge önmagában nem egyenlő a böngészőben látható kiadással. A felhasználó által használt linket frissítve kell ellenőrizni (cache/Pages publikáció).
- **Következő kör:** Pages deployment állapotának és publikus HTTP kódjának ellenőrzése, bejelentkezett E2E összehasonlítás Manager/Player névsorral, mobil reszponzivitás. LIVE `availability` és játékos rekordok nem módosultak.

# CLUB CONTROL — AKTUÁLIS KÖZÖS HANDOVER · 2026-11-30

**Ez az aktuális állapot forrása:** [HANDOVER_20261130_PROJECT_STATUS](docs/handover/HANDOVER_20261130_PROJECT_STATUS.md). A lejjebb olvasható régebbi dátumú „TEST/draft/nem telepített” bejegyzések **történeti pillanatképek**, amelyeket a későbbi LIVE kiadások felülírtak. A handovereket minden további fejlesztési kör végén aktualizálni kell.

| Modul | Kiadás és QA | Fennmaradó munka |
| --- | --- | --- |
| Manager LIVE | PR #108 és #109 merge, [Pages #46390169616](https://github.com/beacvolleyCC/club-control-manager/actions/runs/46390169616) SUCCESS | Bejelentkezett felületi E2E |
| Teljes admin | SQL `mass.guests` allowlist javítás LIVE és TEST, 16/16 tranzakciós mentési QA PASS; [CI #46390170125](https://github.com/beacvolleyCC/club-control-manager/actions/runs/46390170125) PASS | A felhasználó által elmentett pipa visszaolvasása és UI E2E; a javítás nem változtatott meglévő jogosultságokon |
| Player LIVE | Player PR #40 és #41 merge, [Pages #46321402837](https://github.com/beacvolleyCC/player_application/actions/runs/46321402837) SUCCESS | Pénzügyi UI, szűrők, téma és szerveroldali jogosultságok belépett E2E |
| Manager vendég | PR #105 korábban LIVE kiadva; Pages és CI sikeres | Valós vendég PIN/jelenlét → névsor/áttekintés és Player szinkron ellenőrzés |
| Admin Adatbázis + TEST PIN | [PR #106](https://github.com/beacvolleyCC/club-control-manager/pull/106) draft, TEST build/CI készült | Cloudflare Worker deploy blokkolt `manager-test` environment titkoknál; PIN beállítás + UI E2E; nem LIVE |
| Finance Analytics / automatizált release | [PR #99](https://github.com/beacvolleyCC/club-control-manager/pull/99), #98, #97 nyitott draft | TEST-validálás és célzott release, nem azonos a LIVE szerkesztővel |
| V2 / HU-EN lokalizáció | [PR #89](https://github.com/beacvolleyCC/club-control-manager/pull/89) draft | Egységes fordítás és V2 integráció; még nem LIVE |

**Környezet:** LIVE Supabase `snqsxlyhontaepembaic`, TEST Supabase `szzoubvhlwnojtzqjebc`. A korábbi CI és kiadási futások sikere nem igazolja a hiányzó belépett E2E-t. **Következő sorrend:** (1) rövid Manager/Player LIVE E2E és 16 jog visszaolvasás, (2) biztonságos TEST Worker-kapcsolat + PR #106, (3) vendég teljes Manager/Player útvonal, (4) Analytics/release, (5) V2 és régi PR-ok rendezése. Visszaállítás: frontend PR revert + Pages rebuild; célzott SQL rollback/jogvisszavonás, éles adatok és audit megtartásával.

---

# CLUB CONTROL MANAGER – TELJES ADMIN JOGOSULTSÁG MENTÉSE · 2026-11-30

**Hiba:** Adminok és jogosultságok → „Teljes admin” a UI-n mind a 16 modult kijelölte, de a LIVE `cc_manager_admin_permissions_replace_v1` függvény engedélyezett moduljai közül kimaradt `mass.guests`. Az adatbázis `MANAGER_PERMISSION_MODULE_INVALID:mass.guests` hibával elutasította a teljes jogosultságmentést. Egyedi pipák működtek, ha nem tartalmazták a Vendégek modult.

**Javítás:** verziózott SQL: `sql/20261130_manager_full_admin_mass_guests_v1.sql`. A meglévő szerverfüggvény jogosultsági modullistája kiegészült `mass.guests` elemmel; a további audit, self-settings-edit védelem és többi jogosultsági ellenőrzés változatlan. Nem kellett frontend módosítás.

**Adatbázis:** TEST migráció `cc_manager_full_admin_mass_guests_v1_20261130` alkalmazva, valós Manager auth-jogosultságot szimuláló, teljes 16 modulra vonatkozó mentési teszt sikeres, TRANSACTION ROLLBACK. LIVE migráció `cc_live_manager_full_admin_mass_guests_v1_20261130` alkalmazva, hasonló 16 soros mentési próba sikeres és ROLLBACK. `authenticated` EXECUTE fennmaradt, `anon` nincs engedélyezve. Az éles kérdéses admin-fiók jogai változatlanul 15 sor, `mass.guests` még nincs automatikusan hozzáadva: a Managerben a „Teljes admin” + „Mentés” most már végrehajtható.

**Kiadás:** csak backend SQL-módosítás, LIVE-on már aktív; GitHub workflow `manager-full-admin-guests-qa.yml` ellenőrzi a frontend és backend engedélyezett modulok pontos egyezését. Nyitott: tényleges bejelentkezett UI-kattintásos E2E; nem módosítottunk felhasználói éles jogosultságokat. Visszaállítás: eredeti `cc_manager_admin_permissions_replace_v1` definíció visszahelyezése SQL-migrációval (előbb ellenőrizni az időközben már kiadott vendégjogosultságokat); nem törlendő admin/audit adatok.

---

# CLUB CONTROL – LIVE kiadás: Player/Manager pénzügyi finomítások (2026-11-29)

**LIVE KIADVA:** Manager [PR #108](https://github.com/beacvolleyCC/club-control-manager/pull/108) squash merge `80e80368fc29fe8a23e0400dd97297bb13635ae5`; Player [PR #40](https://github.com/beacvolleyCC/player_application/pull/40) squash merge `7c739ae78884c8070a723cd53e4de2f7299550bd`. GitHub Pages éles deploy **sikeres**: [Manager Pages run 46289810925](https://github.com/beacvolleyCC/club-control-manager/actions/runs/46289810925), [Player Pages run 46289826105](https://github.com/beacvolleyCC/player_application/actions/runs/46289826105). Az eredeti PR-okban szereplő „TEST/draft/nem telepített” állapot **történeti, felülírja ez a LIVE bejegyzés**.

**LIVE Supabase:** `snqsxlyhontaepembaic`, célzott `cc_live_player_finance_competition_pass_refresh_v1_20261129` migráció sikeresen alkalmazva. `cc_player_finance_editor_refresh_passes_v1(uuid,text)`: `authenticated` EXECUTE=igen, `anon`=nem; nem jogosult bejelentkezett fiók hívására 42501 (rollbackes, adatot nem módosító ellenőrzés). Migráció előtt és után: 246 pénzügyi sor, 2773 audit, 3 csapatgrant, 447 forrásbérlet; a telepítés nem futtatta a frissítést. Az import gomb a már felvett `mass_passes` forrást egyezteti a versenyzői `beac_pass` tételekkel, kézi zárolásokat megőrizve. Külső munkafüzetet nem tölt le automatikusan.

**Felület:** Player Profil → Díjak és fizetési módok első elem az önálló, csak feljogosítottnak látható pénzügyi táblázatgomb. Külön ablak: kisebb cellák, olvashatóbb név/e-mail, kereső, nyitható szűrők, törlés, egy csapatnál rejtett választó; Frissítés célzott bérlet-egyeztetés. Manager Beállítások → Adminok és jogosultságok az eddigi adminadatlapban plusz Player pénzügyi checkbox és csapatscope; külön pénzügyi jogpanel nincs. A pénzügyi checkbox aktiválásához azonosított és aktív Player Auth-fiók kell.

**QA:** Manager PR 10/10 + Player PR 5/5 CI SUCCESS. TEST tranzakcióval visszagörgetett 1 bérlet létrehozás, idempotencia, 42501 cross-team tilalom, zárolt kézi adat megőrzése PASS. LIVE éles merge/build/Pages deploy SUCCESS. **Bejelentkezett valódi böngészős/iPhone UI E2E NINCS igazolva**; külön végigellenőrzendő a gomb, admin-mentés, team scope, Frissítés és az adatok egyezése. Nem állítjuk azt, hogy végponttól végpontig minden működést teszteltünk.

**Visszaállítás:** vészhelyzetben `REVOKE EXECUTE` az új LIVE frissítő RPC-nél és/vagy csapatgrantok célzott visszavonása; frontend PR revert új Pages kiadással. A meglévő pénzügyi rekordok és audit nem törlendők. A PIN-es külön Cloudflare TEST Worker-feladat változatlanul önálló.

---

# Club Control — AKTUÁLIS HANDOVER · 2026-11-29 · Pénzügyek Manager/Player finomítás (TEST)

**Fejlesztési ág:** `fix/finance-ui-permissions-import-20261129`; [Manager PR #108](https://github.com/beacvolleyCC/club-control-manager/pull/108), [Player PR #40](https://github.com/beacvolleyCC/player_application/pull/40) — draft, egyik sincs LIVE mainben. Kérések: Player pénzügyi gomb a Profil → Díjak és fizetési módok első elemeként, kompakt táblázat/nyitható szűrők, Manager egyesített Adminok és jogosultságok csapatszűkített pénzügyi checkbox, valamint célzott BEAC versenyzőibérlet-egyeztetés.

**PWA cache:** Manager `index.html` és `sw.js` `20261129-finance-ui-v2` verziójelre váltott; az ellenőrző PR head cache commit `f87cd6b6`.

**Kód:** Manager külön finanszírozási jogosultságpanel megszűnt; új admin-szerkesztő jelölő és csapatlista, szerveroldali grant RPC-vel. Player táblázat Frissítés gombja új, szigorúan csapatszűkített `cc_player_finance_editor_refresh_passes_v1` RPC-t hív (a korábban importált `mass_passes` forrásból), nem puszta újraolvasás. **TEST Supabase migráció alkalmazva**, LIVE DB/Worker/Pages nem változott ebben a körben.

**QA:** TEST 1 bérlet frissítés + ismétlés (idempotens), másik csapat tiltása, kézi zárolás megtartása tranzakcióval ROLLBACK, 0 maradandó próbaadat. GitHub Manager CI **10/10 PASS** commit `469ae8fa`, Player CI **5/5 PASS** commit `0d64a395`. Valódi belépett TEST UI E2E még hiányzik. Új Manager emailhez Player pénzügyi hozzáférés csak az aktív Player Auth-fiók tényleges létrejötte után aktiválható. Ne merge-elj LIVE-ra amíg a függő SQL és felületi QA nincs kész.

**Részletes átadás:** [HANDOVER_20261129_FINANCE_UI_PERMISSIONS_IMPORT](docs/handover/HANDOVER_20261129_FINANCE_UI_PERMISSIONS_IMPORT.md). A korábbi LIVE pénzügyi alapmodul már főágon van, az új kör kizárólag draft PR. TEST PIN probléma külön fejlesztés.

---

# AKTUÁLIS HANDOVER — 2026-11-29 · Player pénzügyi táblázat delegált szerkesztéssel

**Funkció:** Player → Profil → Díjak és fizetések → csak feljogosítottaknak látható, lenyitható „Pénzügyi táblázat szerkesztése”, külön ablak. Ugyanazon LIVE pénzügyi díj-override és audit-tábla, mint Manager. Csapatszűrés és jogosultságkiosztás: Manager → Beállítások → Player pénzügyi rögzítési jogosultság; globális settings.edit adminhoz kötve.

**GitHub:** Manager [PR #107](https://github.com/beacvolleyCC/club-control-manager/pull/107), Player [PR #39](https://github.com/beacvolleyCC/player_application/pull/39). Külön feature ágon QA után LIVE kiadásra előkészítve. Előző Manager funkciók és LIVE debug védelmek megtartva.

**Adatbázis:** TEST Supabase `szzoubvhlwnojtzqjebc` scoped + hardened migráció és tranzakcióval visszagörgetett teljes engedélyezett/másik-csapat tiltott read/write, audit, admin jogosultságkiosztás teszt sikeres. LIVE Supabase `snqsxlyhontaepembaic`: `cc_player_finance_editor_scoped_v1_20261129` migráció sikeresen alkalmazva; `private.cc_player_finance_editor_grants_v1` csak egyetlen fiókhoz tartalmaz 3 csapatgrantot, a BEAC Férfi „Teszt játékos” fiókhoz. LIVE Auth-JWT szimuláció: ezen a fiókon mindhárom csapat olvasható; egy másik Player-fiók teljesen elutasítva. Audit minden mentésnél szerveroldali.

**Még szükséges:** a két frontend main merge/deploy és a valódi bejelentkezett Player/Manager UI E2E igazolása. A sikertelen buildet TILOS késznek állítani. Emergency SQL rollback: `sql/rollback_player_finance_editor_v1.sql`; részletek: [HANDOVER_20261129_PLAYER_FINANCE_EDITOR](docs/handover/HANDOVER_20261129_PLAYER_FINANCE_EDITOR.md). A PIN-es TEST Worker (PR #106) külön feladat, nem kapcsolódik ide.

---

# Club Control – 2026-11-23 LIVE vendégintegráció: DB + Manager main kiadva, publikus deploy ellenőrzendő

**Feladat:** a vendég a Versenysport → Edzések névsorában és létszámában, az Áttekintés jelenléti mátrixának legvégén szerepeljen; a Managerből vendégprofil (név, e-mail, poszt, csapat-hozzáférés, PIN reset, aktív státusz) szerkeszthető legyen.

**GitHub LIVE main:** PR [#105](https://github.com/beacvolleyCC/club-control-manager/pull/105) squash merge **f35efd452c5348516d614797518f62f583404860**; a main `app.js` visszaolvasva már `cc_manager_events_with_guests_v1`, `cc_manager_event_roster_with_guests_v1` és `cc_manager_rsvp_matrix_with_guests_v1` olvasókat használ. A vendég a normál játékosok mögé rendeződik, külön „Vendég” jelzéssel; a teljes létszámban benne van és mellette vendég bontás szerepel; a vendég sorából jogosultsággal megnyitható a Tömegsport → Vendégek szerkesztő. Az igazolás és sportorvosi mezők vendégeknél rejtve.

**LIVE Supabase:** `snqsxlyhontaepembaic`, sikeres `cc_live_guest_manager_roster_overview_position_20261123` migráció (3 verziózott SQL-fájlból: `cc_guest_position_profile_20261123.sql`, `cc_competition_position_4es_alias_20261123.sql`, `cc_guest_overview_matrix_20261123.sql`). Új overview RPC elérhető, módosított guest profile save/list és roster RPC telepítve; öt kapcsolódó Manager RPC anon EXECUTE=false / authenticated EXECUTE=true ellenőrizve. Valós vendég-RSVP adatokhoz nem nyúltunk. LIVE összesítés szerint 1 érvényes „going” vendég RSVP maradt. Visszaállítási SQL a `sql/rollback_guest_live_20261123.sql` fájlban, viszont rollback csak külön óvatos eljárással.

**QA:** PR head `313555cf440984e70b707422f4f7bf91f8f5609a`: 9/9 GitHub Actions PR workflow sikeres; Manager main kód visszaolvasva. **Korlát:** A publikus GitHub Pages telepítés végleges sikerét és a bejelentkezett LIVE Manager UI E2E-t ebben a munkamenetben nem sikerült igazolni (közvetlen HTTP elérés hibázott). NEM állítjuk, hogy a felhasználói böngésző már az új JS-t tölti be. A Player app nem módosult. Következő ellenőrzés: GitHub Pages deployment success + kemény újratöltés + 1 vendég a megfelelő esemény névsorának végén, áttekintés utolsó oszlopában és létszámban; Manager Vendégek szerkesztés jogosultsággal.

---

# Club Control — 2026-11-23: vendégek utolsó oszlopban + Manager vendégprofil szerkesztésének megnyitása (TEST)

**Hibajelzés:** a LIVE Managerben a vendég továbbra sem látszik az Edzések névsorában/Áttekintésben, noha a posztösszesítésben igen. **Kiváltó ok:** PR #105 nincs merge-elve a LIVE `main` ágba; a `main` még `cc_manager_events_v1` / `cc_manager_event_roster_v1` RPC-t használ, és a vendéges Áttekintés RPC még hiányzik LIVE DB-ből.

**Éles adatok ellenőrizve, csak olvasva:** 1 aktív vendégprofil, 1 `going` RSVP, a vendég esemény/csapat hozzáférése érvényes, 0 vendég csapattagság a hagyományos `team_memberships` táblában, ezért a vendég nem szerepel a hagyományos névsorban, nem duplikált a meglévő összesítésben.

**Kódfejlesztés:** `feature/guest-roster-count-position-20261123` / PR #105. A vendégek az Edzések gyors és részletes névsorában, valamint az Áttekintés mátrixában a normál játékosok UTÁN szerepelnek; a fő létszám részei és `(N vendég)` bontást kapnak. A vendégek saját poszttal rendelkeznek, sportorvosi/igazolási státusz nélkül. Jogosultság esetén a vendég neve melletti profilgomb és az Áttekintésben a vendégoszlop fejléce a Manager `Tömegsport → Vendégek` szerkesztőjéhez navigál. Más felhasználónál a szerkesztőgomb nem jelenik meg. Külön vendég PIN vagy Manager belépés nem módosult.

**TEST DB javítva:** `cc_guest_profile_dedup_preserve_test_20261123` migráció; a névsor SQL-ben `isGuest` profil duplikációvédelme, a pozíció visszafelé kompatibilis mentése. Éles DB adat vagy séma most NEM változott. Kódverzió `fa900f5269ea473b7cfc2fe674cbd467df7e24e1`: 9/9 GitHub Actions QA sikeres, beleértve a vendég utolsó helyének, sportorvosi mező elrejtésének, jogosult editorhivatkozásának és RPC bekötésének regressziós tesztjeit.

**Release blokk:** hitelesített TEST böngészős E2E és Player-egyeztetés nem történt; PR #105 továbbra is draft. LIVE schema+frontend telepítése csak együtt és a repo `AGENTS.md` kiadási szabályai szerint; jelen állapotban a LIVE felület változatlan. Handover minden kör után frissítendő.

---

# Club Control — 2026-11-23: vendég Áttekintés / Edzések / poszt integráció (TEST, KIADÁS ELŐTT)

**Felhasználói igény:** a vendégek a Manager versenysport Áttekintés jelenléti táblában és Edzések névsorában is látszódjanak. A teljes „Jövök” létszám mellett jelenjen meg az ebből vendégként érkezők száma, pl. `12 (2 vendég)`; a vendégprofil posztot szerkeszthet, a normál játékoshoz hasonlóan, igazolási/sportorvosi mezők nélkül.

**Fejlesztési ág:** `feature/guest-roster-count-position-20261123` (a korábbi vendéglista PR #104 ágáról), külön PR a főágra. Manager `app.js`: `cc_manager_events_with_guests_v1` eseményfeed, `cc_manager_event_roster_with_guests_v1` névsor; kártyán összes létszám + külön `guestCount`; névsorban `Vendég` megjelölés; `cc_manager_rsvp_matrix_with_guests_v1` Áttekintés mátrix; vendégprofil `position` mentés és megjelenítés. Vendég sorában sportorvosi/igazolási státusz nem látszik. A szezonális poszt RPC már tartalmazza a vendég jelentkezéseket.

**TEST DB:** `szzoubvhlwnojtzqjebc`. Sikeresen alkalmazott migrációk: `cc_guest_position_profile_test_20261123`, `cc_guest_overview_matrix_test_20261123`. Verziókezelt SQL: `sql/cc_guest_position_profile_20261123.sql`, `sql/cc_guest_overview_matrix_20261123.sql`. A második RPC a meglévő jogosultságvizsgált overview olvasóból indul; az új RPC-re anon EXECUTE=false, authenticated EXECUTE=true. **Nem volt LIVE DB módosítás, LIVE frontend deploy, sem vendég RSVP írás.**

**Automatikus QA (2026-11-23):** commit `fcf33c222cd4ee79e244a52f67d74089070b3152` mellett 9/9 GitHub Actions workflow sikeres, benne a `Manager competition training roster QA`, `Manager guest administration safety QA`, `LIVE debug preview safety gates` és Sport Scoring QA. A régi RPC stringet ellenőrző regressziós tesztet az új vendégnévsor RPC-hez aktualizáltuk. Az anon EXECUTE tiltás TEST DB-ben ellenőrzött. LIVE DB aggregált olvasás: 1 aktív vendégprofil és 1 going vendég RSVP; LIVE adatírás nem volt.

**Poszt-kiegészítés:** TEST migráció `cc_guest_position_alias_4es_test_20261123`, verziózott `sql/cc_competition_position_4es_alias_20261123.sql`: a `4-es ütő` posztot a szélütő/SZ aggregációba is besoroljuk. Manager `ccPositionKey_` ugyanezt követi. Ez a módosítás sem került LIVE-ra. Az utolsó kódcommit `aa2de6e17738500674209755c3cbc6c40743e818` automatikus QA-ja: 9/9 sikeres GitHub Actions workflow; bejelentkezett TEST/LIVE UI E2E továbbra sem igazolt.

**Nyitott kiadási kapu:** TEST bejelentkezett jogosultság és vendég RSVP E2E; Áttekintés (mátrix) + Edzések (kártya és névsor), csapatszűrés és létszám-egyezés; Player oldali névsor és létszám még külön integrálandó; LIVE DB migráció csak hitelesített release ellenőrzés után. **Ne állítsuk, hogy LIVE-ban elkészült.**

---

# Club Control — 2026-11-23: vendégbelépési diagnózis és vendéglista javítás (nem élesített)

**Ellenőrzött LIVE diagnózis:** a `cc_guest_login_v1` email-regex helyes, nincs szükség Supabase Auth fiók létrehozására. A LIVE `cc_guest_profiles_v1` táblában 1 vendégprofil van, amelynek mind `players.active`, mind `cc_guest_profiles_v1.active` mezője false, így nem léphet be email+PIN-nel. Nem módosítottunk felhasználói adatot vagy PIN-t. Manager `main` már tartalmazza a `renderMassGuests_` admin listát és az `cc_guest_admin_save_v1` mentési folyamatot; a korábbi állítás, hogy a funkció egyáltalán nincs mainben, elavult.

**Fejlesztési ág:** `fix/guest-directory-clarity-20261123`, commit `5c4cfd35103d20771e60e0517bcdc6e1bf5f548f`: keresés, aktív/inaktív szűrő, összesítés, egyértelmű belépési útmutató a Manager Vendégek listán. **Nincs LIVE deploy, nincs DB írás, valódi belépési E2E még hátra van.** Következő lépés: CI és bejelentkezett UI QA, megfelelő vendégprofil adminoldali aktiválása/jóváhagyott új próba-profil és PIN, majd valós belépési E2E.

---

# Club Control — 2026-11-23: vendégbelépési hibajelzés és vendégkezelő fejlesztési igény

**Aktuális hibajelzés és folytatás:** [vendégbelépési vizsgálat / Vendégek modul követelmények](docs/handover/HANDOVER_20261123_GUEST_LOGIN_REVIEW.md). Új teszt-emailnél „hibás email” üzenet jelentkezik. A korábbi ellenőrzés szerint LIVE-ban még 0 vendégprofil volt és a teljes Manager/Player vendégintegráció nincs élesítve; a konkrét hiba visszaellenőrzése és a valódi vendégprofil-létrehozás E2E-je nyitott. Ez a kör csak handover-dokumentáció: nincs LIVE kód- vagy adatbázis-módosítás.

**Állandó munkaszabály:** minden fejlesztési kör végén aktualizálni kell ezt a fájlt és a részletes handovert; megkülönböztetni a kódba bekerült, telepített és végponttól végpontig ellenőrzött állapotot.

---

# Club Control — LIVE vendégoldal URL (2026-11-23)

**Friss átadás:** [HANDOVER_20261123_LIVE_GUEST_URL](docs/handover/HANDOVER_20261123_LIVE_GUEST_URL.md). A vendégoldal éles URL-je `https://beacvolleycc.github.io/club-control-manager/vendeg/`. GitHub Pages és nyilvános HTTP smoke sikeres. A vendégoldal a LIVE Supabase-hoz kapcsolódik; a szükséges vendég RPC-k és a 3 állású RSVP migráció telepítve. **Még nincs LIVE vendégprofil, és a Manager/Player vendégkezelés nincs összevonva a főágba.** A teljes működés E2E ellenőrzése nyitott. Az éles Manager debug panel linkeli a vendégoldalt. `beacvolley.hu/vendeg` Cloudflare URL még nem készült el.

---

# Club Control — LIVE Manager védett debug (2026-11-22)

**Legfrissebb átadás:** [HANDOVER_20261122_LIVE_GATED_DEBUG](docs/handover/HANDOVER_20261122_LIVE_GATED_DEBUG.md). LIVE-ban szerveroldali debug feature flag migráció fent, **alapból mindenkinél OFF**. Manager PR #102 csak jogosult adminnak látható, adatot nem író vendégjelentkezési szimulációt készít. A meglévő Manager-belépést nem módosítja. A felhasználói e-mail konkrét azonosítása szükséges az aktiváláshoz. Vendégmodul PR #101/#38/#1 **nem kerül élesítésre** ezzel.

---

# CLUB CONTROL – LIVE forma a lejátszott meccseken ÉS a tabellákban (2026-11-15)

**Aktuális handover:** [LIVE CURRENT FORM – PLAYED & STANDINGS](docs/handover/HANDOVER_20261115_LIVE_FORM_ON_PLAYED_AND_STANDINGS.md). Manager [PR #95](https://github.com/beacvolleyCC/club-control-manager/pull/95), Player [PR #35](https://github.com/beacvolleyCC/player_application/pull/35) beolvasztva. A közös `canonicalFormCards` alapján mindkét alkalmazásban a közelgő és a már lejátszott meccsek mutatják az aktuális formát; a Manager Áttekintés/Tabella és Player rögzített tabellarész sorrendje **helyezés → trendnyíl → csapatnév**, alatta az utolsó öt eredménypont. A trend a csapatforma jelzése, nem helyezésmozgás; a lejátszott meccseken sem a meccsnapra visszaszámított adat. Manager LIVE frontend merge `cedc10f03da08ae232e5e52a41052df19650b110`; Player `8be92d04062a81b60a294c9466dd0cb7f7baa54e`. Központi DB írás és V2 TEST módosítás **nem volt**. Bejelentkezett mobilos vizuális E2E még ellenőrzendő.

---

# Club Control – LIVE MECCSEK: SZÍNEZETT BAJNOKI KATEGÓRIÁK (2026-11-15)

**Frissítés:** [Manager összesített Meccsek bajnoki színek handover](docs/handover/HANDOVER_20261115_LIVE_MATCH_AGGREGATE_LEAGUE_COLORS.md). PR #93 beolvasztva. A négy kategória (Női I., Női II/B, Férfi I/A, Férfi I/B) a beállított BEAC-csapatszínt kapja, a csoportkártyákon és a meccskártyákon is. Csak az összesített Meccsek nézet változott. Player, LIVE Supabase és V2 TEST érintetlen. A bejelentkezett iPhone/böngésző vizuális E2E még külön ellenőrzendő.

---

# Club Control – LIVE csillag nélküli helyezés + SVG trendikon (2026-11-15)

**Újabb UI handover:** [csillag nélküli helyezés és tőzsdei mini trendnyíl](docs/handover/HANDOVER_20261115_LIVE_TREND_SVG_RANK_NO_STAR.md). Manager PR #92 és Player PR #33 beolvasztva; mindkét GitHub Pages éles telepítés és a kapcsolódó QA sikeres. A tárolt részleges rang továbbra sem hivatalos, ennek jelzése tooltipben/tájékoztatásban marad; a kártyák és a Manager Áttekintés nem tesz csillagot a helyezés után. Nincs LIVE DB-írás, a V2 TEST érintetlen. A bejelentkezett böngészős/iPhone UI E2E továbbra is ellenőrzendő.

---

# Club Control – LIVE ÁTTEKINTÉS KANONIKUS TABELLÁK + FORMA UI (2026-11-15)

**Legfrissebb frontend-fejlesztés:** [Áttekintés közös LIVE részleges tabellák + mintakép szerinti Manager/Player formajelzés](docs/handover/HANDOVER_20261115_LIVE_OVERVIEW_CANONICAL_FORM_UI.md). Manager PR #90 és Player PR #32 beolvasztva; Manager Pages deploy zöld, Player főági Pages ellenőrzés a hivatkozott handoverben. A meccskártyán helyezés + nyíl + név egy sorban, legfeljebb öt eredménypont a második sorban. Mindkét alkalmazás a meglévő canonical feedet olvassa, nem a régi 2026-10-14-i tabellafotót. A helyezések továbbra is csillagozottak/nem hivatalosak; bejelentkezett iPhone/browser E2E hátravan. LIVE adatbázis-írás és V2 TEST változtatás nem történt.

---

# Club Control – AKTUÁLIS LIVE FORMA/TREND HANDOVER (2026-11-15)

**Legfrissebb LIVE kártya/formamodul állapot – lezárva 2026-11-15:** [központi forma, részleges helyezés és ↑/↓/→ nyilak – teljes handover](docs/handover/HANDOVER_20261115_LIVE_FORM_TREND_MATCH_CARDS.md). A Manager és Player ugyanazon Supabase `canonicalFormCards` feedet használja; a régi Manager helyezés-fallback megszűnt. A LIVE SQL, a Manager regressziós QA és mindkét Pages deploy sikeres. A csillagos helyezés **részleges, nem hivatalos**; a valódi iPhone/böngészős E2E és a friss hivatalos tabella hiteles bekötése hátravan. V2 TEST/PR #89 változatlan.

---

# Club Control – LIVE JEGYZŐKÖNYVEK ÉS STATISZTIKÁK (2026-11-15)

**Legfrissebb LIVE adatfrissítési handover:** [15 jegyzőkönyv importja és statisztikaállapot](docs/handover/HANDOVER_20261115_LIVE_PROTOCOL_IMPORT_STATS.md). 15/15 hivatalos eredmény és kétoldali névsor a közös LIVE kanonikus mérkőzésforrásban; ebből 12 korábban hiányzó eredmény. A LIVE Player és Manager statisztikai modul meglévő kódja a közös adatokból számol, a teljes ligastatisztika még részleges. V2 TEST/PR #89 változatlan.

---

# Club Control – AKTUÁLIS FŐÁGI HANDOVER (2026-11-10)

**Elsőként olvasd:** [docs/handover/HANDOVER_20261110_CC_CURRENT.md](docs/handover/HANDOVER_20261110_CC_CURRENT.md). A V2 külön branch handovere az új dokumentumban hivatkozva. **Folytatási kulcs:** `CC-FOLYTATÁS`. Az alábbi régebbi tartalom történeti előzmény, nem írja felül a november 10-i ellenőrzött státuszt.

---

# Aktuális átadás – 2026-11-07

**Elsődleges, friss handover:** [docs/handover/HANDOVER_20261107_CC_CURRENT.md](docs/handover/HANDOVER_20261107_CC_CURRENT.md). A régebbi átadások történeti előzmények. Folytatási kulcs: `CC-FOLYTATÁS`.

---

# Kötelező munkafolyamat – handover és beszélgetéshossz (2026-11-07)

- **Minden érdemi változtatás után ugyanabban a munkakörben frissíteni kell a handovert** (kód, adatbázis, konfiguráció, teszt, PR, merge, deploy, döntés, feladatstátusz). Ha nincs tényleges változás, nem kell üres frissítést készíteni.
- A handoverben rögzítendő: mi változott; repository/ág/PR/commit; TEST vagy LIVE; ellenőrzések eredménye; adatbázis-írás vagy annak hiánya; nyitott hibák; következő konkrét lépés; rollback, ha releváns.
- A `HANDOVER_CURRENT.md` mindig mutasson a legfrissebb részletes átadásra, és a változás ne csak a beszélgetésben maradjon meg. A dokumentációfrissítés nem helyettesíti a teszteket és a deploy ellenőrzését.
- **Beszélgetéshossz figyelése:** amikor a beszélgetés kezd túl hosszúvá válni, a felhasználót időben, külön figyelmeztetni kell; ekkor friss handover és rövid, másolható `CC-FOLYTATÁS` indító összefoglaló készüljön az új beszélgetéshez.
- A dokumentációs módosítás önmagában nem engedélyez LIVE alkalmazás- vagy adatbázis-módosítást.

---

# CLUB CONTROL — AKTUÁLIS HANDOVER (2026-10-22)

**Aktuális elsődleges átadás:** [docs/handover/HANDOVER_20261022_CC_CURRENT.md](docs/handover/HANDOVER_20261022_CC_CURRENT.md). **Folytatási kulcs:** `CC-FOLYTATÁS`.

A 2026-10-21-i alábbi átadás történeti előzmény; az új elsődleges dokumentum tartalmazza a canonical meccs-/statisztika-integrációkat, a Manager belépési `forEach` hiba javítását és a következő **privát, automatikusan frissülő iOS ICS feed + push értesítés** feladatot. Az iOS naptár-előfizetés **még nincs megvalósítva**. A bejelentkezett iPhone UX verifikáció továbbra is nyitott.

---

# Club Control – HANDOVER_CURRENT

## AKTUÁLIS ÁTADÁS – 2026-10-21 (elsőként ezt olvasd)

**Folytatás: [docs/handover/HANDOVER_20261021_CC_CURRENT.md](docs/handover/HANDOVER_20261021_CC_CURRENT.md)** · jelszó: `CC-FOLYTATÁS`.

A 2026-10-20-i korábbi #71/#24 teszthiba **már nem nyitott**: **Manager PR #71 és Player PR #24 beolvasztva**; főági CI és Pages telepítési workflow zöld. Manager főág `7e6004346`, Player főág `d5c49b8e` a 2026-10-21-i ellenőrzéskor. **Viszont a két hivatalos 2026-10-19-i eredmény LIVE Supabase-forrásrekordja továbbra is `scheduled` / `fixture`, végeredmény nélkül:** BEAC–PDSE 3–0 és Panoráma SE–KRE SC-A 0–3. Eredmények SQL-frissítése és visszaolvasás **külön következő feladat**, nem történt most adatírás. A Manager #68 és Player draft #19 ötligás PR-ok továbbra is nyitottak/konfliktusosak, **nem összevonandók automatikusan**. A részletes UX-kívánságok, jogosultságok, coach RSVP, tabellasorszám, menüátnevezések, tesztállapotok és folytatási terv a fenti új handoverben.

---

## 0/L. 2026-10-20 – Player mobil tabella és Manager BEAC-meccsnévsor

- User screenshot: Player Tabella, férfi Budapest I/B, 7 csapat/2026–27: a `.standings-state` általános 180px minimum magassága miatt indokolatlan nagy üres hely volt a tabella előtt; az állás oszlopai 6–8px mérettel alig olvashatók. Az eredményadatok nem feltétlenül hibásak.
- **Player [PR #23](https://github.com/beacvolleyCC/player_application/pull/23) merged**: `main` `6e4bc12763b56c60aa008f8c2fcce15fa696f32a`, cache `20261020-compact-standings-v23d`. Kizárólag a 7 csapatos férfi A/B részleges táblához scoped CSS, 0 minimum info-magasság, balra igazított rövid szakmai megjegyzés, 9/11px stat-fejléc/adat, ~138–164px fix névrész és vízszintesen scrollozható statisztika. **Három Player CI és GitHub Pages build/deploy sikeres**. Események, eredmények, jegyzőkönyvek és DB nem módosult.
- Managerben eddig az összes szövetségi meccs a saját BEAC-meccsesemények előtt jelent meg. A névsor már létezett a saját eseményekhez, csak a megjelenés/hozzáférés nehézkes volt.
- **Manager [PR #69](https://github.com/beacvolleyCC/club-control-manager/pull/69) merged**: `main` `7a33ebd6251a5eab7d035139a9df2f7128ad0526`, app+SW `20261020-match-roster-v64`. `Versenysport → Meccsek`: saját BEAC eseménykártyák legfelül, bajnoki külső referencia alattuk. Minden saját meccskártya az eredeti `eventId` alapján ugyanazzal az on-demand `cc_manager_event_roster_v1` RPC-vel nyitja a névsort, mint az edzés. Kinyitóban `Jövök / Nem jövök / Nincs válasz` counts; név/mezszám mellett külön RSVP címkék; semmilyen találgatott kapcsolat a federációs meccsekkel. Jelenlétcsúszka működése és jogosultsága nem módosult, RSVP nem egyenlő rögzített jelenléttel.
- Manager PR #69 ág 6/6 releváns CI zöld; `main` roster, protokoll, időrend, archív és történeti QA zöld, Github Pages deploy **build és deploy job sikeres**. A bejelentkezett böngészős és iPhone PWA UI manuális ellenőrzése még hiányzik.
- Supabase adatbázist nem írtuk; `events`, `availability`, találkozó-idő/hely, jelenlét, notifications és UUID-k változatlanok. A régi nyitott **Manager #68** és **Player draft #19** teljes ötligás PR-ok fejlesztési alapja most elavult: a két fenti új főági javítás megőrzése nélkül **NEM merge-elhetők**.
- Manuális QA: Player v23d férfi A/B nyitás, nincs üres tér, számok görgethetők; Manager v64 saját BEAC meccsek előre rendezve, a meccsnévsorban valódi `going/not_going/unknown`, belépett felületen ellenőrizendő. Bejelentkezett LIVE képernyőigazolást nem állítottunk.

---

## 0/K. 2026-10-20 – Player férfi A+B adatbetöltési sürgős javítás

Felhasználói hiba: **„az A csoport továbbra se megy; `ccSupabase.rpc(...).catch is not a function`”**. Megtaláltuk, hogy `ccLoadMrszPlayerPhoto_` a `cc_player_competition_user_schedule_v1` PostgrestBuilderén közvetlen `.catch()`-et hívott, holott ez **PromiseLike**, nem natív Promise. Emiatt az A/B és összes többi ligához tartozó snapshot/forrás betöltése TypeError-ral megszakadhatott.
- **Player [PR #21](https://github.com/beacvolleyCC/player_application/pull/21)** squash-merge `762e7ec8d3015399790eb692107cfd64382f3d28`, PWA **v23b**. Javítás: `Promise.resolve(ccSupabase.rpc('cc_player_competition_user_schedule_v1')).catch(...)`. Valódi thenable-nek megfelelő mockkal sikeres, dobott és `{error}` válasz tesztelve; három fő CI és GitHub Pages workflow **zöld**. Nem volt DB-írás.
- A hibamentes betöltés **még nem volt önmagában elegendő férfi A-hoz**, mert az éles `competition_source_standings` **nem tartalmaz férfi I/A tabellát**. Ezzel szemben a `cc_competition_user_schedule_v1` **42 férfi A sorát** tartalmazza: 7 csapat, 2 tényleges eredmény, 40 további meccs, 0 halasztott, BEAC nem tagja ennek a csoportnak.
- **Player [PR #22](https://github.com/beacvolleyCC/player_application/pull/22)** squash-merge **`4552a3c1182e6ca67f129f505ffe512363882c0b`**, PWA **`20261020-men-a-import-v23c`**. A férfi A 42 külön forrásazonosítós meccsét, hét valós csapatát, két ellenőrzött eredményét külön megjeleníti a Playerben, **rangsor és bajnoki pont kitalálása nélkül**, részleges, nem hivatalos táblával. A 7-csapatos férfi B fixet változatlanul védi. A 3 célzott CI és **GitHub Pages build/deploy sikeres**. A valódi bejelentkezett Player UI/telefonos cache megjelenés **külön nincs hitelesítve**.
- **Player teljes ötligás [draft PR #19](https://github.com/beacvolleyCC/player_application/pull/19)** újra a legújabb főágra építve: `feat/20261020-all-fixtures-player-v24`, commit **`125d62ae7415012c27662d2ed6d5c0df79c20424`**, PWA v24a, megőrzi férfi A+B célzott javításokat, thenable RPC-t, és a teljes 300 soros ötligás forrást. **4/4 CI zöld**, de **draft, nem main, nem Player LIVE**. A régi Player PR #17-re továbbra is tilos automatikusan merge-elni.
- A bemutatott kódjavításokhoz **nem történt Supabase DML/DDL**, tehát `events`, `availability`, meccs-UUID, jelenlét, találkozó, teremfoglalás és értesítési státusz változatlan. A találkozó időpontja továbbra sem jelent pályafoglaltságot.

**Következő:** bejelentkezett Player v23c ellenőrzése férfi A: 7 csapat + teljes 42 meccs + két rögzített eredmény; férfi B: 7 csapat / 42 meccs / egy halasztott. Amennyiben régi `.catch` hibát jelez a böngésző, cache/service-worker refresh szükséges. A PR #19 teljes ötligás kiadása csak előzetes UI/eredmény/jegyzőkönyv QA után menjen élesbe.

---

## 0/J. 2026-10-20 – null-dátumos halasztások, Player v23a és ötligás QA

- LIVE Supabase `cc_competition_user_schedule_v1`: **300 rekord / 5 liga**, köztük **5 valóban dátum nélküli halasztott meccs** (`startsAt:null`): 1 férfi B, 4 női II/A. Dátumot kitalálni tilos. A korábbi teljes import validátor tévesen minden soron dátumot követelt, így a valós teljes adatot elutasíthatta.
- Player [PR #20](https://github.com/beacvolleyCC/player_application/pull/20) **mainbe merge-elve**: `cf1d849fe3086f3b4c10aff70eaf57b6a3f5e9b2`. PWA `20261020-men-b-seven-team-v23a`. A dátum nélküli `postponed` engedélyezett, a dátum nélküli `scheduled` továbbra is tiltott. Férfi B 42 sor/7 csapat/12 BEAC/1 eredmény/1 halasztás, ellenőrizetlen helyezés nélkül. Három GitHub CI és a főági Pages build/deploy sikeres, **bejelentkezett LIVE/iOS megjelenés még nem igazolt**.
- Player új [draft PR #19](https://github.com/beacvolleyCC/player_application/pull/19): `feat/20261020-all-fixtures-player-v24`, legfrissebb `270e50bc0ee1a835cca2d784eb7d80854702bc73`. Teljes ötligás import, megőrzött férfi B speciális fix és null-dátumos validálás. **4/4 CI zöld**, de nem main és nem LIVE; a régi PR #17 eltérő/konfliktusos, ne merge-eld.
- Manager [PR #68](https://github.com/beacvolleyCC/club-control-manager/pull/68), `feat/20261019-full202627-readonly-schedule`, `accbbaf1acbf7f9364a58edf1b190fdbc13039d1`: teljes import + dátum nélküli halasztások, két tesztkörnyezeti hiba javítva. **7/7 CI zöld**, de **nem main/LIVE**.
- **Semmilyen Supabase DML/DDL nem történt ebben a körben**; `events`, `availability`, jelenlét, UUID, találkozó, pályafoglaltság és push változatlan. A találkozó ideje **nem** befolyásolja a pályafoglaltságot.
- Következő lépés: Player v23a belépett LIVE megjelenés és cache ellenőrzése, majd a két ötligás PR közös eredmény/jegyzőkönyv/forrásazonosító + iOS/desktop regressziója; atomikus találkozó/megjegyzés mentés és értesítés csak későbbi, külön felülvizsgált release-ben. BEAC–BEAC önmérkőzés és PDSE-identitás QA nyitott.

---

## 0/I. 2026-10-20 – új chat handover / legfrissebb kezdőpont

**Új beszélgetés indító üzenete:** `CC-FOLYTATÁS`. **A teljes, naprakész, rövid, feladatra kész handover itt:** [`docs/handover/HANDOVER_20261020_PLAYER_MENB_NEXT_CHAT.md`](docs/handover/HANDOVER_20261020_PLAYER_MENB_NEXT_CHAT.md).

**Fő tény:** a férfi Player B csoport 6-csapatos régi tabella/11 BEAC-régi meccs vs **7-csapatos, 42 soros éles új import** hibáját a **Player PR #18 már javította a `main`-en**, PWA v23. Ez a **kódkiadás, nem bejelentkezett LIVE/Cloudflare/telefonos UI igazolás**. A korábbi 0/H fejezet részletes auditja igazolt. Új chatben első feladat: a Player v23 megjelenését visszaigazolni; utána a nyitott Player PR #17 és Manager PR #68 teljes ötligás menetrendfejlesztését **nem szabad automatikusan merge-elni**, mert a Player PR #17 diverged (11 ahead / 1 behind) az új #18 fix után, Manager PR #68 diverged (9 ahead / 2 behind). A megőrzendő szabályok: 300/292+8 teljes import, férfi B 42 sor / 7 csapat / 12 BEAC / 1 eredmény / 1 halasztott; jegyzőkönyv és jelenlét változatlan; a találkozó ideje nem teremfoglaltság.

**A `0/H` és `0/G` fejezetek részletesebbek és korábbi állapotokat is tartalmaznak; a jelen 0/I és az új önálló handover a folytatás kiindulópontja.**

---

## 0/H. 2026-10-20 – Player férfi B csoport azonnali javítása (PR #18)

**Hibajelzés:** „Playerben most elbaszódott a B csoport a férfiaknál”. Pontos ok, ellenőrizve az éles Supabase-ben és a Player kódban:

- A `competition_source_standings` korábbi 2026/27-es férfi B mentése **6** csapatot és **0** lejátszott meccset tartalmaz, **Mozdulj SE hiányzik**. Az új `cc_competition_user_schedule_v1` férfi B rekordjai **42** darabot alkotnak: **40 scheduled fixture, 1 postponed fixture, 1 played result**, **7** csapat, **12** BEAC-részvétel.
- A régi `competition_source_matches` csak **11** férfi BEAC-részvételű korábbi BRSZ meccset tartalmazott; a Player a két forrás helyett előbb csak két kézi dátumkorrekciót illesztett, és ha az állástábla hiányzott, egyes esetekben **a meccslistát is elrejtette**.
- **Javítva** kizárólag a Player férfi B nézetében: a `cc_player_competition_user_schedule_v1` authenticated read-only RPC 42 B-csoportos sorát használja, 42 külön `ui20261018:` forráskulccsal, 7 önálló csapattal, 12 BEAC-érintettségű meccsel, 1 jegyzett eredménnyel és 1 halasztással. Adathiba vagy csonka import esetén a korábbi nézet érintetlenül marad. A régi október 12-i BEAC–PDSE le nem játszott sor nem duplikálódik, a MRSZ hivatalos eredmény/jegyzőkönyv pontos nap+irányú egyezéssel megmarad; konfliktusnál ellenőrzendő jelölés.
- A részleges eredményadatok hét csapatsorral láthatók, de **minden hivatalosan nem ellenőrzött helyezés és bajnoki pont „–”**, nem hamis 1–7. rangsor. Halasztott meccs „Halasztva”, végeredmény-konfliktus „Ellenőrzendő”.
- **Player [PR #18](https://github.com/beacvolleyCC/player_application/pull/18) squash-merge `main`-be sikeres**, commit `66af726a3a790ee2bed9f184f2f27325aeab02e6`, PWA cache `20261020-men-b-seven-team-v23`, önálló 8 részes célzott QA + korábbi Player-protokoll és MRSZ tabella workflow **3/3 sikeres** (`19d7545c1206846363820bcb7491537fc4e54a1c` PR head). A `main` tényleges fájljai + app JS szintaxisa és a cache-azonosítók ellenőrizve.
- **Nem érintett:** Manager, női B/II és férfi A, meglévő események, edzések, `availability`, találkozók, Player jelenlétek, player push. **Supabase DML/DDL nem történt**.
- **Éles publikus URL / Cloudflare Pages deploy és valós bejelentkezett iOS megjelenés külön nincs hitelesítve**; a main merge önmagában nem jelent teljes körű éles QA-t.
- **Fontos kiadáskezelés:** a régi, nyitott Player **PR #17** (`feat/20261019-full202627-readonly-schedule`) ugyanazt a meccslista-felületet általánosan is módosítja, de `main`-ről már eltér. Nem szabad vakon merge-elni a #18 utáni állapotba; előbb a B-specifikus 7-csapatos részleges eredménytáblát és 42-meccses védelmet integrálni, majd valamennyi liga QA-ját újrafuttatni.

---


## 0/G. 2026-10-19 – teljes 2026/27-es kiírás: forráskapcsolás PR-ok QA alatt

**Kizárólag fejlesztési ágakon, még NEM a mainen, és a webes LIVE sem igazolt:**
- Player [PR #17](https://github.com/beacvolleyCC/player_application/pull/17), branch `feat/20261019-full202627-readonly-schedule`.
- Manager [PR #68](https://github.com/beacvolleyCC/club-control-manager/pull/68), branch `feat/20261019-full202627-readonly-schedule`.

Mindkettő:
1. A már éles Supabase `cc_player_competition_user_schedule_v1` / `cc_manager_competition_user_schedule_v1` RPC-jét csak **teljes és ellenőrzött** `300` soros csomagként fogadja el. A megadott 2026/27-es 5 csoport egzakt darabszáma: Férfi A 42, Férfi B 42, Női I 131, Női II/A 42, Női II/B 43; összesen 292 menetrend + 8 eredmény.
2. A forrás által adott `_ccSourceSystem='user'`, `_ccUserSupplied=true`, `_ccSourceKey`, idény, liga, dátum, `fixture`/`result` különválasztás és érvényes eredmény ellenőrzött. Hiányos/módosult csomagnál **az előző biztonságos kijelzés marad**, nincs részleges felülírás.
3. Megjelenítő meccslista és csoportkatalógus csak validált teljes forrásból táplálkozik. Régi, nem lejátszott BRSZ-kiírások nem duplikálódnak; régi eredményes MRSZ-jegyzőkönyvek és szereplési adatok külön megmaradnak. A befejezett végeredmények egymásnak ellentmondó változata **egy ellenőrzendő rekordot** eredményez, a Player statisztikájában ilyenkor nem számít.
4. A Managerben az importforrás `sourceKey` alapján feloldható a korábbi kézi override-szerkesztővel (létező `cc_manager_competition_match_override_save_v1` RPC). **Találkozóhely, találkozóidő és játékos-megjegyzés atomikus összementése még nincs összevonva**, ezt csak a külön szerkesztő/RPC QA után szabad kiadni.
5. **Nincs új Supabase DML/DDL, nincs jelenlét, events, availability, pályafoglalás vagy push értesítés megváltoztatva.**

**DB audit:** a `private.cc_competition_user_effective_rows_v1()` forrás 2026.10.19-én ténylegesen **300 sor / 300 külön kulcs / 292 fixture / 8 érvényes result / 0 hibás alaprekord**. **1 önmérkőzésgyanús BEAC–BEAC** adat megmaradt ellenőrzésre; a Player nem mutatja megerősített eseményként, a Manager review-ba kerül.

**QA:** az első fejlesztési futásban az új Manager import tesztje 6/6 sikeres, de régi CJS-tesztben szöveges idézőjelhiba volt; a Player import tesztje 4/5 sikeres, a maradék a már elfogadott október 19-i fallback időpontra várt hibásan. A teszteket kijavítottuk. A Manager korábbi jegyzőkönyv-QA fix verzióra kötött ellenőrzését is dinamikusabbra javítottuk. **Az új teljes GitHub CI-futások végleges státusza még függőben van; tilos zöldként jelenteni vagy pusztán merge-ből éles deployt állítani.** A PR-okat csak sikeres CI és source-identity QA után szabad mainbe olvasztani.

**Nyitott következő feladatok:** meccs-atomi szerkesztő/RPC, külön találkozóhely/idő és opcionális játékosmegjegyzés, játékosok számára megjelenő logisztika, határozott meccs vs edzés és teremhatás QA, tényleges Cloudflare/Pages megjelenés ellenőrzése, 2025/26 BB2/férfi teljes hivatalos forrás és történeti Elo. Pályafoglaltság **nem függ** a meeting időpontjától.

---


## 0/F. 2026-10-19 – gyors jegyzőkönyv, mai meccs és statisztikai UI-javítás

Felhasználói kérés: **mindkét app** jegyzőkönyvénél a csereikon legyen a legszélső jobb oldali jel; ettől balra kapitány, liberó; a 2026.10.19-i BEAC–PDSE a 12. helyett a listában megfelelő helyre kerüljön; a statisztikai elemek ne tűnjenek el.

**GitHub main (mindkét repo, squash merge ténylegesen megtörtént):**
- Player `beacvolleyCC/player_application` PR [#16](https://github.com/beacvolleyCC/player_application/pull/16), main commit `b7eb864997f86bc1b0bebfd66b39eb39ef09779b`. PWA token `20261019-protocol-match-v21`.
- Manager `beacvolleyCC/club-control-manager` PR [#66](https://github.com/beacvolleyCC/club-control-manager/pull/66), main commit `285786a07f7a9faab798c964e957435159f718fb` (jegyzőkönyv ikonok).
- Manager PR [#67](https://github.com/beacvolleyCC/club-control-manager/pull/67), main commit `36cdbd95e794572000d69089e1653197ff5710b9` (friss mérkőzés sorrend és dátum), PWA token `20261019-protocol-match-v62`.

**Módosítás:**
1. MRSZ-jegyzőkönyv játékosjelölések: kapitány (C), liberó (L), csere (CS, kétirányú ikon) **balról jobbra**, jelölésoszlop jobb szélén; hiányzó pályára lépési jel `–` nem azonos cserejelöléssel.
2. Mindkét bajnoki meccslista: **mai és későbbi meccsek először időrendben**, elmúltak alul fordított időrendben. Éles DB és import alapján azonosított felhasználói kulcsok:
   - Férfi I/B BEAC–PDSE `ui20261018:menB:beac:pdse:1` 2026.10.19. 19:30; a korábbi 2026.10.12. 19:30-as *le nem játszott* sor csak akkor szűrhető ki, ha a javított rekord betöltődött;
   - Női II/B BEAC II.–UTE U20 Pink `ui20261018:womenIIB:beacii:uteu20pink:1` 2026.10.20. 19:30; korábbi kiírás 2026.10.13.
   - A forráskulcson kívül ellenőrzött pontos csapatpár, liga, idény, kezdési dátum és `_ccUserSupplied` kell. **Régebbi eredményes meccs soha nem törölhető/nyomható el**. A teljes 300 soros import UI-ját ettől még NEM olvasztottuk be, kizárólag a két igazolt dátumáthelyezést.
3. Player `Statisztikák`: mind a **négy fül** mobilon is látható (Áttekintés, Csapatok, Játékosok, Összehasonlítás); még üres bajnoki forrásnál sem tűnik el a statisztika panel; mutatja a **rögzített végeredmények** és a **tényleges jegyzőkönyvek** számát. A nem ellenőrzött bajnokságszintű forma/rang `–` marad; nem generál kitalált eredményeket vagy játékos-perceket.
4. **Semelyik javítás nem módosít Supabase `events`, `availability`, meccsvégeredmény, találkozó vagy pályafoglalás adatot**, nincs automatikus értesítés.

**Ellenőrzés:** célzott JS syntax, ikon HTML sorrend, Player és Manager alapszintű dátum-/deduplikációs futtatási próba sikeres; új Node CI workflow-k és regressziós tesztek a repoágakban. A PR merge pillanatában GitHub Actions több helyen még **queued/in_progress** volt: **nem szabad zöld CI-ként bejelenteni**. Ugyanígy a GitHub main merge **nem bizonyít önmagában éles Pages/Cloudflare deployt vagy a bejelentkezett UI megjelenését**. A konkrét deployment ellenőrzés és az új CI-k végállapota nyitott.

---


## 0/E. 2026-10-19 – 2025/26 BB2 és férfi történeti, fázisonként auditált adatforrások

**GitHub Manager `main` frissítés:** [PR #65](https://github.com/beacvolleyCC/club-control-manager/pull/65) beolvasztva, commit `1eaf354e481196c42d4249eafb3ccb6cedfdf6fe`. **5/5 GitHub CI sikeres**, a korábbi történeti QA-k is. A Manager PWA JS verzió és service-worker cache `20261019-history-phases-v60`. **Cloudflare/Pages tényleges, böngészőben elérhető deploy nincs önállóan hitelesítve**.

- **MRSZ 2025/26 Női Budapest II.**: az A alapszakasz `p_verseny_al_kod=97` (egy [hivatalos 6189-es jegyzőkönyv](https://www.hunvolley.info/pr_a/010/009/p_009.asp?p_evad_kod=2025&p_merkozes_kod=6189&p_verseny_al_kod=97) megerősíti a csoportot), a felső, 1–8. rájátszás `350` ([9033-as jegyzőkönyv](https://www.hunvolley.info/pr_a/010/009/p_009.asp?p_evad_kod=2025&p_fo_cim=NoiBudapestII.osztalyRajatszas1-8.helyert&p_merkozes_kod=9033&p_verseny_al_kod=350)), az alsó, 9–16. rájátszás `351` ([8460-as jegyzőkönyv](https://www.hunvolley.info/pr_a/010/009/p_009.asp?p_evad_kod=2025&p_fo_cim=NoiBudapestII.osztalyRajatszas9-16.helyert&p_merkozes_kod=8460&p_verseny_al_kod=351)). A B alapszakasz pontos MRSZ-kódja és a **teljes hivatalos tabellák + összes eredmény** még nincsenek ellenőrizve. A BB2 felső/alsó rájátszási szereplését sem szabad ebből feltételezni.
- **Férfi I. 2025/26**: a teljes hivatalos versenyazonosító + tabella és mérkőzéslista még hiányzik. A [BRSZ PDSE 1091-es profil](https://brsz.hu/m/csapatok.php?csapat_id=1091) **férfi II. osztályt** mutat, nem tekinthető automatikusan az idei férfi I/B PDSE megfelelőjének. Az idei 1214-es, valamint az új Mozdulj SE férfi csapat továbbra is identitás-QA alatt.
- Kutatási (még **nem teljes**) MRSZ-forrásmanifeszt: `data/competition-history/2025_26_men_womenII_source_manifest.json`. Tartalma 2 verseny, 4 női II. és 1 férfi I. fázis, de **egyikhez sincs teljes visszaszámolt hivatalos tabella és eredménylista**.
- Új, írásmentes, fail-closed ellenőrző: `scripts/history/validate-official-competition.cjs`, teszt: `tests/historical-2025-phase-validation.test.cjs`. **Csak akkor fogad el** egy valódi MRSZ-archív adatcsomagot, ha a teljes fázislista, hivatalos csapatok, egyedi mérkőzéskódok és eredmények megvannak, és a W/L + szettadat a tabellával pontosan egyezik. A rájátszás **áthozott adatait jelenleg szándékosan blokkolja**, amíg dokumentáltan nincsenek külön számításként kezelve (nem dupláz).
- Manager UI: `Versenysport → Előző idény → Női BB2 / Férfi` panelen a meglévő részleges forrás státuszon túl **„Hivatalos források · 2025/26”** táblázat jelenik meg: versenyszakasz, MRSZ azonosító (ha igazolt), az adatok teljessége és a hivatalos jegyzőkönyvre mutató link. Forrásadat: `data/competition-strength/men-bb2_202627_historical_coverage.json`, új mező `officialPhaseSources`.
- **TILOS most Elo-t, bajnoki teljes mérleget, személyi/keretfolytonosságot vagy győzelmi valószínűséget képezni** a részleges férfi/BB2 forrásokból. A jelenlegi időpont- és jelenlét adatbázis **nem módosult**, push nem ment ki.
- Következő feladat: a hivatalos 2025/26-os női II. alapszakasz + rájátszás, illetve férfi I. teljes fázis-adatcsomagjának beszerzése; a rájátszásos pontáthozatal explicit szabályainak kezelése; csak teljes matematikai egyezés után történeti Elo. A korábban felhasználó által beküldött **2026/27-es teljes menetrend külön UI merge/Player megjelenítő fejlesztési ágai továbbra is nyitottak**, és fontosabbak, ha a felhasználó újra a meccsek kezelésére tér vissza.

---



## 0/D. 2026-10-19 – Férfi / BB2 történeti lefedettség a Managerben

- A következő fejlesztés sikeresen beolvadt a Manager `main` ágba: [PR #64](https://github.com/beacvolleyCC/club-control-manager/pull/64), commit `0cee77e102953a5f770aa457d7a6ffc4bd0ce6f9`. A Manager **Versenysport → Előző idény** most **Női BB1 / Női BB2 / Férfi** választót tartalmaz.
- BB1: 2025/26-os 129 hivatalos női I. eredmény és korábban validált kísérleti Elo (változatlan).
- Női BB2: a 2025/26-os **női II. A csoportban** játszott, a 2026/27-es B csoportban szerepel. A másodlagos nyilvános aggregátor 8 eredményét csak *nem teljes, szövetségileg még nem ellenőrzött mintaként* jelenítjük meg. **Nem** számít teljes tavalyi mérleg, tabella vagy Elo. Minta forrása: `https://sportsevents24.com/federation/90/volleyball-hungary-hungarian-volleyball-federation`.
- Férfi: nem sikerült a teljes 2025/26-os hitelesített eredménysort megszerezni; nem állítunk róla Elo-t, korábbi helyezést vagy győzelmi arányt.
- Jelenlegi 2026/27-es mindkét osztálycsoport 7–7 csapatát azonosítottuk. Férfi **PDSE** a régi forrásban két BRSZ-ID-val (1091 és 1214) található, automatikusan nem összevonható. Új **Mozdulj SE férfi** 2026/10/18-as javított kiírásban szerepel, de férfi ID-ja a régi 2026/10/01-es archívumból nem ismert. Női Mozdulj ID-t férfihoz csatolni TILOS.
- Research dataset: `data/competition-strength/men-bb2_202627_historical_coverage.json`; dokumentáció: `docs/statistics/MEN_BB2_HISTORICAL_COVERAGE_20261019.md`; QA: `tests/manager-men-bb2-history.test.cjs`.
- **QA 3/3 GitHub workflow zöld** a PR #64 legutolsó commitján; PWA HTML/worker cache egyaránt `20261019-history-coverage-v59`. `main` ellenőrizve. A tényleges Cloudflare/Pages/webes deployment sikerét továbbra sem tudjuk megerősíteni; a főág merge nem egyenlő automatikusan a felhasználó eszközén látható LIVE UI-val.
- **Nincs Supabase adatmutáció ebben a fejlesztésben**. Játékosok jelenléte, események, találkozó/pálya adatok, automatikus üzenetek változatlanok.
- **Következő valódi függőség:** előző idény hivatalos MRSZ/BRSZ `womenIIA` és férfi liga (pontos alcsoport és versenykód) teljes eredmény- és tabellafájlja. Egyező helyezés/mérleg/szett-szám visszaellenőrzése után készíthető a BB2 és férfi történeti Elo a női BB1 mintájára. A teljes 2026/27-es `cc_competition_user_schedule_v1` Player/Manager megjelenítő ágai ettől függetlenül továbbra is kiadásra várnak (forráskulcs/preservation QA).

---

## 0/C. 2026-10-19 – 2026/27 női I. ellenfelek történeti erősség-összekapcsolása

A `0/B` fejezetben leírt „PR #62 draft” **már nem aktuális**: PR #62 kutatási adat + keresztazonosító a `main`-ben, commit `566dd76b7cac91f6664f3dd9c83bf04ef7f54d57`. 2026/27 női I. 12 BRSZ csapat:
- **8** korábbi (2025/26) női I. csapatnévhez erős / MRSZ-meccslistában alátámasztott azonosság;
- **2** `review_alias`: **Mozdulj SE → Mozdulj**, **MTK → MTK Budapest** (az előző idény adata ismert, de a szezonközi csapatazonosság további kontrollt igényel);
- **2** `no_women_i_history`: **Óbudai Egyetem–Kandó SC**, **Semmelweis Egyetem** (másik, női II. osztályú tavalyi előzmény; az I. osztály Elo-ja **NULL**, nem becsült).
- A 2024/25 és 2025/26 MRSZ összesen **155+129=284** eredménye minden csapatnál egyezik a hivatalos tabella W/L és szettmérlegével. Minden idény Elo-ja külön 1500-ról indul, K=24, **kísérleti, nem a 2026/27-es aktuális csapaterősség, és nem meccsesély**.
- Reprodukálható állomány: `data/competition-strength/women1_2026_27_historical_lookback.json`, előállító: `scripts/history/build-women1-current-lookback.cjs`. Dokumentum: `docs/statistics/WOMEN1_202627_HISTORICAL_TEAM_CROSSWALK_20261019.md`.
- Az új **Versenysport → Előző idény** Manager nézet PR **#63** sikeresen `main`-be lett olvasztva (commit `aaa8eedc06e29b981bb8f404f64f952a59d1c713`); **mindhárom GitHub CI workflow sikeres**, beleértve a nézet specifikus QA tesztjét. Olvasható, 12 csapatos, 2025/26-os adat. 2026/27-es Elo a JSON-ban szándékosan mindenhol `null`.
- **Kiadási státusz:** `main` frissült, PWA cache `20261019-women-history-v58`, de a tényleges Pages/Cloudflare éles megjelenés továbbra sincs külön hitelesítve. Ne állítsuk, hogy a felhasználó biztosan látja. A 300-as user-fixture ágrendszer még nincs összevonva a Manager/Player megjelenítőkkel; source-key illesztés továbbra is kritikus.
- A személyes jelenlét és események **nem módosultak ebben a fejlesztési körben**, új player notification/push nincs. A teremfoglaltságot továbbra sem befolyásolhatja a találkozó időpontja.

---
## 0/B. 2026-10-19 – ténylegesen végrehajtott LIVE és Manager főág (aktuálisabb, mint a 0/A történeti állapot)

Az alábbi rész **felülírja** a korábbi, kizárólag olvasási / érintetlen jelenlétről szóló 0/A előzményt a most megjelölt eseményekre. Utolsó ellenőrzés: 2026-10-19 Budapest.

**LIVE Supabase `snqsxlyhontaepembaic`**:
- **2026-10-20 19:30**, Női BB2 **BEAC II.–UTE U20 Pink**, Player `events.id=b99c5397-8b51-40d0-a03c-e399c011bd3e`, eredeti UUID megtartva és `active`. Találkozó **18:30**, Bogdánfy csarnok, **2-es pálya**. A 20:00-s BB2 edzés `9c7b7af9-034a-4a2a-bde7-8c21a9d23cfa` `cancelled`.
- A 12 edzésre `going` játékosból **mind a 12 eleve benne volt a régi meccs 13 `going` sorában**; ezért nem készült duplikáció, `availability` nem módosult. Meccsen 13 `going`, 1 `not_going`; 1 korábbi `going` személynek a friss dátumra külön megerősítés indokolt.
- Még **16 igazolt dátumazonos, aktív csapatedzés** kapott `cancelled` státuszt a rögzített meccsek miatt (11 hazai, 5 idegenbeli); **egyiken sem volt `going` jelentkezés**. Audit: `cc_fixture_training_collision_cancel_20261019`.
- Hiányzó **Mozdulj SE** férfimeccsek létrehozva: **2026-11-18 20:00 idegenbeli** (`e4491cea-89cc-4933-9107-07271235fe0f`) és **2027-02-08 19:30 hazai** (`c7d533f3-6e85-47f0-a1f0-542ffa1302d6`). Mindkét ütköző edzés `cancelled`; az idegenbelivel ütköző edzés **1 `going` jelentkezése érintetlen**, nem minősül automatikusan meccses `going`-nak.
- Fontos felhasználói szabály: **a találkozó időpontja semmilyen módon nem szabja meg a pálya foglaltságát**. A korábban tévesen hozzáadott „előtér / 19:00 után” megjegyzés vissza lett vonva. A meccs 18:30-as találkozója 19:30-as kezdéssel marad. Csak tényleges edzés/meccs időablak + pályaszám alapján szabad teremkihasználást számítani.
- Az események száma **279**, a jelenléti bejegyzések száma **619**, importkiírás továbbra is **300** sor. Minden esemény/jelenlét-módosítást auditáltunk, az automatikus push-t letiltottuk; **nem állítható, hogy játékosértesítés ment ki**.
- Új **`cc_manager_court_impact_v1(p_from,p_to)`** read-only RPC LIVE, Manager jogosultságellenőrzéssel, authenticated EXECUTE igen, anon EXECUTE nem. Forrás: `sql/competition_weekly_court_impact_v1.sql`. A teljes idényben **34** aktuális ütköző vagy lemondott edzést azonosít (22 hazai meccs, 11 idegenbeli meccs, 1 még nem azonosított lemondás); a tömegsport-naptár 2026-10-25-ig tartalmaz rögzített eseményt, ezért az utáni szabad sávokat feltételesnek minősítjük.

**Manager főág:** A heti teremtervező UI **Versenysport → Pályák** elkészült és `main`-be squash-merge történt: PR #61, commit `f8d547543b4c9f82d3cbd9b6cd099b0b46cec131`. A kód JavasScript szintaxisa és izolált UI renderje ellenőrzött, mindkét GitHub PR CI zöld (a korábban verziószámot hardcode-oló két regressziós teszt korrigálva). **A GitHub main merge nem igazolja önmagában a publikus Pages/Cloudflare tényleges publikálását; ezt külön ellenőrizni kell.**

**Csapaterősség kutatás:** Két hivatalos női Budapest I. idény, **155+129=284 eredményes meccs**, minden csapat mérlegével és szettjeivel pontosan egyező feldolgozás. K=24, minden idény külön 1500 kezdő Elo. Kód/adat/dokumentáció **PR #62 (draft), nem LIVE**: `feat/historical-women1-team-strength-20261019`; fájl `data/competition-strength/women1_2024_2026_elo_experimental.json`. Az eredmények történeti, kísérleti modellek, nem a jelenlegi 2026/27-es csapaterősség és nem meccsesély-százalék.

**Még nyitott:** a 300 soros 2026/27 kiírás Manager/Player megjelenítő fejlesztési ágai változatlanul különállnak. Stabil forrásazonosítós párosítás, atomikus teljes mentés, ütköző forrásadatok ellenőrzése, CI és tényleges kétoldali webes közzététel szükséges az összevont kiadáshoz. BEAC–BEAC placeholder és más bizonytalan meccsek továbbra is ellenőrzendők.

---
**Állapot:** 2026-10-19 (Europe/Budapest)  
**Folytatási kulcs:** `CC-FOLYTATÁS`  
**Projekt:** BEAC Röplabda / Club Control Manager és Player  
**Aktuális munkafolyamat:** teljes 2026/27-es BRSZ meccskiírás importja, csapatesemény/logisztika, Player-megjelenítés és értesítés.

> **KRITIKUS / EZT OLVASD EL ELŐSZÖR:** A felhasználó teljes 2026/27-es kiírásából **292 menetrendi meccs és 8 végeredmény (összesen 300 sor) már az éles Supabase külön forrástáblájában van**. A **Manager és Player megjelenítő kódja viszont még csak fejlesztési ágakon található, NINCS merge-elve a LIVE alkalmazásokba**. A meglévő csapateseményeket és játékosjelenléteket NEM szabad automatikusan módosítani. A felhasználó kifejezett kérése: **„a jelenlét ne változzon; ha valami más időpontra került, szólj”**. Player-értesítés NEM ment ki.

## 0/A. 2026-10-19 – ellenőrzött BEAC meccs-áthelyezések (read-only)

Az élő Supabase régi BRSZ-menetrendjét és a 300 soros új importját 2026. október 19-én csak olvasással összevetettük. Egy bajnokságon belüli, azonos irányú hazai–vendég párok egy-egy egyedi, biztos eltéréséből **kettő** van:

- **Férfi I/B BEAC–PDSE:** 2026.10.12. 19:30 → **2026.10.19. 19:30**. Régi Player-esemény: `c7d5c6f3-7f05-41ce-9a03-c8a429002ccb`, **cancelled**, 9 jelenléti sor.
- **Női II/B BEAC II.–UTE U-20 Pink:** 2026.10.13. 19:30 → **2026.10.20. 19:30**. Régi Player-esemény: `b99c5397-8b51-40d0-a03c-e399c011bd3e`, **cancelled**, 14 jelenléti sor.

**A 23 jelenléti rekord változatlan**, és a két lemondott eseményt nem reaktiváltuk. A menetrend továbbra is külön importforrás; Player-re még nem szinkronizáltuk és játékosértesítés nem ment ki. A régi/új forrásokban továbbra is vannak anomáliák (BEAC–BEAC stb.), tehát a két eltérés nem tekinthető teljes rendszerbeli source-ID egyeztetésnek.

Új dokumentáció a **Manager fejlesztési ágán**, a `main` kódjának megváltoztatása nélkül:
- `docs/competition/VERIFIED_FIXTURE_CHANGES_20261019.md`
- `sql/competition_user_schedule_diff_readonly_20261019.sql`

A teljes meccsmentő RPC még nincs élesítve, és a Manager/Player fejlesztési ágakon a régi kézi javítások közelítő párosítása kiadási blokk. Ezt javítsd a release előtt, ne merge-eld vakon a két ágat.

## 1. Azonnali állapot – valóban LIVE vs. branch

| Terület | Igazolt állapot |
|---|---|
| Manager főág | `beacvolleyCC/club-control-manager` `main`, utolsó alkalmazás-commit `770b846a` (PR #59: magyar dátum és tekerhető, 24 órás időválasztó), PWA cache `20261018-hu-match-time-v55` |
| Player főág | `beacvolleyCC/player_application` `main`, utolsó alkalmazás-commit `4bb9ec3e` (PR #14: korábbi kézi javítások), PWA cache `20261018-match-overrides-v20` |
| Aktuális Manager fejlesztés | `feat/fixture-meeting-notes-20261018` – nem merge-elt fejlesztési ág (a főágon külön dokumentációs commitok is vannak) |
| Aktuális Player fejlesztés | `feat/player-imported-202627-fixtures-20261018` – nem merge-elt fejlesztési ág, a korábbi főágon 6 saját commitból áll |
| Supabase projekt | `snqsxlyhontaepembaic` |
| Importtábla | `public.cc_competition_user_schedule_v1` – **300 rekord**, már telepítve |
| Importált tartalom | **292** `fixture`, **8** `result`, **5** `postponed` |
| Logisztikai tábla | `public.cc_competition_match_arrangements_v1` – éles DB-ben létezik, **0 sor** |
| Olvasó RPC-k | `cc_manager_competition_user_schedule_v1()`, `cc_player_competition_user_schedule_v1()` – éles DB-ben léteznek, authenticated: igen, anon: nem |
| Külön logisztikai mentés | `cc_manager_competition_match_arrangement_save_v1` – éles DB-ben létezik |
| Atomikus teljes mentés | `cc_manager_competition_match_full_save_v1` – **csak SQL fájl a fejlesztési ágon**, a DB-ben MÉG NEM létezik |
| Meglévő kézi javítás | `cc_competition_match_overrides_v1`: **1 sor**, érintetlen |
| Jelenlegi esemény / jelenlét | `public.events`: **277**, `public.availability`: **619**, az import során nem módosultak |

**Fontos:** GitHub `main` és az éles GitHub Pages tényleges terjesztése nem ugyanaz; a Pages publikálás sikerét külön kell igazolni, mielőtt bármit a felhasználó felé „látható LIVE”-ként jelölnénk.

## 2. Kiírás – összesen 5 csoport (2026/27)

| Forráscsoport | Menetrendi meccs | Eredmény |
|---|---:|---:|
| `menA`: Férfi Budapest I/A | 40 | 2 |
| `menB`: Férfi Budapest I/B | 41 | 1 |
| `womenI`: Női Budapest I. | 126 | 5 |
| `womenIIA`: Női Budapest II/A | 42 | 0 |
| `womenIIB`: Női Budapest II/B | 43 | 0 |
| **Összesen** | **292** | **8** |

Öt halasztás dátum nélkül; ne kapjanak kitalált kezdési időpontot. A **férfi B csoportba újonnan bekerült a Mozdulj SE**. Dátumértelmezés: 2026. október–december, 2027. január–május; Budapest 24 órás időzóna. A kiírást a felhasználó adta meg a beszélgetésben; újraszinkron előtt a BRSZ legfrissebb forrásával is egyeztetni kell.

**Fájlok a Manager fejlesztési ágán:**
- `data/competition/2026-27/men-a-fixtures.psv`
- `data/competition/2026-27/men-b-fixtures.psv`
- `data/competition/2026-27/women-i-fixtures.psv`
- `data/competition/2026-27/women-ii-a-fixtures.psv`
- `data/competition/2026-27/women-ii-b-fixtures.psv`
- `data/competition/2026-27/verified-results.psv`
- `sql/competition_user_schedule_import_20261018.sql` (éles DB-ben **alkalmazva**)
- `sql/competition_user_schedule_read_v1.sql` (érintett DB-funkciók már léteznek)
- `sql/competition_match_arrangements_v1.sql` (érintett tábla / mentő függvény már létezik)
- `sql/competition_match_full_save_v1.sql` (**még nem alkalmazott** SQL)
- `docs/competition/FIXTURE_IMPORT_HANDOFF_20261018.md`

A hivatalos eredeti táblákat (`competition_source_matches`, `cc_competition_mrsz_screenshot_v1`) és a korábbi módosításokat nem töröltük / nem írtuk felül. A teljes import jelenleg **forrásadat**, nem kész, minden felületen szinkronizált csapatesemény.

## 3. Kiemelt konfliktus – BEAC II. – UTE U-20 Pink

- A korábbi pillanatkép eredetileg **2026. 10. 13. 19:30** (Budapest).
- Egy korábbi felhasználói kézi javítás a `cc_competition_match_overrides_v1` táblában `source_system='snapshot'`, `source_key='20261001:fixture:1'` alatt: **2026. 10. 20. 19:30** (UTC-ben `2026-10-20T17:30:00.000Z`).
- A felhasználótól kapott új női II/B kiírás is **2026. 10. 20. 19:30**-at tartalmaz.
- A hozzá tartozó **Player csapatesemény még régi és lemondott**: `events.id='b99c5397-8b51-40d0-a03c-e399c011bd3e'`, `team_id='10000000-0000-4000-8000-000000000002'`, `status='cancelled'`, kezdés **2026. 10. 13. 19:30**, találkozási mezők nullák.
- **TILOS** automatikusan reaktiválni a lemondott eseményt, átírni a jelenléti rekordokat vagy úgy tenni, mintha a Player már értesítést kapott volna. Előbb kifejezett egyeztetés / biztonságos eseménykapcsolás kell.

### Más lehetséges időpontütközések

Egy **egyszerű név+párosítás alapú** összevetés kilenc eltérést is mutatott (például férfi B: BEAC–PDSE október 12. → 19.; Semmelweis–BEAC november 24. vs. október 27.; női I: Semmelweis–BEAC október 27. vs. november 24.; női II/B: BEAC II–UTE október 13. → 20.). **A puszta névpár nem elegendő azonosítónak:** a visszavágók és korábbi importváltozatok hamis áthelyezéseket eredményezhetnek. Kötelező új összehasonlítás stabil forrásazonosító, idény/csoport, hazai/vendég páros és mérkőzésforduló alapján; a valóban áthelyezett BEAC-meccseket jelenteni kell a felhasználónak. A jelenlétet közben változatlanul kell hagyni.

## 4. Logisztikai / Player megjelenítési követelmények

A bajnoki mérkőzés szerkesztőjében lehessen:
- kezdést, pályát/helyszínt és eredményt módosítani;
- külön **találkozási időt** és **találkozási helyet** megadni;
- **opcionális Player-megjegyzést** felvenni, amely csak akkor látszik a Playerben, ha ténylegesen nem üres;
- egy majdani **explicit, jogosultságkezelt értesítésküldést** indítani még le nem játszott és módosított BEAC-meccs esetén.

**Alapértékek:**
- BEAC **hazai** találkozó: **18:30** (ha a meccskezdés ezt megelőzi, kérjen külön ellenőrzést).
- BEAC **idegenbeli** találkozó: **60 perccel a meccskezdés előtt**.
- Női BB2 hazai: **2-es pálya**; Női BB1 és férfiak hazai: **3-as pálya**.
- A BRSZ által közölt helyszín (pl. `Bogdánfy u.10/B.` vagy `Bogdánfy u.12.`) maradjon külön a BEAC-csapat találkozási helyétől; ne írjuk felül automatikusan az eltérő utcacímet.
- Minden találkozási mező manuálisan felülírható.
- Dátum **magyar**, idő **24 órás, tekerhető óra+perc** (a Manager főágban PR #59 / v55 már javította a liga meccsszerkesztőjének óraválasztóját).

**Állapot a fejlesztési ágakon:** a Manager belső csapatesemény-űrlapján néhány alapérték és a liga-összeolvasó megvan; az új `arrangements` tábla és az alapértékek olvasása backend oldalon elkészült. A **liga meccsszerkesztője még nem lett teljesen rákapcsolva** a logisztikai mezők atomikus mentésére. A Player új meccskártyáiban már van találkozó-/megjegyzés megjelenítő kód a Player fejlesztési ágán, **de nincs még élesítve**. Player-értesítés nincs implementálva ebben a körben.

## 5. Azonosítás és csapatnevek

- Taksony / BTDSE / BDTSE / Bóczik–Brózik Tibor-féle elnevezés: **egy csapat egy adott bajnokságon belül**, de eltérő női/férfi BRSZ csapatazonosítókat **ne olvasszunk össze** (férfi A: `831`, női II/A: `899`).
- Kandó / Óbudai Egyetem-Kandó SC: azonos klubnév-változat megfelelő csoportban; férfi A BRSZ ID `44`, női I ID `1159`.
- PDSE a férfi B-ben BRSZ ID-k `1214` és `1091` alatt is előfordul – forrásazonosságot ellenőrizni kell.
- **MAFC-Schönherz != MAFC-Vásárhelyi != MAFC-Kármán != MAFC-BME != MAFC-ÉPK**; ezeket TILOS névhasonlósággal összevonni.
- Hosszú nevek Player-megjelenítésben rövidíthetők (pl. Semmelweis, Dág, BTDSE), de az eredeti forrásnév és azonosító maradjon érintetlen.
- Női I forráslistában szerepel **2026. 11. 10., BEAC–BEAC**. Ezt hibagyanús sorral / manuális ellenőrzéssel kell kezelni, nem automatikusan létrehozni egy valódi BEAC–BEAC meccset.

## 6. Jelenlegi technikai kockázatok / QA-gátak

1. A két fejlesztési ág **nem merge-elhető vakon**. A Manager `ccMrszMergedLeagueMatches_` és a Player `ccMrszPlayerAllLeagueMatches_` egyesítője a korábbi kézi snapshot-javításokat **közelítő (csapatnév + időablak)** illesztéssel keresi. Ez félrepárosíthat visszavágókat; stabil azonosítós egyeztetést kell készíteni.
2. A teljes kiírást **ne alakítsuk át automatikusan meglévő `events` rekordokká**; az RSVP/jelenléti adatokat, várólistát, lemondásokat, lejátszott meccseket meg kell őrizni. Egyes BEAC-rekordokhoz már van csapatesemény.
3. Az `cc_manager_competition_match_full_save_v1` SQL **még nem telepített**; előbb jogosultságok, atomikus mentés, validáció, rollback, mentés–visszaolvasás–visszaállítás teszt.
4. A megjelenítőket, statisztikákat és a tabellákat egységes **effective match** adatokkal kell hajtani, és ki kell szűrni az ismétlődő menetrendi / eredmény rekordokat; a hiányzó hiteles tabella helyezése nem pótolható kitalált adatokkal.
5. A Player fejlesztési ágán a PWA cache verziót és regressziós teszteket újra kell igazítani a merge előtt. Mobil QA: PWA cache, 24h, iOS, menetrend, csak nem üres megjegyzés, találkozási idő/HU, eseményből deep link.
6. Felhasználói változásértesítés: **külön engedélyezett/szándékos** művelet, csak még le nem játszott meccsnél; címzett az érintett csapat játékosai. Ugyanazon változást ne küldje ki többször; ne állítsa, hogy elküldte, amíg tényleges kimenet nincs.
7. Még nem készült kész, kivétel nélkül ellenőrzött **előző vs. új kiírás változáslista**, ezt a felhasználó külön kérte.
8. Felület és adatbázis jogok: globális `competition.matches` edit kell a bajnoki kézi szerkesztéshez; Player csak olvashatja az érintett csapatlogisztikát. A BRSZ eredeti import/snapshot/audit közvetlen módosítását ne engedjük.
9. A fejlesztési ágak és `main` csak akkor mozgathatók együtt, ha minden CI, DB-adatvédelem és Player/Manager integráció ellenőrzött.

## 7. Folytatás ajánlott sorrendben

1. Vizsgálni a még hibás vagy összevonandó meccsazonosítókat: **PDSE két BRSZ ID**, Taksony aliasok, visszavágók, `BEAC–BEAC`, új `Mozdulj SE`, lemondott BEAC II–UTE, és a 8 eredmény egyeztetése.
2. Készíteni **biztos időpontváltozás-jelentést** a régi és az új, egyértelműen egyeztetett BEAC-meccsekre; **jelenteni a felhasználónak**, jelenlétet nem írni át.
3. Befejezni a Manager `ccOpenSourceMatchEditor_` találkozó és megjegyzés mezőit; atomikus RPC telepítése és tesztje.
4. Egyeztetni a bajnoki fixture ↔ belső `events` kapcsolatot; lemondott eseményt csak külön, tudatos adminművelettel aktiválni; jelenlét változatlan.
5. Player és Manager listák adatainak, rövid neveknek, ütközéseknek, talalkozónak, üres/nem üres megjegyzésnek és statisztikáknak részletes QA-ja.
6. Értesítési lehetőség kialakítása, explicit admin-küldés és állapotkövetés.
7. PWA cache-bump, rollback ágak, CI, közös Player + Manager release; valódi Pages megjelenítés visszaigazolása.

## 8. Előzmények és további fejlesztések

A korábbi részletes handover (régi, jobbnak tartott Tömegsport edzéskiíró UX visszahozása; minden bajnoki meccs kézi szerkesztése, régebbi UI/működés) itt archiválva:  
`docs/handovers/HANDOVER_PREVIOUS_2026-10-18.md`.

Ne veszítsük el a régi felületre vonatkozó igényt. Fontos korábbi PR-ek:
- Manager PR #56: bajnoki forráskorrekció, jogosultság, audit
- Manager PR #57: meccsmódosítási előzmények
- Manager PR #58: szerkesztőgombok, Áttekintés csapatok, Díjak/Bérletek kereső, desktop szűrők
- Manager PR #59: HU dátum és tekerhető 24 órás időválasztó
- Player PR #14: forráskorrekciók Player-oldali olvasása

**Folytatás indítása:** `CC-FOLYTATÁS` – nyisd meg a Manager `HANDOVER_CURRENT.md` fájlt, a két fenti fejlesztési ágat és az éles Supabase projektet. **Ne kérd újra az egész meccskiírást**: mind az öt TSV/PSV forrásfájl és a nyolc eredmény ott van a Manager fejlesztési ágán.
