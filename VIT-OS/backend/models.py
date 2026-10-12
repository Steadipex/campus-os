from datetime import time

from sqlalchemy import String, Time
from sqlalchemy.orm import Mapped, mapped_column

from database import Base


class TimetableEntry(Base):
    __tablename__ = "timetable_entries"

    id: Mapped[int] = mapped_column(primary_key=True, index=True)
    course_code: Mapped[str] = mapped_column(String(20), index=True)
    course_name: Mapped[str] = mapped_column(String(200))
    slot: Mapped[str] = mapped_column(String(50))
    venue: Mapped[str] = mapped_column(String(100))
    faculty: Mapped[str] = mapped_column(String(150))
    day: Mapped[str] = mapped_column(String(12), index=True)
    start_time: Mapped[time] = mapped_column(Time)
    end_time: Mapped[object] = mapped_column(Time)
