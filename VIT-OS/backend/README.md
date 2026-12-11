# CampusOS Backend

The backend uses **FastAPI + SQLAlchemy**. The timetable endpoint now reads from a database. For a quick local start, it defaults to SQLite; configure PostgreSQL in `.env` when you are ready to use Postgres.

## 1. Create and activate a virtual environment

From this `backend` directory:

```bash
python -m venv .venv
```

Windows PowerShell:

```powershell
.venv\Scripts\Activate.ps1
```

macOS/Linux:

```bash
source .venv/bin/activate
```

## 2. Install dependencies

```bash
pip install -r requirements.txt
```

## 3. Start the development server

```bash
uvicorn main:app --reload
```

The first startup creates the database tables and inserts two demo timetable entries if the table is empty. By default, the local database is `campus_os.db` in this directory.

Open these URLs:

- API welcome: http://127.0.0.1:8000/
- Health check: http://127.0.0.1:8000/health
- Interactive API docs: http://127.0.0.1:8000/docs
- Monday timetable: http://127.0.0.1:8000/api/timetable?day=Monday

Try `Tuesday`; an empty JSON list is expected because the demo data only contains Monday classes.

## Use PostgreSQL

1. Install and start PostgreSQL, then create a database named `campusos`.
2. Copy `.env.example` to `.env`.
3. Edit `DATABASE_URL` with your local PostgreSQL username, password, host, and database name. Example format:

   `postgresql+psycopg://USERNAME:PASSWORD@localhost:5432/campusos`

4. Restart the API.

Never commit your real `.env` file or database password. The repository ignores `.env` files.

### Docker development setup

From `VIT-OS` with Docker Desktop running, set a strong URL-safe alphanumeric development password and start the database first:

```powershell
$env:POSTGRES_PASSWORD = 'choose-a-long-local-password'
docker compose up -d db
docker compose run --rm api alembic upgrade head
docker compose up -d api
```

The API is bound to `127.0.0.1:8000`; use a TLS reverse proxy for remote access. Set `CORS_ORIGINS` to a comma-separated list of trusted browser origins when deploying. The Compose setup and PostgreSQL migration have not yet been tested on a machine with Docker.

The initial migration is for a **new empty database**. Existing databases created by earlier versions must be backed up and their schema compared before any Alembic baseline/stamp; do not run the initial migration blindly over existing tables. The development server still creates missing tables and demo timetable data on startup; schema changes must be managed by migrations for deployment.

## Endpoint

`GET /api/timetable?day=Monday`

The route queries the database, sorts classes by start time, and returns JSON validated by the Pydantic response schema.

## Next steps

1. Connect the Flutter timetable repository to this API using Dio.
2. Replace development demo rows with user-specific timetable data.
3. Add authentication and authorization before storing private student information.
4. Keep any future VTOP integration isolated behind the backend and use only authorized access.
# Authentication and personal tasks (development API)

`POST /api/auth/register` accepts `name`, `email`, and a password of at least 12 characters. `POST /api/auth/login` returns a seven-day bearer token; supply it as `Authorization: Bearer <token>` to `/api/auth/me` and `/api/tasks`. `POST /api/auth/logout` revokes the current token. Tasks support GET, POST, PATCH and DELETE and are scoped to the signed-in account.

Signed-in users can change their password from Profile. The server verifies the current password and revokes all sessions on success, requiring every device to sign in again. This is not an account recovery flow.

Courses store manually entered attendance totals. In Courses, open the course menu and choose **Record attendance**. Apply `alembic upgrade head` before starting the API on an existing migrated database.

Open **Profile → Study materials** to upload and read PDFs. Each account can keep up to 10 PDFs of up to 5 MiB each. The database stores the files, so include materials in database backups and restore tests. For internet-facing deployment, set a 5 MiB request limit on the upload route at the reverse proxy. The API checks the PDF signature and the app renders the document locally.

The dashboard displays in-app reminders for unfinished tasks that are overdue or due within seven calendar days. On Android and iOS, enable **Profile → Task notifications** and allow notifications in device settings. CampusOS schedules the nearest 60 future deadlines for around 9 AM local time on the due date. Android restores future alarms after a reboot. Notification text omits task titles. Reopen the app to sync tasks changed on another device or after changing time zones. Android inexact alarms can arrive late and force-stopping the app can suspend them.

Password recovery is available from **Forgot password?** on the sign-in screen. Run `alembic upgrade head` and configure `SMTP_HOST`, `SMTP_FROM`, and optionally `SMTP_PORT` (default 465), `SMTP_USERNAME`, and `SMTP_PASSWORD`. The SMTP server must support implicit TLS. Keep credentials in the deployment secret store. A request returns the same response for known and unknown addresses, and the server sends a single-use code by email that expires in 15 minutes. A successful reset revokes all existing sessions. Check mail delivery with a test account after deployment. Delivery runs in the API process and has no durable retry queue.

Login accepts ten attempts per client address per fixed 60-second window. The database shares counters across workers, and blocked requests return HTTP 429 with `Retry-After`. Shared networks share a quota. Behind a reverse proxy, trust forwarded addresses only from the proxy's known addresses and have the proxy replace untrusted incoming forwarding headers. Schedule `python -m login_throttle` against the application database to prune old counters. For public deployments, add edge rate limits for distributed traffic and registration.

Passwords are stored as Argon2 hashes and session tokens as SHA-256 hashes. Flutter stores the bearer token using platform secure storage and restores it through `/api/auth/me`. Release builds require an HTTPS API URL; configure `CAMPUSOS_API_URL` at build time. Before production use, add TLS, login throttling, account verification/recovery, database migrations, session management and security review; the development CORS settings and automatic schema creation are not production configuration. Do not enter real credentials into an HTTP development server. The timetable remains shared demo data, not VTOP data.

