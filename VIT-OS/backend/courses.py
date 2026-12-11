from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field, StringConstraints, model_validator
from sqlalchemy import select
from sqlalchemy.orm import Session
from typing import Annotated

from auth import current_session
from database import get_db
from models import Course, UserSession

router = APIRouter(prefix="/api/courses", tags=["courses"])


class CourseWrite(BaseModel):
    model_config = ConfigDict(extra="forbid")
    code: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=20)]
    name: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=200)]
    faculty: Annotated[str, StringConstraints(strip_whitespace=True, max_length=150)] = ""


class CourseRead(CourseWrite):
    model_config = ConfigDict(from_attributes=True)
    id: int
    attended: int
    held: int


class AttendanceWrite(BaseModel):
    model_config = ConfigDict(extra="forbid")
    attended: int = Field(ge=0, le=10000, strict=True)
    held: int = Field(ge=0, le=10000, strict=True)

    @model_validator(mode="after")
    def check_totals(self):
        if self.attended > self.held:
            raise ValueError("Classes attended cannot exceed classes held")
        return self


@router.get("", response_model=list[CourseRead])
def list_courses(
    account: UserSession = Depends(current_session), db: Session = Depends(get_db)
):
    query = select(Course).where(Course.owner_id == account.user_id)
    return db.scalars(query.order_by(Course.code, Course.id)).all()


@router.post("", response_model=CourseRead, status_code=201)
def create_course(
    data: CourseWrite, account: UserSession = Depends(current_session),
    db: Session = Depends(get_db),
):
    course = Course(owner_id=account.user_id, **data.model_dump())
    db.add(course)
    db.commit()
    db.refresh(course)
    return course


def owned_course(db: Session, course_id: int, owner_id: int) -> Course:
    course = db.scalar(
        select(Course).where(Course.id == course_id, Course.owner_id == owner_id)
    )
    if course is None:
        raise HTTPException(status_code=404, detail="Course not found")
    return course


@router.put("/{course_id}", response_model=CourseRead)
def update_course(
    course_id: int, data: CourseWrite, account: UserSession = Depends(current_session),
    db: Session = Depends(get_db),
):
    course = owned_course(db, course_id, account.user_id)
    course.code = data.code
    course.name = data.name
    course.faculty = data.faculty
    db.commit()
    db.refresh(course)
    return course


@router.delete("/{course_id}", status_code=204)
def delete_course(
    course_id: int, account: UserSession = Depends(current_session),
    db: Session = Depends(get_db),
) -> None:
    db.delete(owned_course(db, course_id, account.user_id))
    db.commit()


@router.put("/{course_id}/attendance", response_model=CourseRead)
def update_attendance(
    course_id: int, data: AttendanceWrite,
    account: UserSession = Depends(current_session), db: Session = Depends(get_db),
):
    course = owned_course(db, course_id, account.user_id)
    course.attended = data.attended
    course.held = data.held
    db.commit()
    db.refresh(course)
    return course
