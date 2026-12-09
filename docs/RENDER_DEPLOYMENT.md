# Render Deployment Preparation

## Service settings

- Root directory: `backend`
- Build command: `npm install`
- Start command: `npm start`
- Health check: `/healthz`
- Database health: `/api/health`
- Runtime: Node.js production
- Bind address: `0.0.0.0`, using `process.env.PORT`

## Required production environment variables

- `NODE_ENV=production`
- `JWT_SECRET=<generated Render secret>`
- `JWT_EXPIRES_IN=7d`
- `DB_HOST=<Aiven hostname ending in aivencloud.com>`
- `DB_PORT=<Aiven MySQL port>`
- `DB_NAME=defaultdb`
- `DB_USER=<runtime database account>`
- `DB_PASSWORD=<runtime database password>`
- `DB_SSL=true`
- `DB_SSL_CA_PATH=/etc/secrets/aiven-ca.pem`
- `CORS_ORIGIN=<approved Netlify or local frontend origin>`
- `DB_CONNECT_TIMEOUT_MS=10000`
- `DB_POOL_LIMIT=10`
- `AUTH_RATE_LIMIT_WINDOW_MS=900000`
- `AUTH_RATE_LIMIT_MAX=20`

Do not commit any value above. The CA secret file must be mounted by Render and remain readable by Node.

## TLS verification

The backend always creates `mysql2` SSL options with `rejectUnauthorized: true`. It does not disable verification or fall back to an insecure connection.

Before redeployment, Render logs should show `/healthz` succeeding. `/api/health` should report `liveDatabase: true` only after `SELECT 1` succeeds. The sanitized `diagnostic.tls` fields distinguish missing files, unreadable files, and PEM parsing failures.

The exact Render-side `HANDSHAKE_SSL_ERROR` cause remains unverified until Render runtime logs expose the sanitized TLS fields or Render Shell can inspect `/etc/secrets/aiven-ca.pem` metadata.

## Persistent uploads

Render Free instances are not suitable for the current local upload implementation because instance files are temporary. The backend defaults to local filesystem storage and will continue to do so for local development.

Set `MATERIAL_STORAGE=r2` only after the R2 bucket and credentials are configured and tested. Incomplete R2 configuration intentionally fails startup instead of silently losing files.

Required R2 variables:

- `MATERIAL_STORAGE=r2`
- `R2_ENDPOINT=<S3-compatible endpoint URL>`
- `R2_BUCKET=<private bucket name>`
- `R2_ACCESS_KEY_ID=<R2 API credential>`
- `R2_SECRET_ACCESS_KEY=<R2 API secret>`

Leave `MATERIAL_STORAGE=local` during local development.

## Flutter against an actual verified Render backend

Do not build with a placeholder or localhost URL for a production deployment:

```powershell
flutter run -d chrome --dart-define=SYNQ_API_URL=https://YOUR-ACTUAL-RENDER-URL
```

A production release build uses the same setting:

```powershell
flutter build web --release --dart-define=SYNQ_API_URL=https://YOUR-ACTUAL-RENDER-URL
```

## CORS

Configured local origins remain:

- `http://localhost:8080`
- `http://localhost:5191`

Add the deployed frontend origin explicitly to `CORS_ORIGIN`. Do not use `*` for this application.
