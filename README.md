# Guest: admin dashboard

Flutter web app for hotel staff, in Arabic and English. The backend is in `../guest`,
and its README explains how to run the whole system.

**Watch the demo:** [![Guest demo video](https://img.youtube.com/vi/psd69Ijl9YU/maxresdefault.jpg)](https://youtu.be/psd69Ijl9YU)

![The manager's dashboard in English: occupancy, today's figures and the key rack](docs/screenshots/dashboard-en.png)

In Arabic the whole app mirrors from right to left, and the product is named جيست.

![The manager's dashboard in Arabic, laid out from right to left](docs/screenshots/dashboard-ar.png)

### By role

The menu follows the signed-in user's role: Manager (everything), Receptionist (reserve, check in and out,
payments, additions), Employee (additions only) and Guest (the booking app).

| Online bookings wait for approval | A stay, its payments and bill additions |
|---|---|
| ![Approve or reject an online booking](docs/screenshots/approval-en.png) | ![Stay details with bill additions](docs/screenshots/stay-en.png) |

![Payments by cash, card, bank transfer and other methods](docs/screenshots/payments-en.png)

Employees add items to a guest's bill from a phone, and guests book their own stay:

![Employee: adding a restaurant item to a guest's bill](docs/screenshots/employee-en.png)

![Guest: choose a room, confirm, and see your stays](docs/screenshots/guest-en.png)

![The same stay in Arabic](docs/screenshots/stay-ar.png)

*Screenshots use made-up sample data (`scripts/seed_demo.py` in `../guest` creates a similar set).*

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
