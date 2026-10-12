from datetime import time

from pydantic import BaseModel, ConfigDict


class TimetableEntryRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    course_code: str
    course_name: str
    slot: str
    venue: str
    faculty: str
    day: str
    start_time: time
    end_time: time
