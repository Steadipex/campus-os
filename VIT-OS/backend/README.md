# CampusOS Backend

The backend is built with **FastAPI**. This first version provides a health check and a sample timetable endpoint. It intentionally uses temporary in-memory data; PostgreSQL integration comes next.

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

Open these URLs in your browser:

- API welcome: http://127.0.0.1:8000/
- Health check: http://127.0.0.1:8000/health
- Interactive API docs: http://127.0.0.1:8000/docs
- Monday timetable: http://127.0.0.1:8000/api/timetable?day=Monday

Try changing the day to `Tuesday`; an empty JSON list is expected because sample data currently exists only for Monday.

## Current endpoint

`GET /api/timetable?day=Monday`

The response is JSON. FastAPI validates the response against the `TimetableEntry` schema.

## Next steps

1. Connect PostgreSQL using SQLAlchemy.
2. Move timetable data into database tables.
3. Connect the Flutter repository to this API with Dio.
4. Keep any future VTOP integration isolated behind the backend and use only authorized access.
