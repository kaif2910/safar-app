# SAFAR (Flutter local prototype)
Secure Alert Framework for Anonymous Reporting of Vehicle Issues. Flutter + Dart, Material 3, Provider, local JSON persistence (shared_preferences). Fictional demo data only.

## Run (Windows)
1. Install Flutter + Android Studio; start an emulator or connect a phone.
2. Double-click `scripts\start-windows.bat`, or:
   `flutter create . --project-name safar --platforms=android,windows` (first time only, generates platform folders; does not overwrite `lib/`), then `flutter pub get`, `flutter run`.
3. Tests: `flutter test`.

## Demo accounts (local-only, no passwords)
Reporter, Owner (Asha: MH 00 AB 1234, MH 00 CD 5678), Owner 2, Driver (Kiran, assigned to MH00AB1234), Admin. Reset via the app-bar reset icon.

## Simulated / not implemented
OTP, FCM push, WebRTC calls, RTO/VAHAN, AI detection, Flask/MySQL. Alerts are in-app only.

## Status
Written without a Flutter SDK available: NOT yet compiled, analyzed or run. Run `flutter analyze` and `flutter test` first and fix any errors.
See `docs/ARCHITECTURE.md`.

## MySQL
`database/safar_mysql_schema.sql` is a MySQL 8 schema + demo seed for the future backend. Import: `mysql -u root -p < database/safar_mysql_schema.sql`. The app itself still runs on local storage; no Flask server is included yet.
