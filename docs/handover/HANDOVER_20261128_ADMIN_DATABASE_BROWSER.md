# Club Control — Manager Admin Adatbázis böngésző (2026-11-28)

## Igény és cél
A Manager Beállítások → **Adatbázis** fülében a globális admin Excel-szerű táblanézetben böngészhesse a klubadatokat. A cél a biztonságos ellenőrzés és kimutatás, nem adatbázis-adminisztráció vagy közvetlen SQL futtatása.

## Megvalósított kód a feature ágon
- `admin-database-explorer.js`: választható adatbázistáblák, engedélyezett oszlopok megjelenítése/elrejtése, oszlopfejléc szerinti növekvő/csökkenő rendezés, gyors oszlopkeresés, legfeljebb 4 összevonható szűrőfeltétel (plusz 1 gyors keresés), 25/50/100 soros lapozás, aktuális oldal pontos CSV exportja (Excel-ben jól nyitható pontosvesszős UTF-8 BOM), CSV-képletfertőzés elleni prefix, reszponzív HTML-tábla.
- `app.js`: az eddigi Beállítások mellett új Admin Adatbázis alfül; csak `settings.edit` jogosultság esetén jelenik meg. A modul a Manager meglévő Supabase Auth bejelentkezését és RPC wrapperét használja.
- `index.html`: külön `admin-database-explorer.js` betöltése; `styles.css`: saját oszlopfej, szűrők, mobil-vízszintes scroll, sötét téma.
- `sql/cc_admin_database_explorer_v1_20261128.sql`: statikus, engedélyezett tábla/oszlop-katalógus és két csak olvasó `SECURITY DEFINER` RPC. Az `auth.uid()`-hoz kötött meglévő `private.cc_manager_can_v1('settings','edit',null)` végzi a szerveroldali jogosultságvizsgálatot. `anon` és `PUBLIC` végrehajtási jogosultsága megvonva, `authenticated` meghívhatja a belső jogosultsági kapun keresztül. Korlát: max. 5 szűrő, max. 100 sor/lekérdezés, 100000 offset; table/column/order nem használhat kliens által megadott nem engedélyezett azonosítókat.
- Első katalógus: `players`, `teams`, `events`, `availability`, `team_memberships`, `mass_events`, `mass_bookings`, `mass_waitlist`, `cc_guest_profiles_v1`, `cc_guest_team_access_v1`. Érzékeny belső mezők (PIN hash, belépési/token mezők, technikai legacy JSON) nincsenek kitéve.

## Környezet és ellenőrzés
- **TEST** Supabase: `szzoubvhlwnojtzqjebc`. Migráció: `cc_admin_database_explorer_test_20261128` sikeres.
- A két új RPC `anon EXECUTE=false`, `authenticated EXECUTE=true`. SQL konzolból auth nélkül a katalógushívás `MANAGER_AUTH_REQUIRED` hibával elutasított (várt negatív teszt).
- Szintaktikai, jogosultsági és mock-adatokkal futó megjelenítési regresszió: `tests/admin-database-explorer.test.cjs`, workflow: `.github/workflows/cc-admin-database-explorer-qa.yml`. GitHub PR #106, head `efb8a9bd08ee987f674d2a79f013497f1c4892b0`: 10/10 workflow PASS, köztük `Admin database explorer TEST QA` (Node szintaxis, SQL-jogosultság-, biztonsági szerződés és mockolt RPC HTML megjelenítés). Valódi, bejelentkezett TEST UI E2E továbbra is hiányzik.
- **LIVE DB és LIVE Manager nem módosult.** A main automatikusan éles lehet, ezért kizárólag TEST-siker, admin és nem admin session, 403/200, szűrő/CSV/mobil E2E után jöhet külön release-engedéllyel merge, amely előtt LIVE DB migráció készítendő.
- Rollback: csak TEST-en a `DROP FUNCTION IF EXISTS public.cc_admin_db_rows_v1(text,text,boolean,jsonb,integer,integer); DROP FUNCTION IF EXISTS public.cc_admin_db_catalog_v1();` (felületi appkód külön git revert). Nem érint meglévő adatokat, sem új táblát vagy RLS szabályt.

## További tervek
Mentett táblanézetek, többtábla-összekapcsolások és admin által indítható, auditált, célzott szerkesztési műveletek később külön jogosultság és tranzakciós terv szerint. Az első változat tudatosan kizárólag olvasásra alkalmas.
