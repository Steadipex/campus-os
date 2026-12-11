from contextlib import asynccontextmanager
import os
from datetime import time
from typing import Literal

from fastapi import Depends, FastAPI, Query, Request
from fastapi.exception_handlers import request_validation_exception_handler
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from sqlalchemy import select
from sqlalchemy.orm import Session

from database import Base, engine, get_db
from models import TimetableEntry
from schemas import TimetableEntryRead
from auth import router as auth_router
from tasks import router as tasks_router
from exams import router as exams_router
from courses import router as courses_router
from materials import router as materials_router
from recovery import router as recovery_router


def initialize_database() -> None:
    """Create the schema and insert demo rows into a new, empty database."""
    Base.metadata.create_all(bind=engine)

    with Session(engine) as db:
        has_entries = db.scalar(select(TimetableEntry.id).limit(1))
        if has_entries is not None:
            return

        db.add_all(
            [
                TimetableEntry(
                    course_code="CSE2001",
                    course_name="Data Structures and Algorithms",
                    slot="E2 + TE2",
                    venue="316-CB",
                    faculty="Sowjanya",
                    day="Monday",
                    start_time=time(10, 0),
                    end_time=time(11, 40),
                ),
                TimetableEntry(
                    course_code="CSE3002",
                    course_name="Artificial Intelligence",
                    slot="C2 + TC2",
                    venue="204-CB",
                    faculty="Afzal Hussain",
                    day="Monday",
                    start_time=time(12, 0),
                    end_time=time(13, 40),
                ),
            ]
        )
        db.commit()


@asynccontextmanager
async def lifespan(_: FastAPI):
    initialize_database()
    yield


app = FastAPI(
    title="CampusOS API",
    description="Backend API for the CampusOS student app.",
    version="0.2.0",
    lifespan=lifespan,
)
app.include_router(auth_router)
app.include_router(tasks_router)
app.include_router(exams_router)
app.include_router(courses_router)
app.include_router(materials_router)
app.include_router(recovery_router)


@app.exception_handler(RequestValidationError)
async def handle_validation_error(request: Request, error: RequestValidationError):
    if request.url.path.startswith("/api/auth/"):
        # Invalid input can contain passwords or the entire submitted body.
        return JSONResponse(status_code=422, content={"detail": "Invalid account input"})
    return await request_validation_exception_handler(request, error)


@app.middleware("http")
async def prevent_sensitive_response_caching(request, call_next):
    response = await call_next(request)
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["Referrer-Policy"] = "no-referrer"
    if request.url.path.startswith(("/api/auth", "/api/tasks", "/api/exams", "/api/courses", "/api/materials")):
        response.headers["Cache-Control"] = "no-store"
    return response

# Explicit browser origins; native Flutter clients do not use CORS.
app.add_middleware(
    CORSMiddleware,
    allow_origins=[origin.strip() for origin in os.getenv("CORS_ORIGINS", "http://localhost:8080,http://127.0.0.1:8080").split(",") if origin.strip()],
    allow_credentials=False,
    allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE"],
    allow_headers=["Authorization", "Content-Type"],
    expose_headers=["Retry-After"],
)


@app.get("/")
def root() -> dict[str, str]:
    return {"message": "Welcome to the CampusOS API", "docs": "/docs"}


@app.get("/health")
def health_check() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/api/timetable", response_model=list[TimetableEntryRead])
def get_timetable(
    day: Literal[
        "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"
    ] = Query(description="Day of the week"),
    db: Session = Depends(get_db),
) -> list[TimetableEntry]:
    """Return timetable entries for the requested day from the database."""
    statement = (
        select(TimetableEntry)
        .where(TimetableEntry.day == day)
        .order_by(TimetableEntry.start_time)
    )
    return list(db.scalars(statement).all())
