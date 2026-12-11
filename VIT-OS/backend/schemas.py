from datetime import date, time

from pydantic import BaseModel, ConfigDict, EmailStr, Field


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


class Registration(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    email: EmailStr
    password: str = Field(min_length=12, max_length=128)


class Login(BaseModel):
    email: EmailStr
    password: str = Field(max_length=128)


class PasswordChange(BaseModel):
    current_password: str = Field(min_length=1, max_length=128)
    new_password: str = Field(min_length=12, max_length=128)


class UserRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    name: str
    email: EmailStr


class UserUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    name: str = Field(min_length=1, max_length=120)


class SessionRead(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserRead


class TaskCreate(BaseModel):
    title: str = Field(min_length=1, max_length=200)
    due_date: date | None = None


class TaskUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    completed: bool | None = None
    title: str | None = Field(default=None, min_length=1, max_length=200)
    due_date: date | None = None


class TaskRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    title: str
    completed: bool
    due_date: date | None


class ExamCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    title: str = Field(min_length=1, max_length=200)
    exam_date: date
    venue: str = Field(default="", max_length=100)


class ExamRead(ExamCreate):
    model_config = ConfigDict(from_attributes=True)
    id: int
