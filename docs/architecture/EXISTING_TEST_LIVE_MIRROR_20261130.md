# Club Control — meglévő TEST környezet LIVE-tükör terve

**Dátum:** 2026-11-30
**Státusz:** tervezés + read-only felmérés; **NINCS telepített szinkron, access-gate vagy adatmozgatás**.
**Cél:** a meglévő TEST Supabase projekt átalakítása; nincs harmadik Supabase-projekt.
**LIVE:** `snqsxlyhontaepembaic` (forrás), **TEST:** `szzoubvhlwnojtzqjebc` (cél).

## Jóváhagyott termék-követelmények
- Egyetlen emberi TEST-admin: a tulajdonos által kiválasztott, mindkét Supabase Auth projektben már meglévő fiók. A konkrét e-mailt és hitelesítő adatokat **ne** másoljuk nyilvános repositoryba, buildbe vagy logba; az azonosítást szerveroldali Auth UID-hoz kössük.
- A jelenlegi TEST Worker/Manager és a meglévő TEST adatbázis újrahasználása. A meglévő V2-i18n, adatbázisböngésző, pénzügyi és vendégfejlesztési táblák/PR-ok megőrzése.
- A LIVE releváns üzleti adatai (nevek, e-mail-címek, foglalások, csapatok, meccsek, pénzügyek stb.) a TEST-be egyirányban érkeznek; több egyidejű módosítás esetén is következetes állapot szükséges.
- TEST-ből sem közvetlen, sem közvetett LIVE-írás nem lehet.
- A TEST Manager/Player ugyanazon központi üzleti adatmodellt és API-contractokat használja; nem hozunk létre párhuzamos üzleti igazságforrást.
- Az AI tesztek a TEST-ben szabadon végezhetnek módosítást és visszaállítást anélkül, hogy az automatikus tükörfelülírás tönkretenné az aktuális tesztesetet.

## Read-only felmérés (2026-11-30)
- LIVE és TEST projekt egyaránt `ACTIVE_HEALTHY`.
- A kijelölt admin e-mailhez mindkét környezetben pontosan 1-1 `auth.users` és `public.manager_accounts` sor tartozik.
- A Supabase `list_tables` szerinti becsült számok: LIVE `public.mass_athletes` ~292 / `mass_bookings` ~1408 / `mass_events` ~97; TEST ugyanezek ~3 / ~1 / ~7.
- LIVE public táblák száma 54, TEST public táblák száma 82. TEST-ben V2/i18n/finance fejlesztési sémák vannak, amelyek LIVE-ban még nem.
- A TEST-only hatjegyű PIN és Manager adatbázisböngésző: Manager draft PR #106, a külön Cloudflare Worker telepítés az utolsó dokumentált állapot szerint hiányzó `manager-test` environment titkok miatt blokkolt.
- A meglévő TEST Auth fiók használható kiindulásként; nem indokolt új Auth megoldás. A hatjegyű PIN önmagában nem elegendő erős védelemnek az éles személyes adatok másolatához.

## Technikai terv: egy TEST projekt, elkülönített adattér
1. A TEST projektben a LIVE üzleti adatainak külön, **nem publikus** `live_mirror` sémáját alakítjuk ki, amelyet kizárólag háttérszinkron írhat. A hozzáféréseket privát szerveroldali RPC vagy backend réteg közvetíti.
2. A meglévő TEST `public` üzleti táblák a visszaállítható teszt-munkaterület szerepét töltik be (a V2 fejlesztési táblák megőrzésével). A munkaterület feltöltése/célzott resetje ellenőrzött LIVE mirror snapshotból történik, kapcsolati sorrenddel és FK-felülvizsgálattal.
3. Első adatfeltöltés: konzisztens, teljes üzletiadat-pillanatkép `LIVE → live_mirror`. A `auth.users`, jelszóhash-ek, aktív sessionök, refresh tokenek, OTP-k, vendég PIN-hashek, külső API titkok és automatikus küldési tokenek **nem** kerülhetnek át. Stabil üzleti azonosítókat/kapcsolatokat meg kell őrizni; az Auth UID kapcsolatokhoz explicit TEST mapping szükséges.
4. Delta szinkron: PostgreSQL WAL/logical replication vagy más CDC worker **csak** LIVE → TEST irányban. Előbb feasibility + publication/slot/jogosultság/DDL/lag/cost ellenőrzés; nem alapozunk megalapozatlan 'real-time' garanciára. Az INSERT/UPDATE/DELETE műveletek idempotens, sorrendtartó alkalmazása, checkpoint/LSN és újraindítási mechanizmus kell.
5. Drift: a forrás séma/migráció verzióját és a másolható üzleti táblák explicit allowlistjét összevetjük. Új tábla/oszlop vagy eltérő kontraktus esetén a szinkron biztonságosan megáll, nem ír hibás adatot.
6. TEST-only admin: existing Supabase Auth + szerveroldali, ellenőrzött UID allowlist az összes API/RPC/oldal és háttérfolyamat esetére; `anon`, jogosulatlan `authenticated` és másik e-mail negatív teszt. Nem elég a UI-ban elrejteni a menüt.
7. TEST outbound-safety: SMS/e-mail/push/külső webhook/versenyoldali vagy pénzügyi írás tiltott. A tesztalkalmazás csak TEST endpointot hívhat, és semmilyen LIVE service role titkot nem kaphat.
8. A szinkron állapotát és utolsó jó checkpointját admin státuszpanelen jelezzük. Teszt közben workspace snapshotot rögzítünk; reset explicit vagy kontrollált automatizmus, ne törölje a folyamatban lévő QA-t.
9. A Cloudflare Worker TEST deploy meglévő pipeline-ját használjuk, miután a hiányzó environment titkok biztonságosan konfigurálva lettek. Ez nem LIVE deploy.

## Bevezetési sorrend / állapotkapuk

### G0 — biztonsági előfeltételek (kötelező az első valós adatmásolás ELŐTT)
- A TEST weboldal, API, közvetlen Data API és privát üzletiadat-RPC-k teljes felületén szerveroldali single-admin deny-by-default.
- Nincs publikus adatlekérés anon kulccsal és nincs hozzáférés másik `authenticated` fiókkal.
- Auth fiók erős hitelesítése; opcionális második PIN/step-up. Bejelentkezési kísérletlimit és audit.
- TEST e-mail/push/webhook felületek teljes blokkolása, CI-s automatikus ellenőrzéssel.
- Data retention és GDPR-cél, naplózás, felelős, hozzáférés/felmérés, helyreállítási terv rögzítve.

### G1 — séma és konzisztencia
- 54 LIVE public tábla / 82 TEST public tábla osztályozása: business source, derived, technical, secrets, TEST-only.
- Teljes PK/FK és RPC/trigger/cron függőségi leltár; schema drift jelentés.
- Snapshot export/import és kulcs-/row count-/FK-integritás ellenőrzés szintetikus vagy anonimizált mintán.

### G2 — LIVE mirror adatok
- `live_mirror` külön privát séma elkészült azonos TEST projekten.
- Konzisztens inicializálás minden jóváhagyott üzleti táblára; ellenőrzött törlések és change ordering; félresikerült sync után újraindíthatóság.
- Az adatokat csak G0 után másoljuk át, nem a publikus frontendbe és nem a nyilvános GitHub-repóba.

### G3 — sandbox / alkalmazások
- TEST workspace visszaállítható a mirrorból, a V2 táblák sértetlenek.
- Manager + Player integráció, célzott E2E valós adatokkal, de külső értesítések nélkül.
- Admin belépési, jogosultsági, foglalási, vendég és pénzügyi negatív tesztek, admin-only audit.

### G4 — üzemeltetés
- Automatikus szinkron működése és késésének mérése, napi egyezőségjelentés.
- Szakadáskor riasztás + kontrollált újrafelvétel, explicit baseline reset és teszt-környezeti rollback.
- Handover minden fejlesztési ciklus végén.

## Biztonsági tiltások
- TILOS a LIVE `auth.users`-t tömegesen TEST Auth-ba másolni; legfeljebb az egyetlen jogosult TEST admin marad.
- TILOS közvetlen adatbázis-csatlakozási titkot, e-mailtömeget vagy személyes rekordot GitHub Actions logban megjeleníteni.
- TILOS a meglévő TEST public sémát vagy V2 táblákat `DROP/TRUNCATE`-tel felülírni.
- TILOS éles adatot másolni, amíg a G0 single-admin és outbound tiltás nem igazolt.
- TILOS `main` merge, LIVE DB write vagy LIVE frontend deploy automatikusan ebből a tervből.

## Aktuális beavatkozás és nyitott kérdések
- Ez a fejlesztési kör **csak GitHub feature-branch + tervezési dokumentáció + read-only leltár**; nincs SQL/DDL/CDC/secret/PIN/deploy.
- Nyitott: admin Auth UID és Manager account kapcsolati jogosultság szerveroldali felülvizsgálata, továbbá az összes elérhető anon/auth RPC policy audit.
- Nyitott: teljes táblajegyzék és bizalmas mezők osztályozása; LIVE adatminimalizálás és tárolási idő rögzítése.
- Nyitott: CDC megvalósíthatóság, jogosultságok és erőforrásköltség; Worker TEST deploy környezetének rendbetétele.
- Rollback ebben a körben: csak a feature branch eldobása; a működő TEST/LIVE nem változott.
