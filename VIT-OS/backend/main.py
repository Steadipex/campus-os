from datetime import time
from typing import Literal

from fastapi import FastAPI, Query
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

app = FastAPI(
    title="CampusOS API",
    description="Backend API for the CampusOS student app.",
    version="0.1.0",
)

# Development configuration. Restrict these origins before production deployment.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


class TimetableEntry(BaseModel):
    course_code: str
    course_name: str
    slot: str
    venue: str
    faculty: str
    day: str
    start_time: time
    end_time: time


# Temporary sample data. PostgreSQL will replace this in the next backend step.
SAMPLE_TIMETABLE = [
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


@app.get("/")
def root() -> dict[str, str]:
    return {"message": "Welcome to the CampusOS API", "docs": "/docs"}


@app.get("/health")
def health_check() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/api/timetable", response_model=list[TimetableEntry])
def get_timetable(
    day: Literal[
        "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"
    ] = Query(description="Day of the week"),
) -> list[TimetableEntry]:
    """Return timetable entries for the requested day."""
    return [entry for entry in SAMPLE_TIMETABLE if entry.day == day]
