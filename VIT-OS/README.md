# CampusOS

A mobile-first student platform for campus information. The initial target is VIT-AP. The project is being built in stages: Flutter UI first, then a FastAPI backend and PostgreSQL, followed by an authorized VTOP integration if feasible.

## Current Flutter features

- Home, Timetable, Courses, Tasks, and Profile tabs.
- Timetable day selector for Monday–Saturday.
- Riverpod-powered asynchronous state.
- GoRouter navigation and a shared Material 3 theme.
- Timetable data is still mock data in the Flutter repository.

## Tech stack

- **Frontend:** Flutter and Dart
- **State management:** Riverpod
- **Navigation:** GoRouter
- **HTTP client:** Dio (dependency added; API connection is the next step)
- **Backend:** FastAPI (initial API scaffold in `backend/`)
- **Database:** PostgreSQL (planned next; not connected yet)

## Architecture

Current Flutter flow:

`TimetableScreen → Riverpod provider → TimetableRepository → mock data`

Initial backend flow:

`HTTP request → FastAPI route → sample in-memory timetable → JSON response`

Planned full flow:

`Flutter → Riverpod → Repository/Dio → FastAPI → PostgreSQL`

Any future VTOP integration will be isolated behind the backend and will use authorized access only.

## Run the Flutter app

From `VIT-OS/`:

```bash
flutter pub get
flutter run
```

Verify it with:

```bash
flutter analyze
flutter test
```

## Run the backend

From `VIT-OS/backend/`, follow [the backend README](backend/README.md). In short:

```bash
python -m venv .venv
# Activate the virtual environment, then:
pip install -r requirements.txt
uvicorn main:app --reload
```

Open http://127.0.0.1:8000/docs to try the API interactively.

## Roadmap

1. Add PostgreSQL and SQLAlchemy persistence to the backend.
2. Connect the Flutter timetable repository to FastAPI using Dio.
3. Replace mock data with database-backed records.
4. Add authentication and other campus features.
5. Investigate authorized VTOP integration without bypassing login, CAPTCHA, or other security controls.
