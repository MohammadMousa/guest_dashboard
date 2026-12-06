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

![Employee: adding a restaurant item to a guest's bill](docs/screenshots/employee-en.png)

![Guest: choose a room, confirm, and see your stays](docs/screenshots/guest-en.png)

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

What each role sees follows its permissions.

- **Dashboard:** today at the hotel, the key rack, and online bookings awaiting approval. Money appears
  only for users with the reports permission.
- **Additions** (receptionist, employee, manager): in-house rooms; add or void bill items.
- **Rooms:** room list, room types and availability.
- **Reservations:** book, edit, cancel, approve or reject online bookings, check in, extend, check out.
- **Guests:** profiles with reservation history.
- **Payments:** all money received and returned; a reservation's payments (online links and QR codes
  included) open from its details. Gateways are switched on under Settings.
- **Reports:** revenue (room nights plus extras), payments by method and day, open balances.
- **Settings:** hotel details and users, with roles Manager, Receptionist, Employee and Viewer.
- **Guest app** (`screens/portal/`): a separate, mobile-first app for the GUEST role, with sign-up,
  Book and My stays.

## Build

    ./scripts/build-web.sh

Always use the script: it keeps the drawing engine inside the app. Fonts are bundled too
(`fonts/`), so the app loads nothing from the internet. Keep it that way.

## Test

    flutter analyze && flutter test
