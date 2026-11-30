# Club Control — meglévő TEST LIVE mirror: tervezési handover (2026-11-30)

**Állapot:** csak GitHub tervezési kör, `feature/existing-test-live-mirror-20261130`.
**Architektúra:** [EXISTING_TEST_LIVE_MIRROR_20261130](../architecture/EXISTING_TEST_LIVE_MIRROR_20261130.md).

## Elkészült
- Meglévő LIVE és TEST Supabase projektek read-only felmérése; a kiválasztott admin fiókjának létezése mindkét Auth + Manager rendszerben igazolt (egy-egy találat).
- Felismert drift: LIVE public 54 / TEST public 82 tábla; TEST V2/i18n funkciók megtartandók; eltérő üzleti rekordlétszámok.
- Rögzítve: NEM hozunk létre új Supabase projektet, a meglévő TEST projektben privát mirror sémát és visszaállítható tesztmunkaterületet tervezünk.
- Single-admin deny-by-default, auth/session titkok nem másolhatók, outbound értesítések tiltása, egyirányú CDC előfeltételei és G0–G4 kapuk.

## Nem készült el / még nincs telepítve
- Sem adatmásolás, sem tábla-/RLS-migráció, sem tényleges CDC, sem bejelentkezési módosítás, sem Cloudflare TEST deploy **nem történt**.
- A LIVE és TEST alkalmazások, adatok és meglévő jogosultságok változatlanok.

## QA
- Read-only adatbázis állapot- és adminlétezés-ellenőrzés: PASS.
- Single-admin valódi negatív/pozitív E2E: NOT RUN.
- Személyes adat másolás/visszaolvasás: NOT RUN.
- CDC drift/idempotencia/lag: NOT RUN.
- LIVE-írás tiltás és outbound tiltás: NOT RUN.

## Nyitott blokkerek és következő lépések
1. G0: privát hozzáférés ellenőrzése minden TEST Data API/RPC és web útvonalon; erős TEST admin hitelesítés; outbound küldések blokkolása.
2. G1: teljes PK/FK/trigger/RPC/cron és érzékeny mező audit, explicit business allowlist és konzisztens snapshot előkészítés.
3. TEST Worker telepítéshez a meglévő `manager-test` environment hiányzó Cloudflare titkainak biztonságos konfigurálása.
4. G2: csak a G0 igazolása után LIVE üzleti adatokról konzisztens másolat, CDC létrehozása és ellenőrzése.
5. G3–G4: visszaállítható teszt-munkaterület, bejelentkezett E2E és felügyelet.

**Rollback:** a feature branch eldobható. Nincs DB és LIVE érintettség.
