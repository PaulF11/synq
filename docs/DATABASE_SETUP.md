# Aiven MySQL and SYNQ backend setup

SYNQ uses MySQL on Aiven and Express for the API. Urban Danger credentials and data must not be reused or modified.

## 1. Prepare credentials

Use the existing Aiven database named `defaultdb`. The backend connects as the dedicated `synq_app` user over TLS with CA verification enabled. The application and migrations use only tables beginning with `synq_`; they do not query or modify Urban Danger tables.

The configured `synq_app` account authenticates over verified TLS and has the database-scoped runtime privileges `SELECT`, `INSERT`, `UPDATE`, and `DELETE` on `defaultdb.*`. It has no schema-management privileges. Migrations use a separate, temporary `synq_migrator` account and a separate local configuration file.

Download the Aiven CA certificate. Keep it outside source control, for example:

`C:\SYNQ\secrets\aiven-ca.pem`

Copy the file:

`backend\.env.example`

to:

`backend\.env`

Set only the following values:

```text
DB_HOST=synq-paterostechnologicalcollege-f457.e.aivencloud.com
DB_PORT=27021
DB_CONNECT_TIMEOUT_MS=10000
DB_NAME=defaultdb
DB_SSL=true
DB_USER=synq_app
DB_PASSWORD=<dedicated SYNQ MySQL password>
DB_SSL_CA_PATH=C:\SYNQ\secrets\aiven-ca.pem
JWT_SECRET=<a new random secret>
CORS_ORIGIN=http://localhost:8080
```

Never put `DB_PASSWORD` or `JWT_SECRET` in Flutter source or commit `backend/.env`.
The backend defaults `DB_CONNECT_TIMEOUT_MS` to 10000 and requires both `DB_SSL=true`
and a CA path when the configured host is on Aiven. Certificate verification remains enabled.

## 2. Create restricted accounts

Using an authorized administrator for this Aiven MySQL service (never Urban Danger), create a temporary migration account and grant it only what the current migration runner needs:

```sql
CREATE USER 'synq_migrator'@'%' IDENTIFIED BY '<enter a unique password in the SQL client>';

GRANT SELECT, INSERT, CREATE, REFERENCES
ON `defaultdb`.*
TO 'synq_migrator'@'%';

GRANT SELECT, INSERT, UPDATE, DELETE
ON `defaultdb`.*
TO 'synq_app'@'%';
```

Enter a newly generated password directly in the authorized SQL client; do not paste it into chat or source control. The migration account needs `SELECT` and `INSERT` for the migration ledger, `CREATE` for the tables, and `REFERENCES` for foreign-key constraints. The schema declares indexes inline in `CREATE TABLE`; it does not run separate `CREATE INDEX` or `ALTER TABLE` statements, so the current migration does not need separate `INDEX` or `ALTER` grants. The runtime account needs only `SELECT`, `INSERT`, `UPDATE`, and `DELETE`. Neither account needs global privileges on `*.*`.

Verify the account grants before continuing:

```sql
SHOW GRANTS FOR 'synq_app'@'%';
SHOW GRANTS FOR 'synq_migrator'@'%';
```

Latest local verification authenticated as `synq_app@%` on MySQL 8.4.11 with verified CA-based TLS. `SELECT DATABASE(), CURRENT_USER(), VERSION()` returned `defaultdb`, `synq_app@%`, and `8.4.11`. `SHOW GRANTS FOR CURRENT_USER` confirmed `USAGE ON *.*` plus `SELECT, INSERT, UPDATE, DELETE ON defaultdb.*`; no `CREATE`, `ALTER`, `INDEX`, or `REFERENCES` grants are present. The runtime account successfully performed CRUD and read all migrated SYNQ tables.

The local `backend/.env.migrate` file authenticates as `synq_migrator@%` over verified TLS (TLS authorized, cipher `TLS_AES_256_GCM_SHA384`) to `defaultdb` on MySQL 8.4.11. Its grants are `USAGE ON *.*` and `SELECT, INSERT, CREATE, REFERENCES ON defaultdb.*`; no corresponding global migration privileges remain.

## 3. Run migrations

The separate local configuration is ignored by Git. Keep the password in that file; do not share it in chat or put migration credentials in Flutter or the runtime `.env`. The migration runner requires verified TLS and the exact database name `defaultdb`; it refuses to reuse the runtime account.

```powershell
cd C:\SYNQ\backend
npm run migrate
npm test
npm start
```

The runner verifies that the selected database is `defaultdb`, lists only existing `synq_` tables, and refuses to proceed if it finds untracked SYNQ tables without the migration ledger. Applied migration names and SHA-256 checksums are recorded in `synq_schema_migrations`; changed applied files are rejected. The initial migration has been applied successfully: 15 application tables plus the ledger (16 total), 20 foreign keys (all targeting SYNQ tables), and 41 indexes on SYNQ tables were verified. A second run reported the migration already applied with its checksum unchanged. The migration contains an initial `USE defaultdb` and only additive `CREATE TABLE IF NOT EXISTS` statements for `synq_` tables; MySQL DDL is not transactionally rolled back. Existing Urban Danger tables and records were not queried or modified.

After a successful migration, remove the one-time migration credential:

```sql
DROP USER 'synq_migrator'@'%';
```

Then delete the local `backend/.env.migrate`. Recreate a separate migration account only when a future schema change needs to be applied.

## 4. Run Flutter

Start the backend on port 3000, then:

```powershell
cd C:\SYNQ
flutter run -d chrome --web-port=8080 --dart-define=SYNQ_API_URL=http://localhost:3000
```

Android emulator default:

```powershell
flutter run -d <device-id> --dart-define=SYNQ_API_URL=http://10.0.2.2:3000
```

## 5. API checks

- `GET /api/health`
- `POST /api/auth/register`
- `POST /api/auth/login`
- `GET /api/profile/me`
- `PUT /api/profile/me`
- `POST /api/profile/logout`
- `POST /api/study-materials`
