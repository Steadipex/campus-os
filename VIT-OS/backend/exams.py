from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from auth import current_session
from database import get_db
from models import Exam, UserSession
from schemas import ExamCreate, ExamRead

router = APIRouter(prefix="/api/exams", tags=["exams"])


@router.get("", response_model=list[ExamRead])
def list_exams(session: UserSession = Depends(current_session), db: Session = Depends(get_db)) -> list[Exam]:
    return list(db.scalars(select(Exam).where(Exam.owner_id == session.user_id).order_by(Exam.exam_date, Exam.id)).all())


@router.post("", response_model=ExamRead, status_code=status.HTTP_201_CREATED)
def create_exam(data: ExamCreate, session: UserSession = Depends(current_session), db: Session = Depends(get_db)) -> Exam:
    title = data.title.strip()
    if not title:
        raise HTTPException(status_code=422, detail="Title cannot be blank")
    exam = Exam(owner_id=session.user_id, title=title, exam_date=data.exam_date, venue=data.venue.strip())
    db.add(exam)
    db.commit()
    db.refresh(exam)
    return exam


@router.delete("/{exam_id}", status_code=204)
def delete_exam(exam_id: int, session: UserSession = Depends(current_session), db: Session = Depends(get_db)) -> None:
    exam = db.scalar(select(Exam).where(Exam.id == exam_id, Exam.owner_id == session.user_id))
    if exam is None:
        raise HTTPException(status_code=404, detail="Exam not found")
    db.delete(exam)
    db.commit()


@router.put("/{exam_id}", response_model=ExamRead)
def update_exam(exam_id: int, data: ExamCreate, session: UserSession = Depends(current_session), db: Session = Depends(get_db)) -> Exam:
    exam = db.scalar(select(Exam).where(Exam.id == exam_id, Exam.owner_id == session.user_id))
    if exam is None:
        raise HTTPException(status_code=404, detail="Exam not found")
    title = data.title.strip()
    if not title:
        raise HTTPException(status_code=422, detail="Title cannot be blank")
    exam.title = title
    exam.exam_date = data.exam_date
    exam.venue = data.venue.strip()
    db.commit()
    db.refresh(exam)
    return exam
