# SYNQ architecture

## Frontend

SYNQ is a Flutter application shared across web and Android. The main layers are:

- `lib/theme` - colors, typography, and reusable theme configuration
- `lib/widgets` - responsive app shell, sidebar, and bottom navigation
- `lib/screens` - dashboard and feature screens
- `lib/models` - typed domain records
- `lib/state` - Provider state and demo repositories

## Responsive behavior

The app uses a 248px desktop sidebar when width is at least 900px. Narrow layouts use a drawer and mobile bottom navigation. Figma reference widths are 1440px desktop and 390px mobile.

## Demo mode

Demo mode stores realistic sample data in `SynqState`. It can be selected from the login screen while Aiven is unavailable. Demo mode must not be presented as real student activity.

## Aiven MySQL integration

The Express API uses MySQL parameterized queries, bcrypt password hashes, JWTs, and session token hashes. The migration only creates `synq_` tables in Aiven `defaultdb`. All database credentials remain in `backend/.env`.
