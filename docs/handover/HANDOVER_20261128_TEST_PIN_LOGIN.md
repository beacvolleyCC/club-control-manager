# Club Control — Manager TEST állandó PIN belépés SMTP nélkül (2026-11-28)

## Döntés
A TESThez nem szükséges SMTP-t konfigurálni. A meglévő Supabase Auth email-alapú felhasználón és Manager jogosultsági rendszeren belül működő, **állandó numerikus TEST-jelszót (PIN)** használunk. Ez **nem** ugyanaz, mint a vendégrendszer saját guest PIN RPC-je: a Manager továbbra is Supabase Auth hozzáférési tokent kap, és a normál Manager bootstrap/RPC jogosultsági vizsgálat változatlan. Az e-mailcím a felhasználó azonosítója; első belépés után TEST-ben megjegyezhető, a PIN soha.

## Megvalósítás
- `feature/admin-database-explorer-20261128`, PR #106, továbbra is draft.
- `app.js` explicit TEST build kapu: `DATA_MODE==='supabase'`, `TEST_PIN_LOGIN===true`, és a `BUILD` tartalmazza a `TEST` jelölést. A közös forrásban **nincs hardcoded TEST Supabase URL**. Csak TEST környezetben `auth.signInWithPassword({email,password:pin})` hívás, 6 számból álló állandó PIN, majd a meglévő `loadLiveData()` Manager-jogosultság ellenőrzés. Sikertelen bootstrap után helyi Supabase kijelentkeztetés. PIN nem kerül localStorage-ba, buildbe, GitHubba vagy a handoverbe.
- `index.html`: TEST PIN mező, LIVE-ban rejtve; LIVE továbbra is `signInWithOtp` / `verifyOtp`.
- `scripts/build-manager-test-pin.cjs`: kizárólag izolált `dist-test-pin/` csomagot készít, benne explicit TEST adatbázis-végpont, TEST publikus kulcs, `TEST_PIN_LOGIN:true`, TEST build marker, külön cache, PWA identity, szigorú TEST CSP, noindex; az eredeti LIVE configot nem módosítja. Build check: nincs LIVE backend URL, nincs `service_role` vagy secret key, nincs TEST auto user creation, nincs SQL/docs/tests adatcsomagolás.
- `tests/test-manager-pin-login.test.cjs` és `.github/workflows/cc-admin-database-explorer-qa.yml`: PIN-jogosultság, TEST-only gate, LIVE OTP változatlan, szintaxis, bundle, és Admin Adatbázis QA.
- GitHub code head `5212b9c17fb76b54fdac1d1dbd9a17fcca3193ac`: **10/10 Actions workflow PASS**, az Admin database explorer TEST QA (including PIN and isolated TEST build) PASS. A workflow csak artifactot tölt fel, **NEM deployol** LIVE/TEST Cloudflare-re automatikusan.

## TEST Auth előkészítés
- TEST Supabase projekt `szzoubvhlwnojtzqjebc`: jelenleg **1 auth user, ebből 1 confirmed, 1 tárolt jelszóval rendelkezik** (aggregált, read-only ellenőrzés). Nem olvastunk, és nem írunk a jelszóhashből/-ba.
- A felhasználó megadott új állandó PIN-je nincs; ezért a TEST fiók meglévő, jelenleg ismeretlen jelszavát nem állítottuk át. Supabase Auth user password módosítása támogatott Auth Admin API-val (kizárólag megbízható szerver; `auth.admin.updateUserById`) vagy Dashboard-folyamattal; NEM közvetlen `auth.users` SQL UPDATE-tel.
- **Kiadási kapu:** valós TESThez a felhasználó állítson be erős, egyedi 6 számjegyű jelszót a TEST fiókon; ugyanazt a jelszót használja PIN-ként. Meglévő jelszó is elfogadható, ha megfelel. Jelszót/API kulcsot ne küldjön chatbe. Szükséges a TEST artifact dedikált TEST-hostra telepítése és valódi bejelentkezett E2E, nemcsak CI.

## Korlátok
- Nem hoztunk létre Auth-bypass, hardcoded admin account, vendég belépési út vagy API-kiiktatásos szimulációt.
- LIVE Supabase/Manager nem módosult. Az új TEST PIN frontend csak a külön TEST buildből látszik; **a TEST build artifact nem nyilvános, telepített URL**.
- A külön V2 `v2/frontend-next` OTP kódja nem módosult ebben a körben; későbbi V2 integrációban használható azonos Supabase TEST-jelszó megoldás.

## Visszaállítás
A feature ágon a TEST PIN UI/feature flag/build kitörölhető, a Supabase TEST felhasználói rekord és az SMTP/Email Templates beállítások módosítása nélkül. Nincs új SQL migráció.

## 2026-11-29 – Valódi Cloudflare Worker telepítési cél beazonosítva
A felhasználó által használt TEST URL: `https://cc-manager-test-beac.elteroplabda.workers.dev/#mass/trainings`. A korábbi `test/20261026-manager-document-intake` ágon már létező `wrangler.jsonc` pontos Worker neve `cc-manager-test-beac`; **nem Cloudflare Pages**, hanem Worker statikus asset deployment.
- Új `wrangler.manager-test-pin.jsonc` a pontos, már meglévő Worker névvel és kizárólag a `dist-test-pin/` asset mappával, LIVE route nélkül.
- Új `.github/workflows/cc-manager-test-worker-deploy.yml`: TEST ági pushkor csomag ellenőrzés és `wrangler deploy --config wrangler.manager-test-pin.jsonc`, majd az adott workers.dev `config.js` éles visszaolvasásával kötelező `TEST_PIN_LOGIN:true`, TEST Supabase URL validáció.
- A **valós Actions run** `46204432839` (2026-11-29 00:02 UTC) a build/syntax/unit tests és TEST isolation guard után **megállt**. Kizárólag a Cloudflare credential gate blokkol: a `manager-test` GitHub Environment alatt mindkettő üres: `CLOUDFLARE_TEST_ACCOUNT_ID`, `CLOUDFLARE_TEST_API_TOKEN`. A Wrangler deploy és éles visszaolvasás nem futott. URL jelenleg **még a régi e-mailes belépést** szolgálhatja ki, NEM szabad állítani, hogy élesült.
- A felhasználó a Cloudflare fiókazonosítót és a `Edit Cloudflare Workers` jogú, tesztre korlátozott API tokent **csak a GitHub `Settings → Environments → manager-test → Environment secrets`** felületére írja be, ne chatbe. A beállítás után a fenti workflow `Re-run failed jobs` funkcióval újraindítható és a konkrét URL ellenőrizhető.
- Még ezután is külön TEST Supabase Auth jelszó/PIN beállítás (pontosan 6 számjegy) szükséges; a meglévő TEST auth user jelszava ismeretlen, nem módosult. Nem szabad az Auth DB jelszóhashét közvetlen SQL-lel írni.
- Sem LIVE deploy, sem LIVE Supabase módosítás nem történt ebben a körben.
