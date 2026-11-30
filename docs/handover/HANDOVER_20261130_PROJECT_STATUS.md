# Club Control — projektállapot és fejlesztési átadás
**Állapotfelvétel:** 2026-11-30 (Budapest)
**Források:** GitHub `main` ágak, összevont/nyitott PR-ok, GitHub Actions (Pages + CI), korábbi verziózott handoverek. A „LIVE” frontend soroknál a GitHub Pages telepítés sikeres; ez nem helyettesíti a bejelentkezett felhasználói E2E-t.

## 1. Hitelesített kiadási alapállapot

| Rendszer | Ág / kiadás | Legutóbbi igazolt kiadás | Állapot |
|---|---|---|---|
| Manager | `beacvolleyCC/club-control-manager` / `main` | `fec9a49faf146c2c3b5fd0076d6e76e4638f4d2e`; [Pages #46390169616](https://github.com/beacvolleyCC/club-control-manager/actions/runs/46390169616) | SUCCESS, 2026-11-30 |
| Player | `beacvolleyCC/player_application` / `main` | UI-kód `ddbdf592fe44f53dd1bb458caa6858289fe51104`, dokumentációs HEAD `836c304282aeebe3bd3898cff8085f7e8eaf7b2c`; [Pages #46321402837](https://github.com/beacvolleyCC/player_application/actions/runs/46321402837) | SUCCESS, 2026-11-30 |
| LIVE Supabase | `snqsxlyhontaepembaic` | Pénzügyi csapatfüggő BEAC-bérletfrissítés, Manager teljes-admin `mass.guests` engedélyezőlistája | Migrációk igazoltan alkalmazva |
| TEST Supabase | `szzoubvhlwnojtzqjebc` | Pénzügyi és vendégtesztek; admin DB explorer TEST migráció (korábbi handover szerint) | Nem azonos LIVE adatokkal |
| Külön Manager TEST frontend | Cloudflare Worker `cc-manager-test-beac` | [Workflow #46204432839](https://github.com/beacvolleyCC/club-control-manager/actions/runs/46204432839) | Deploy blokkolt, utolsó ellenőrzött állapot |

A jelen dokumentum a 2026-11-30-i **aktuális összefoglaló**. A korábbi 2026-11-29-i `TEST/draft/nem telepített` bejegyzéseket a későbbi hitelesített LIVE merge-ek és sikeres Pages futások felülírták. Nem szabad azokat automatikusan aktuálisnak tekinteni.

## 2. Elkészült és LIVE-ba kiadott

### Manager
- Adminok és jogosultságok: a Player pénzügyi hozzáférés egy extra jelölő és csapatscope a szokásos admin-szerkesztőn belül, nem külön jogpanel. [Manager PR #108](https://github.com/beacvolleyCC/club-control-manager/pull/108), merge `80e80368fc29fe8a23e0400dd97297bb13635ae5`.
- **Teljes admin mentési hiba javítva:** a frontend 16 modult kínált, a szerver `cc_manager_admin_permissions_replace_v1` allowlistje kihagyta `mass.guests`-t; [PR #109](https://github.com/beacvolleyCC/club-control-manager/pull/109), merge `fec9a49faf146c2c3b5fd0076d6e76e4638f4d2e`. TEST és LIVE 16 modulból 16-ot elfogadó, tranzakcióval visszagörgetett szerepkörös mentési teszt sikeres. CI [#46390170125](https://github.com/beacvolleyCC/club-control-manager/actions/runs/46390170125) SUCCESS. A módosítás **nem** pipált be utólag egyetlen adminfióknak sem jogosultságot; a felhasználónak mentenie kell a kívánt változást.
- A versenysport vendégek Manager-edzésnévsorban, létszámban, Áttekintésben és kezelőben kód- és DB-integrációja [PR #105](https://github.com/beacvolleyCC/club-control-manager/pull/105) által LIVE. A GitHub Pages [2026-11-23 kiadás #45203411776](https://github.com/beacvolleyCC/club-control-manager/actions/runs/45203411776) SUCCESS; az aktuális `main` később is sikeresen kiadva. Az adott valós vendég belépéses/RSVP-s végigtesztje még nyitott.
- Meccsek, tabellák, forma/trend, jegyzőkönyvi UI korábbi LIVE fejlesztései dokumentáltak; az aktuális Manager meccs/regressziós Actions futások sikeresek, de a nyitott staging PR-ok nem tekinthetők kiadottnak.

### Player és közös pénzügy
- [Player PR #40](https://github.com/beacvolleyCC/player_application/pull/40): jogosult fióknál a pénzügyi táblázatgomb a Profil → Díjak és fizetési módok panel első eleme; külön szerkesztő, csapatszűkített jogosultság, keresés/szűrés, BEAC versenyzői `mass_passes` adatok egyeztetése a szerveroldali `cc_player_finance_editor_refresh_passes_v1` RPC-vel. A funkció a **már importált** bérleteket kezeli; nem tölti le maga az új külső munkafüzetet. Kézi adat-zárolás és audit megőrzése tesztelve.
- [Player PR #41](https://github.com/beacvolleyCC/player_application/pull/41): `cc-theme-mode`-hoz igazodó világos/sötét pénzügyi ablak, jobb név/e-mail kontraszt, a Player stílusú forgó/kitöltődő háromszög szűrő, a kereső a panel belsejében, sárga környilas frissítésgomb, jobb felső `×` visszalépés. [Pages #46321314342](https://github.com/beacvolleyCC/player_application/actions/runs/46321314342) és a követő dokumentációs build [#46321402837](https://github.com/beacvolleyCC/player_application/actions/runs/46321402837) SUCCESS. A kapcsolódó QA-k sikeresek.
- LIVE pénzügyi migrációk sikeresen telepítve; a 2026-11-29-i kiadás előtti/utáni adatlétszám-ellenőrzés egyezett: 246 díjrekord, 2773 audit, 3 csapatgrant, 447 BEAC importforrás-sor. Ezek **történeti pillanatképek**, nem állítjuk, hogy a 2026-11-30-i jelenlegi darabszámok is ennyik.

## 3. Még nem LIVE / nyitott fejlesztések

1. **Manager TEST Admin → Adatbázis táblanézet és PIN-belépés:** [draft PR #106](https://github.com/beacvolleyCC/club-control-manager/pull/106), `feature/admin-database-explorer-20261128`. Az Excel-jellegű, olvasási jogosultsággal védett táblanézet és az izolált, hatjegyű TEST Supabase Auth PIN-kód kódja készültséget/CI-sikert mutat; **nem deployolt, nem LIVE**. A külön Cloudflare Worker deploy utolsó ismert sikertelensége: a GitHub Environment `manager-test` alatt hiányzott `CLOUDFLARE_TEST_ACCOUNT_ID` és `CLOUDFLARE_TEST_API_TOKEN`. A `cc-manager-test-beac` Worker `workers.dev` címe létezik, de az új kód **nincs igazolva rajta**. A TEST Auth PIN/jelszó beállítása és belépett E2E ugyancsak nyitott. Titkot/PIN-t nem szabad chatbe vagy repositoryba másolni. A külön TEST Manager PIN megoldásra az `AGENTS.md` általános `Manager OTP megtartása` szabályával összehangolt, egyértelmű **TEST-only kivétel** szükséges.
2. **Vendégrendszer teljes E2E és Player RSVP:** a Manager-integráció LIVE, de a [Player PR #38](https://github.com/beacvolleyCC/player_application/pull/38) és a Manager [PR #101](https://github.com/beacvolleyCC/club-control-manager/pull/101) még nyitott draft. Ne tekintsük az összes vendégből Playerbe való önkiszolgáló RSVP folyamatot befejezettnek. Ellenőrzendő PIN-belépés, szerepkör, poszt, csapat, névsor, létszám, háromállású jelenlét és Manager/Player egyezés.
3. **Finance Analytics és automatizált TEST→LIVE kiadás:** Manager [PR #99](https://github.com/beacvolleyCC/club-control-manager/pull/99), [PR #98](https://github.com/beacvolleyCC/club-control-manager/pull/98), további [PR #97](https://github.com/beacvolleyCC/club-control-manager/pull/97) nyitott draft; nem szabad azokat kiadottnak tekinteni. A már LIVE pénzügyi szerkesztő nem azonos a külön Analytics modullal.
4. **V2 architektúra / egységes HU/EN lokalizáció:** [Manager draft PR #89](https://github.com/beacvolleyCC/club-control-manager/pull/89), az architektúra és TEST-séma alapok állapota külön ellenőrzendő, V2 **nem LIVE**. A Player teljes többnyelvűsítését nem szabad késznek állítani.
5. **Más régi staging PR-ok:** több, 2026. október–novemberi Manager és Player PR nyitva van. Ezeket külön ágon tartsuk, címkézzük (aktuális/duplikált/elavult), és csak célzott ellenőrzés után merge-eljük.

## 4. QA – igazolt és hiányzó tesztek

**PASS:** Manager/Player főági GitHub Pages release; releváns Manager/Player regressziós CI; 16/16 teljes-admin permission TEST/LIVE tranzakciós mentési próba (ROLLBACK); pénzügyi cross-team tiltás; BEAC-versenyzői díj import idempotencia és kézi zárolás TEST-ben; LIVE nem jogosult importhívásának tiltása.

**NINCS igazolva:** tényleges bejelentkezett LIVE böngészős/iOS mobilos end-to-end gomb/űrlap/szűrő/mentés és jogosultságteszt; valós vendég teljes útvonala a Manager és Player oldalakon; izolált új TEST Worker kiadása; teljes V2/EN; teljes pénzügyi Analytics LIVE. CI-/deployment-siker nem ugyanaz, mint egy felhasználói E2E siker.

## 5. Javasolt következő fejlesztési kör — sorrend

1. **LIVE rövid E2E elfogadás:** Manager „Teljes admin” mentés és újranyitás, `mass.guests` pipa; egy kijelölt jogosult és egy nem jogosult Player; 1/3 csapatos pénzügyi szűrés, frissítési jogosultság; világos/sötét téma és `×`; pénzügyi audit. Valós befizetést csak megfelelően előkészített és visszaállítható tesztforgatókönyvvel módosítsunk.
2. **Stabil TEST telepítés:** kifejezett TEST-only auth döntés; Cloudflare `manager-test` környezeti titkok beállítása biztonságos GitHub felületen; izolált Worker build + élő `config.js` ellenőrzése; TEST Auth PIN, belépés, Admin Adatbázis és Player/Manager összefüggés végigtesztelése. LIVE adathoz nem nyúlni.
3. **Vendég end-to-end lezárása:** szerepkör/poszt/RSVP/kártya és létszám egyezése, majd a nyitott PR-ok célzott felülvizsgálata.
4. **Finance Analytics + kontrollált release pipeline**, utána V2 közös lokalizáció és régi PR-ok portfóliójának tisztítása.

## 6. Munkaszabály, kiadási kapu, visszaállítás

- Fejlesztési kör végén mindkét érintett repo `HANDOVER_CURRENT.md` frissítendő, valamint külön verziózott handover a közös státuszról.
- Minden bejegyzésnél: branch/commit/PR, TEST/LIVE adatforrás és deploy, lefuttatott tesztek, nyitott hibák, felhasználói elfogadás, következő lépések, rollback.
- LIVE Supabase: `snqsxlyhontaepembaic`, TEST: `szzoubvhlwnojtzqjebc`. Migráció ne írjon át valós díj-/RSVP-/személyes rekordokat tesztelés címén.
- Frontend rollback: érintett PR revert és új Pages kiadás. Adatbázisban szükség esetén célzott RPC-jogvisszavonás vagy előző auditált függvényverzió visszahelyezése; a napló és a sportolói pénzügyi adatok soha nem törölhetők reflexből.

**Hivatkozások:** [Manager aktuális handover](../../HANDOVER_CURRENT.md), [Player aktuális handover](https://github.com/beacvolleyCC/player_application/blob/main/HANDOVER_CURRENT.md), [TEST Manager PIN handover](HANDOVER_20261128_TEST_PIN_LOGIN.md), [Pénzügyi részletes handover](HANDOVER_20261129_FINANCE_UI_PERMISSIONS_IMPORT.md).
