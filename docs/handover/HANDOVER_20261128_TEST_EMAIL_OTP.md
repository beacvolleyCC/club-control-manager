# Club Control — TEST Manager e-mailes egyszer használatos PIN (2026-11-28)

## Tünet
A TEST Manager/V2 belépés e-mailcím + számos OTP mezőt mutat, de a Supabase e-mail **Magic Linket** küld. A kliens az e-mailes OTP folyamatot már használja, tehát a kapcsoló nem a `signInWithOtp` paraméterében, hanem a **Supabase TEST Auth e-mail-sablonjában** van.

## Vizsgált kód
- Manager `app.js`: `auth.signInWithOtp` és `auth.verifyOtp({email,token,type:'email'})`. A kliens kódot kér és számos mezőben ellenőriz.
- V2 Manager/Player TEST `v2/frontend-next/shared/test-rpc.js`: `POST /auth/v1/otp`, `create_user:false`, majd `POST /auth/v1/verify` `type:'email'`, 6–10 számjegyes ellenőrzéssel.
- TEST `szzoubvhlwnojtzqjebc`: jelenleg 1 létező auth.user és 1 aktív Manager rekord (csak aggregált olvasás). LIVE `snqsxlyhontaepembaic` nem érintett.
- Supabase dokumentáció alapján `{{ .ConfirmationURL }}` küld linket, `{{ .Token }}` 6-jegyű egyszer használatos belépőkódot; a Magic Link / OTP **ugyanaz a sablon**.

## Verziózott sablonok
- `auth/templates/TEST_MAGIC_LINK_OTP.html` — Magic Link / OTP e-mail, kizárólag `{{ .Token }}` számmal, belépési link nélkül.
- `auth/templates/TEST_CONFIRM_SIGNUP_OTP.html` — opcionális új felhasználós megerősítés (a V2 TEST belépés eleve `create_user:false`).
- `tests/test-auth-email-otp-template.test.cjs` — ellenőrzi, hogy a két sablonban számos token, linkmentesség és a Managerben `verifyOtp` szerepel.

## Kötelező Auth konfiguráció-váltás a tényleges működéshez
A csatlakoztatott Supabase eszközök adatbázis- és Edge Function-műveleteket támogatnak, de az Auth e-mail sablon konfigurációjának **lekérdezését vagy mentését nem**. Az alábbi lépés ezért **NINCS végrehajtva**; a puszta GitHub fájl nem állítja át a Supabase e-maileket.

1. Supabase Dashboard > **TEST** projekt `szzoubvhlwnojtzqjebc` > Authentication > Email Templates > **Magic Link** (egyes UI-verziókban „Magic Link or OTP”).
2. Subject: `Club Control TEST – belépési kód`; Body: az `auth/templates/TEST_MAGIC_LINK_OTP.html` teljes tartalma. Mentés.
3. Ha a régi Manager TEST új felhasználót is létrehoz a kódkérésben, a **Confirm signup** sablont is célszerű számosra állítani az `auth/templates/TEST_CONFIRM_SIGNUP_OTP.html` fájlból, de a preferált TEST belépés létező jogosult fiókot használ (create_user:false).
4. Új kódkérés a TEST Managerből; az e-mailben számkódnak kell lennie, link nélkül. Bevitel, belépés, `cc_manager_bootstrap_v1` jogosultságellenőrzés és negatív teszt más fiókkal.
5. Csak TEST környezetben; LIVE template és bejelentkezési mód változatlan. Az egyszer használatos, lejáró PIN nem egyezik meg a vendégprofil külön 6–12 jegyű PIN-jével.

## Állapot és QA
GitHub PR #106, feature `feature/admin-database-explorer-20261128`. E-mail HTML és unit/regressziós ellenőrzés előkészítve, de a **TEST Supabase Auth sablonját csak projektbeállítás vagy Management API** tudja menteni. A dokumentált módosítás még nem teljes/élő, és tényleges e-mail beérkezés + bejelentkezés E2E igazolás is hiányzik. Nincs LIVE kód/SQL/konfiguráció módosítás.

Forrás: https://supabase.com/docs/guides/auth/auth-email-passwordless és https://supabase.com/docs/guides/auth/auth-email-templates
