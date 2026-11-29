# Club Control — Player pénzügyi szerkesztő, 2026-11-29

## Cél
A meglévő Player alkalmazás Profil → Díjak és fizetések részében csak engedélyezett fióknál látható lenyitható „Pénzügyi táblázat szerkesztése” funkció, külön ablakban. Ugyanazokat a `cc_player_fee_meta_v2382` rekordokat használja mint a Manager Versenysport → Pénzügyek díjtáblázata: Engedély / hónaponként Bérlet (B) és Edzői díj (E). Szerkeszthető státusz, fizetés módja/ideje, összeg, címzett, megjegyzés, kézi zárolás. Naplózás a már létező `cc_player_fee_audit_v2382` táblába, amit a Manager pénzügyi audit olvas.

## Környezet és verzió
- Manager repo `beacvolleyCC/club-control-manager` branch `feature/player-finance-editor-20261129` draft PR #107.
- Player repo `beacvolleyCC/player_application` branch `feature/player-finance-editor-20261129` draft PR #39.
- LIVE Supabase: `snqsxlyhontaepembaic`, TEST: `szzoubvhlwnojtzqjebc`.
- LIVE migráció is sikeresen alkalmazva: `cc_player_finance_editor_scoped_v1_20261129`; az egyetlen jogosult LIVE fiók a BEAC Férfi Teszt játékos, 3/3 aktív csapat. Az engedélyezett Auth UID-vel mindhárom csapat elérhető, másik fiók hozzáférése üres és 42501 hibát kap a mátrixra. Egyetlen LIVE befizetési rekord sem változott az inicializáláskor.
- TEST migráció sikeresen alkalmazva: `cc_player_finance_editor_scoped_v1_20261129` és az idempotens biztonsági szigorítás `cc_player_finance_editor_hardening_20261129`. LIVE módosítást külön ellenőrizni.
- Migráció forrása `sql/20261129_player_finance_editor_scoped_v1.sql`; rollback `sql/rollback_player_finance_editor_v1.sql`.

## Jogosultság
- A `private.cc_player_finance_editor_grants_v1` tábla explicit Supabase Auth UUID + aktív csapat UUID párt tárol. A tábla privát, nincs kliensgrant, RLS engedélyezett. Nincs böngészőoldali e-mail alapú jogosultság.
- Az `access_v1` csak saját engedélyezett csapatokat adja vissza; a `matrix_v1` csak egy explicit csapat adatait adja, `null` nem jelent összeset. Az összes csapat nézet kliensoldalon több, külön engedélyezett csapat lekéréséből áll. A `save_v1` ellenőrzi a hívó UUID-jét, a csapatscope-ot és a játékos aktív csapattagságát.
- A Manager Beállítások → Player pénzügyi rögzítési jogosultság mezője kizárólag globális `settings.edit` adminjoggal használható. E-mailes fiókkeresés, több csapat kiválasztása, mentés/visszavonás, szerveroldali fiókellenőrzés és audit.
- A fő tesztfiók a LIVE `BEAC Férfi` csapathoz tartozó „Teszt játékos”; számára kezdetben az összes aktív csapat szerkesztése az elvárt grant. Másoknak csak explicit kiválasztott csapat, például Női I (BB1).

## TEST validáció
A Supabase TEST-ben 2026-11-29: ideiglenes Woman II granttel tényleges Auth-JWT szerepkör szimuláció, `access_v1` és `matrix_v1` jogosult lekérés sikeres; másik csapat `matrix_v1` lekérése és `save_v1` írása 42501 hibával elutasítva; saját csapat mentése sikeres és auditrekord keletkezett. A teljes teszttranzakció ROLLBACK, utána 0 grant maradt; a teszt nem változtatott maradandó befizetést. Kódszintű Github CI a PR-okon fut.

## Kiadási kapuk
1. Manager és Player összes releváns CI zöld, különösen LIVE debug gate és Player verzióegyeztetési, PWA regresszió.
2. Migráció LIVE-ra, **mielőtt** a Player gomb kikerül.
3. Csak az egyértelműen azonosított férfi Teszt játékoshoz kezdetben minden aktív csapat grant, másnak nem.
4. Manager és Player kiadás, nyilvános deploy URL ellenőrzése, bejelentkezett E2E, másik fiókhoz gomb és RPC tiltás.
5. Rollback: először célzott jogosultság visszavonása, szükség esetén új RPC-k EXECUTE revokálása. Meglévő pénzügyi adat / audit soha nem törlődik.

## Megjegyzés
A popupban nincs teljes pénzügyi adminisztráció, általános bérletimport/analytics, díjszabás-módosítás vagy felhasználókezelés; csak a Manager díjmátrix celláinak közös adatai. LIVE állapotot tényleges migráció/merge/deploy nélkül késznek nevezni tilos.
