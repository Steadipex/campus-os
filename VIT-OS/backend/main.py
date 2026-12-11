from contextlib import asynccontextmanager
from datetime import time
from typing import Literal

from fastapi import Depends, FastAPI, Query
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import select
from sqlalchemy.orm import Session

from database import Base, engine, get_db
from models import TimetableEntry
from schemas import TimetableEntryRead
from auth import router as auth_router
from tasks import router as tasks_router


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

# Development configuration. Restrict these origins before production deployment.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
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
