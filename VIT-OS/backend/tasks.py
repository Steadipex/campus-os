from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from auth import current_session
from database import get_db
from models import Task, UserSession
from schemas import TaskCreate, TaskRead, TaskUpdate

router = APIRouter(prefix="/api/tasks", tags=["tasks"])


@router.get("", response_model=list[TaskRead])
def list_tasks(session: UserSession = Depends(current_session), db: Session = Depends(get_db)) -> list[Task]:
    return list(db.scalars(select(Task).where(Task.owner_id == session.user_id).order_by(Task.id.desc())).all())


@router.post("", response_model=TaskRead, status_code=status.HTTP_201_CREATED)
def create_task(data: TaskCreate, session: UserSession = Depends(current_session), db: Session = Depends(get_db)) -> Task:
    title = data.title.strip()
    if not title:
        raise HTTPException(status_code=422, detail="Title cannot be blank")
    task = Task(owner_id=session.user_id, title=title, completed=False, due_date=data.due_date)
    db.add(task)
    db.commit()
    db.refresh(task)
    return task


def owned_task(task_id: int, session: UserSession, db: Session) -> Task:
    task = db.scalar(select(Task).where(Task.id == task_id, Task.owner_id == session.user_id))
    if task is None:
        raise HTTPException(status_code=404, detail="Task not found")
    return task


@router.patch("/{task_id}", response_model=TaskRead)
def update_task(task_id: int, data: TaskUpdate, session: UserSession = Depends(current_session), db: Session = Depends(get_db)) -> Task:
    task = owned_task(task_id, session, db)
    changes = data.model_dump(exclude_unset=True)
    if not changes:
        raise HTTPException(status_code=422, detail="No changes provided")
    if "title" in changes:
        title = changes["title"]
        if title is None or not title.strip():
            raise HTTPException(status_code=422, detail="Title cannot be blank")
        task.title = title.strip()
    if "completed" in changes:
        if changes["completed"] is None:
            raise HTTPException(status_code=422, detail="Completion cannot be null")
        task.completed = changes["completed"]
    if "due_date" in changes:
        task.due_date = changes["due_date"]
    db.commit()
    db.refresh(task)
    return task


@router.delete("/{task_id}", status_code=204)
def delete_task(task_id: int, session: UserSession = Depends(current_session), db: Session = Depends(get_db)) -> None:
    db.delete(owned_task(task_id, session, db))
    db.commit()
