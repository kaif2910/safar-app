# Architecture, schema and API (future)
Local: `Screens (Provider) -> SafarService (rules) -> Repository (interface) -> LocalRepository (JSON in shared_preferences)`.
Future: replace LocalRepository with an API-backed repository: `Flutter -> Flask REST -> MySQL`; FCM for push; WebRTC for calls; JWT+OTP for auth. Business rules in SafarService (cooldown, permissions, transitions) must move server-side.

## Future MySQL tables
users(id PK, name, email UNIQUE, role, is_active) | vehicles(id PK, owner_id FK users, reg_norm UNIQUE, make, colour, nickname, verification_status) | authorized_drivers(id PK, vehicle_id FK, user_id FK, perms, status) | reports(id PK, ref UNIQUE, vehicle_id FK, reporter_id NULL, issue, description, status, is_flagged, flag_reason, created_at, INDEX(vehicle_id, created_at)) | notifications(id PK, user_id FK, report_id FK, title, read_at, channel, delivery_status) | audit_logs(id PK, actor_id, action, entity, entity_id, details, created_at)

## Future REST endpoints (/api/v1)
POST auth/register, auth/login, auth/logout; GET me; GET/POST vehicles; GET vehicles/lookup?registration= (safe fields only); PATCH/DELETE vehicles/:id; GET/POST vehicles/:id/drivers; DELETE vehicles/:id/drivers/:driverId; POST/GET reports; GET reports/:id; PATCH reports/:id/status; POST reports/:id/flag; GET notifications; PATCH notifications/:id/read; admin moderation endpoints.
Privacy: lookup/report responses never include owner phone/email. Errors: 400 validation, 401, 403, 404, 429 cooldown.
