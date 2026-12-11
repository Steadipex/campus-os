import hashlib
import secrets
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pwdlib import PasswordHash
from sqlalchemy import delete, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from database import get_db
from login_throttle import reserve_attempt
from models import PasswordReset, User, UserSession
from schemas import Login, PasswordChange, Registration, SessionRead, UserRead, UserUpdate

router = APIRouter(prefix="/api/auth", tags=["authentication"])
_passwords = PasswordHash.recommended()
_bearer = HTTPBearer(auto_error=False)
_dummy_hash = _passwords.hash("not-a-real-user-password")


def token_hash(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()


def current_session(credentials: HTTPAuthorizationCredentials | None = Depends(_bearer), db: Session = Depends(get_db)) -> UserSession:
    if credentials is None:
        raise HTTPException(status_code=401, detail="Authentication required", headers={"WWW-Authenticate": "Bearer"})
    session = db.scalar(select(UserSession).where(UserSession.token_hash == token_hash(credentials.credentials)))
    expires = session.expires_at if session else None
    if expires is not None and expires.tzinfo is None:
        expires = expires.replace(tzinfo=timezone.utc)
    if session is None or expires <= datetime.now(timezone.utc):
        raise HTTPException(status_code=401, detail="Invalid or expired session", headers={"WWW-Authenticate": "Bearer"})
    return session


@router.post("/register", response_model=UserRead, status_code=status.HTTP_201_CREATED)
def register(data: Registration, db: Session = Depends(get_db)) -> User:
    name = data.name.strip()
    if not name:
        raise HTTPException(status_code=422, detail="Name cannot be blank")
    user = User(name=name, email=data.email.lower(), password_hash=_passwords.hash(data.password))
    db.add(user)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="Account already exists")
    db.refresh(user)
    return user


@router.post("/login", response_model=SessionRead)
def login(data: Login, request: Request, db: Session = Depends(get_db)) -> SessionRead:
    reserve_attempt(db, request.client.host if request.client else "unknown")
    user = db.scalar(select(User).where(User.email == data.email.lower()))
    valid = _passwords.verify(data.password, user.password_hash if user else _dummy_hash)
    if user is None or not valid:
        raise HTTPException(status_code=401, detail="Invalid email or password")
    verified_hash = user.password_hash
    user = db.scalar(select(User).where(User.id == user.id).with_for_update().execution_options(populate_existing=True))
    if user is None or user.password_hash != verified_hash:
        raise HTTPException(status_code=401, detail="Invalid email or password")
    token = secrets.token_urlsafe(32)
    db.add(UserSession(user_id=user.id, token_hash=token_hash(token), expires_at=datetime.now(timezone.utc) + timedelta(days=7)))
    db.commit()
    return SessionRead(access_token=token, user=UserRead.model_validate(user))


@router.get("/me", response_model=UserRead)
def me(session: UserSession = Depends(current_session), db: Session = Depends(get_db)) -> User:
    return db.get(User, session.user_id)


@router.patch("/me", response_model=UserRead)
def update_me(data: UserUpdate, session: UserSession = Depends(current_session), db: Session = Depends(get_db)) -> User:
    name = data.name.strip()
    if not name:
        raise HTTPException(status_code=422, detail="Name cannot be blank")
    user = db.get(User, session.user_id)
    user.name = name
    db.commit()
    db.refresh(user)
    return user


@router.post("/logout", status_code=204)
def logout(session: UserSession = Depends(current_session), db: Session = Depends(get_db)) -> None:
    db.delete(session)
    db.commit()


@router.post("/change-password", status_code=204)
def change_password(data: PasswordChange, session: UserSession = Depends(current_session), db: Session = Depends(get_db)) -> None:
    user = db.scalar(select(User).where(User.id == session.user_id).with_for_update())
    if user is None or not _passwords.verify(data.current_password, user.password_hash):
        raise HTTPException(status_code=401, detail="Invalid current password")
    user.password_hash = _passwords.hash(data.new_password)
    db.execute(delete(PasswordReset).where(PasswordReset.user_id == user.id))
    db.execute(delete(UserSession).where(UserSession.user_id == user.id))
    db.commit()


@router.post("/logout-all", status_code=204)
def logout_all(session: UserSession = Depends(current_session), db: Session = Depends(get_db)) -> None:
    db.execute(delete(UserSession).where(UserSession.user_id == session.user_id))
    db.commit()
