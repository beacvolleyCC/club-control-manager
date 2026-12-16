## 2026-12-16 – Közösségi esemény: LIVE adatbázis telepítve, online jelentkezés zárva

- Supabase LIVE migráció `cc_community_events_guarded_live_20261216`: sikeres. 11 módosított függvény + privát történeti bérletellenőrző segédfüggvény visszaolvasva. Anon és authenticated közvetlen helper EXECUTE tiltva, Manager mentési RPC jogosultság változatlan. Éles adatdarabszám előtte/utána: 108 esemény, 507 bérlet, 1603 jelentkezés, 0 közösségi esemény. Tényleges bérletadatok olvasásos ellenőrzése: 394 jogosult bérlet, 166 külön e-mail 2026.09.01-től. Korábbi izolált helper QA 8/8. Külön TEST környezet a felhasználó kérésére ebben a körben kihagyva.
- Manager felület főági kiadásra: három feltétel, név, szín, dátum, normál edzéslimit 40 változatlan, közösségi eseménynél max 200, ismétlés tiltva. Új közösségi esemény menthető belső eseményként; a publikus jelentkezést a szerver zárva tartja. Nem jött létre tényleges évzáró esemény. A publikus Worker/Apps Script útvonal nem igazolt, nyilvános E2E és Pages deploy visszaigazolása hiányzik. A közösségi esemény éles online publikálása nem kész. A rollback az előző függvénydefiníciókat tartalmazza; mentett közösségi esemény esetén külön ellenőrzés szükséges.

# DRAFT — Reusable community events (2026-12-16)

**NOT LIVE, NOT READY TO DEPLOY.** Supersedes the previous hard-coded December/ÉVZÁRÓ rule. No public sign-up or database changes have been applied. Do not merge the UI alone: the old save RPC would silently ignore the new policy.

## Approved UX
Tömegsport → Edzések → Új edzés → Szint → Közösségi esemény. Same listing, schedule, roster, cancellation and waitlist as a regular training. Editable name, color (gold default), date/time, court, capacity and registration condition. Three policies:
- CURRENT_MONTH: current monthly pass required, regardless of pass group.
- PASS_SINCE: at least one purchased pass from the chosen local calendar date to registration time, including competition and half-month passes, no current-month or skill restriction.
- OPEN: no pass required, but existing identity/duplicate/rate-limit/capacity/time checks remain.
Default PASS_SINCE. Default semester start February 1 for February–August, September 1 for September–January (previous year in January); explicitly editable. For the requested 2026 year-end choose September 1. No recurrent event in initial draft. No actual event created.

## Persistence contract — implementation pending
Payload: communityEvent = null (regular event) or {policy: CURRENT_MONTH|PASS_SINCE|OPEN, since: YYYY-MM-DD or null}. Title remains in level for backwards-compatible display; event_type stays EDZÉS, session_type TÖMEGSPORT. Server must persist validated configuration under legacy_row.ccCommunityEvent without dropping other legacy keys, including managerWaitlistOnly. Never trust a client supplied policy when checking eligibility: fetch event by workbook and ID. Expose communityEvent in Manager detail and public event data and listing. The event editor currently sends metadata but does NOT have a matching deployed RPC. Older clients must not silently overwrite community metadata or rename an event while dropping its policy. Changing a policy on an event with existing registrations requires explicit safe handling.

## Required changes before deployment
1. Manager create/update RPC validation and persistence; existing edit authorization; detail/list readback. Ensure blank/invalid metadata rejects instead of silently turning into a normal event.
2. Canonical server-side pass check for PASS_SINCE: match normalized email and real pass number in mass_passes for same workbook; purchase_date >= local start date, <= current time and event start; do not extend pass validity globally. CURRENT_MONTH uses normal monthly pass verification but skips skill matching. OPEN needs a distinct non-pass registration state (do not use ELSŐ EDZÉS or VENDÉG). No synthetic shared pass number; preserve duplicate email and real pass safeguards. DB booking and waitlist acceptance must enforce the stored policy; do not trust p_payload.passStatus. Preserve existing ACLs.
3. Actual LIVE Apps Script public router has separate pass, skill, first-training, waitlist, and registration checks. Update all paths including batch queue and offered-place acceptance. Public UI must retain community cards in filters, display the configured condition HU/EN, allow old pass numbers, hide first-training and pass controls only where appropriate. OPEN must not require a fabricated pass number. Current source/deployment access is missing; archived code is reference only, not a deployment source.
4. Manager pass badges: PASS_SINCE valid historical passes must not show false month mismatch or count as first training; OPEN must not show missing-pass error. Verify sanctions, attendance/stats and import refresh behavior separately; existing general rules unchanged unless user explicitly requests exception.
5. TEST data is not LIVE parity (2 passes, missing legacy functions); isolated fixtures and full integration QA required. Test Sep-only, Oct-only, Dec-only, competition, half-month, Aug-before-boundary, wrong email, wrong number, no pass, open event, duplicate, normal event unaffected, waitlist offer/accept, cancellation, safe metadata edit, old cached client, authorization and rollback. Backup before DB change.
6. Only after coordinated release and public E2E should the Manager choice become LIVE. No separate SPORT7 page.

LIVE read-only aggregate previously verified: 394 eligible purchase rows, 166 normalized emails for 2026-09-01 onward (all pass groups).

## 2026-12-16 – LIVE részkiadás előkészítése

- Közösségi esemény Manager szerkesztő, három szabály, mentés/visszaolvasás, publikus lista adatkontraktus, közvetlen foglalás/várólista és elfogadás DB ellenőrzés. A publikus regisztráció szerveroldalon zárva marad közösségi eseményeknél, amíg az éles publikus router nem igazolt. Normál események feltételei nem változnak. Az éles SQL alkalmazását és Pages kiadását külön vissza kell igazolni. Az előző TEST helper 8/8; teljes integráció és élő UI E2E nincs igazolva. Visszaállítás: sql/rollback_community_events_live_backend.sql (a közösségi eseményadatok megtartásával, külön ellenőrzéssel).

