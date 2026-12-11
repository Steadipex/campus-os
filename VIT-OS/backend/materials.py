from fastapi import APIRouter, Depends, Header, HTTPException, Request, Response
from pydantic import BaseModel
from sqlalchemy import func, select
from sqlalchemy.orm import Session
from starlette.concurrency import run_in_threadpool

from auth import current_session
from database import get_db
from models import StudyMaterial, User, UserSession

router = APIRouter(prefix="/api/materials", tags=["study materials"])
MAX_PDF_BYTES = 5 * 1024 * 1024
MAX_DOCUMENTS = 10


class MaterialRead(BaseModel):
    id: int
    title: str


@router.get("", response_model=list[MaterialRead])
def list_materials(session: UserSession = Depends(current_session), db: Session = Depends(get_db)):
    query = select(StudyMaterial.id, StudyMaterial.title).where(
        StudyMaterial.owner_id == session.user_id
    ).order_by(StudyMaterial.id.desc())
    return [MaterialRead(id=row.id, title=row.title) for row in db.execute(query)]


def _save(db: Session, user_id: int, title: str, pdf: bytes) -> MaterialRead:
    # Serialize quota checks for each owner in PostgreSQL.
    db.execute(select(User.id).where(User.id == user_id).with_for_update())
    count = db.scalar(select(func.count()).select_from(StudyMaterial).where(
        StudyMaterial.owner_id == user_id
    ))
    if count >= MAX_DOCUMENTS:
        raise HTTPException(409, "Study library is full")
    material = StudyMaterial(owner_id=user_id, title=title, pdf=pdf)
    db.add(material)
    db.commit()
    db.refresh(material)
    return MaterialRead(id=material.id, title=material.title)


@router.post("", response_model=MaterialRead, status_code=201)
async def upload(
    request: Request, title: str,
    content_type: str = Header(default=""),
    session: UserSession = Depends(current_session), db: Session = Depends(get_db),
):
    title = title.strip()
    if not title or len(title) > 200:
        raise HTTPException(422, "Title must contain 1 to 200 characters")
    if content_type.partition(";")[0].strip().lower() != "application/pdf":
        raise HTTPException(415, "Only PDF files are accepted")
    pdf = bytearray()
    async for chunk in request.stream():
        if len(pdf) + len(chunk) > MAX_PDF_BYTES:
            raise HTTPException(413, "PDF exceeds 5 MiB")
        pdf.extend(chunk)
    if not pdf.startswith(b"%PDF-"):
        raise HTTPException(415, "File is missing a PDF header")
    return await run_in_threadpool(_save, db, session.user_id, title, bytes(pdf))


def _owned(db: Session, material_id: int, user_id: int) -> StudyMaterial:
    material = db.scalar(select(StudyMaterial).where(
        StudyMaterial.id == material_id, StudyMaterial.owner_id == user_id
    ))
    if material is None:
        raise HTTPException(404, "Study material not found")
    return material


@router.get("/{material_id}/pdf")
def read_pdf(material_id: int, session: UserSession = Depends(current_session), db: Session = Depends(get_db)):
    material = _owned(db, material_id, session.user_id)
    return Response(material.pdf, media_type="application/pdf", headers={
        "Content-Disposition": 'attachment; filename="study-material.pdf"',
    })


@router.delete("/{material_id}", status_code=204)
def delete_material(material_id: int, session: UserSession = Depends(current_session), db: Session = Depends(get_db)):
    db.delete(_owned(db, material_id, session.user_id))
    db.commit()
