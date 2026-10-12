# CampusOS

A mobile-first student platform for campus information. The initial target is VIT-AP. The project is being built in stages: Flutter UI, a FastAPI backend and database, then authorized VTOP integration if feasible.

## Current features

- Flutter app shell with Home, Timetable, Courses, Tasks, and Profile tabs.
- Timetable day selector for Monday–Saturday.
- Riverpod-powered asynchronous state and GoRouter navigation.
- FastAPI timetable endpoint backed by SQLAlchemy and a local database.
- Flutter timetable repository now requests data from FastAPI using Dio.
- Backend seeds two sample Monday classes into a new database. These are demo entries, not live VTOP data.

## Tech stack

- **Frontend:** Flutter and Dart
- **State management:** Riverpod
- **Navigation:** GoRouter
- **HTTP client:** Dio
- **Backend:** FastAPI
- **Database layer:** SQLAlchemy
- **Database:** SQLite by default for local setup; PostgreSQL supported through `DATABASE_URL`

## Request flow

`TimetableScreen → Riverpod → TimetableRepository → Dio → FastAPI → SQLAlchemy → database`

The API returns JSON, and the Flutter model converts it into `TimetableEntry` objects. The app does not access VTOP directly.

## Run the backend first

From `VIT-OS/backend/`, follow [the backend README](backend/README.md). Quick start:

```bash
python -m venv .venv
# Activate the virtual environment
pip install -r requirements.txt
uvicorn main:app --reload
```

Open http://127.0.0.1:8000/docs to try the API. Keep this server running while testing the Flutter app.

## Run the Flutter app

From `VIT-OS/`:

```bash
flutter pub get
flutter run
```

The default API URL is `http://127.0.0.1:8000`, suitable for Flutter web/desktop on the same computer. For the Android emulator, run:

```bash
flutter run --dart-define=CAMPUSOS_API_URL=http://10.0.2.2:8000
```

For a physical phone, use your computer's LAN IP as the API URL and ensure both devices are on the same network and the firewall permits port 8000.

## Verify the Flutter app

```bash
flutter analyze
flutter test
```

The widget tests use a fake repository so they do not require the backend to be running.

## Roadmap

1. Add authentication and user-specific timetable records.
2. Build out Courses, Tasks, and Profile with persistent data.
3. Investigate authorized VTOP integration without bypassing login, CAPTCHA, or other security controls.
