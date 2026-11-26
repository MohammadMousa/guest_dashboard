# Guest: admin dashboard

Flutter web app for hotel staff, in Arabic and English. The backend is in `../guest`,
and its README explains how to run the whole system.

![The dashboard in English: greeting, occupancy, today's figures and the key rack](docs/screenshots/dashboard-en.png)

In Arabic the whole app mirrors from right to left, and the product is named جيست.

![The dashboard in Arabic, laid out from right to left](docs/screenshots/dashboard-ar.png)

*Screenshots use made-up sample data.*

## Develop

    flutter run -d chrome --web-port 8084

The API must be running, and port 8084 free (stop the `dashboard` container first:
`docker compose stop dashboard` in `../guest`).

- API address: `web/config.json`, read at start-up.
- Texts: `lib/l10n/app_en.arb` and `app_ar.arb`; add every key to both.
- Use direction-aware layout (`EdgeInsetsDirectional`, `AlignmentDirectional`) so Arabic mirrors correctly.
- The menu is shaped by the user's permissions; the backend does the real enforcement.
- The session token is kept in browser storage, so never load third-party scripts into this app.

## Look and feel

The "Concierge Desk" identity: ivory, forest green and brass. Colours, fonts and component styles
are in `lib/theme/brand.dart`, and shared pieces in `lib/widgets/brand_widgets.dart`; use them
instead of one-off colours. Brass is for decoration and large type; use `brassText` for small text.
Capitals and letter spacing go through `Brand.overline` and `Brand.caps`, because letter spacing
breaks Arabic joins.

The dashboard's key rack comes from `/api/availability/overview`. The greeting uses `hotelTime` and
"Recently booked" uses `createdMinutesAgo`, both from `/api/dashboard`; without them the greeting is
neutral and the booking's dates are shown.

## Screens

Rooms (room list, room types and availability), Reservations (book, edit, cancel, check in, extend, check out), Guests (with
reservation history) and Settings (hotel details and users). Payments lists all money received and
returned; a reservation's payments (including online links and QR codes) open from its details.
Gateways are switched on under Settings. The Dashboard shows today at the
hotel (money only for users with the reports permission), and Reports shows revenue, payments and
balances.

### Reports

![Reports: revenue, payments and balances, with payments by method and by day](docs/screenshots/reports-en.png)

### Rooms

![The room list in Arabic, with room type, capacity, nightly rate and condition](docs/screenshots/rooms-ar.png)

## Build

    ./scripts/build-web.sh

Always use the script: it keeps the drawing engine inside the app. Fonts are bundled too
(`fonts/`), so the app loads nothing from the internet. Keep it that way.

## Test

    flutter analyze && flutter test
