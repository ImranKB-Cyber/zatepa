# ZATEPA
- `backend/` Node API for Neon (run `npm i && npm run migrate && npm start`)
- `admin_app/` Flutter admin + delivery app (single login, role detected by backend)
- `client_app/` Flutter customer app (not built yet)
- `.github/workflows/build-apk.yml` builds both APKs
Secrets: API_URL, GOOGLE_SERVICES_JSON. Backend env: DATABASE_URL, JWT_SECRET, MAIN_ADMIN_EMAIL, MAIN_ADMIN_PASSWORD, FIREBASE_SERVICE_ACCOUNT.
