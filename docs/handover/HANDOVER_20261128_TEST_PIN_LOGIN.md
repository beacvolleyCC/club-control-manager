# Club Control — Manager TEST állandó PIN belépés SMTP nélkül (2026-11-28)

## Döntés
A TESThez nem szükséges SMTP-t konfigurálni. A meglévő Supabase Auth email-alapú felhasználón és Manager jogosultsági rendszeren belül működő, **állandó numerikus TEST-jelszót (PIN)** használunk. Ez **nem** ugyanaz, mint a vendégrendszer saját guest PIN RPC-je: a Manager továbbra is Supabase Auth hozzáférési tokent kap, és a normál Manager bootstrap/RPC jogosultsági vizsgálat változatlan. Az e-mailcím a felhasználó azonosítója; első belépés után TEST-ben megjegyezhető, a PIN soha.

## Megvalósítás
- `feature/admin-database-explorer-20261128`, PR #106, továbbra is draft.
- `app.js` explicit TEST build kapu: `DATA_MODE==='supabase'`, `TEST_PIN_LOGIN===true`, és a `BUILD` tartalmazza a `TEST` jelölést. A közös forrásban **nincs hardcoded TEST Supabase URL**. Csak TEST környezetben `auth.signInWithPassword({email,password:pin})` hívás, 10–16 számból álló állandó PIN, majd a meglévő `loadLiveData()` Manager-jogosultság ellenőrzés. Sikertelen bootstrap után helyi Supabase kijelentkeztetés. PIN nem kerül localStorage-ba, buildbe, GitHubba vagy a handoverbe.
- `index.html`: TEST PIN mező, LIVE-ban rejtve; LIVE továbbra is `signInWithOtp` / `verifyOtp`.
- `scripts/build-manager-test-pin.cjs`: kizárólag izolált `dist-test-pin/` csomagot készít, benne explicit TEST adatbázis-végpont, TEST publikus kulcs, `TEST_PIN_LOGIN:true`, TEST build marker, külön cache, PWA identity, szigorú TEST CSP, noindex; az eredeti LIVE configot nem módosítja. Build check: nincs LIVE backend URL, nincs `service_role` vagy secret key, nincs TEST auto user creation, nincs SQL/docs/tests adatcsomagolás.
- `tests/test-manager-pin-login.test.cjs` és `.github/workflows/cc-admin-database-explorer-qa.yml`: PIN-jogosultság, TEST-only gate, LIVE OTP változatlan, szintaxis, bundle, és Admin Adatbázis QA.
- GitHub code head `5212b9c17fb76b54fdac1d1dbd9a17fcca3193ac`: **10/10 Actions workflow PASS**, az Admin database explorer TEST QA (including PIN and isolated TEST build) PASS. A workflow csak artifactot tölt fel, **NEM deployol** LIVE/TEST Cloudflare-re automatikusan.

## TEST Auth előkészítés
- TEST Supabase projekt `szzoubvhlwnojtzqjebc`: jelenleg **1 auth user, ebből 1 confirmed, 1 tárolt jelszóval rendelkezik** (aggregált, read-only ellenőrzés). Nem olvastunk, és nem írunk a jelszóhashből/-ba.
- A felhasználó megadott új állandó PIN-je nincs; ezért a TEST fiók meglévő, jelenleg ismeretlen jelszavát nem állítottuk át. Supabase Auth user password módosítása támogatott Auth Admin API-val (kizárólag megbízható szerver; `auth.admin.updateUserById`) vagy Dashboard-folyamattal; NEM közvetlen `auth.users` SQL UPDATE-tel.
- **Kiadási kapu:** valós TESThez a felhasználó állítson be erős, egyedi 10–16 számjegyű jelszót a TEST fiókon; ugyanazt a jelszót használja PIN-ként. Meglévő jelszó is elfogadható, ha megfelel. Jelszót/API kulcsot ne küldjön chatbe. Szükséges a TEST artifact dedikált TEST-hostra telepítése és valódi bejelentkezett E2E, nemcsak CI.

## Korlátok
- Nem hoztunk létre Auth-bypass, hardcoded admin account, vendég belépési út vagy API-kiiktatásos szimulációt.
- LIVE Supabase/Manager nem módosult. Az új TEST PIN frontend csak a külön TEST buildből látszik; **a TEST build artifact nem nyilvános, telepített URL**.
- A külön V2 `v2/frontend-next` OTP kódja nem módosult ebben a körben; későbbi V2 integrációban használható azonos Supabase TEST-jelszó megoldás.

## Visszaállítás
A feature ágon a TEST PIN UI/feature flag/build kitörölhető, a Supabase TEST felhasználói rekord és az SMTP/Email Templates beállítások módosítása nélkül. Nincs új SQL migráció.
