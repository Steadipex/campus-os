import logging
import os
import secrets
import smtplib
import ssl
from email.message import EmailMessage
from time import time

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Request
from pydantic import BaseModel, EmailStr, Field
from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from auth import _passwords, token_hash
from database import SessionLocal, get_db
from login_throttle import reserve_attempt
from models import PasswordReset, User, UserSession

router = APIRouter(prefix="/api/auth", tags=["authentication"])
logger = logging.getLogger(__name__)


class RecoveryRequest(BaseModel):
    email: EmailStr


class RecoveryConfirm(BaseModel):
    code: str = Field(pattern=r"^[A-Za-z0-9_-]{43}$")
    new_password: str = Field(min_length=12, max_length=128)


def send_recovery_email(host: str, sender: str, recipient: str, code: str) -> None:
    message = EmailMessage()
    message["Subject"] = "CampusOS password reset"
    message["From"] = sender
    message["To"] = recipient
    message.set_content(
        f"Paste this code into CampusOS to reset your password:\n\n{code}\n\n"
        "It expires in 15 minutes. If you did not request a reset, ignore this email."
    )
    with smtplib.SMTP_SSL(host, int(os.getenv("SMTP_PORT", "465")), timeout=10,
                         context=ssl.create_default_context()) as smtp:
        username = os.getenv("SMTP_USERNAME")
        if username:
            smtp.login(username, os.environ["SMTP_PASSWORD"])
        smtp.send_message(message)


def issue_recovery(email: str, host: str, sender: str) -> None:
    try:
        with SessionLocal() as db:
            user_id = db.scalar(select(User.id).where(User.email == email).with_for_update())
            if user_id is None:
                return
            code = secrets.token_urlsafe(32)
            db.execute(delete(PasswordReset).where(
                PasswordReset.user_id == user_id, PasswordReset.expires_at <= int(time())
            ))
            db.add(PasswordReset(token_hash=token_hash(code), user_id=user_id,
                                 expires_at=int(time()) + 900))
            db.commit()
        send_recovery_email(host, sender, email, code)
    except Exception:
        # SMTP exceptions can contain recipient addresses or other sensitive data.
        logger.error("Could not process password recovery email")


@router.post("/recovery/request", status_code=202)
def request_recovery(
    data: RecoveryRequest, request: Request, background: BackgroundTasks,
    db: Session = Depends(get_db),
):
    host, sender = os.getenv("SMTP_HOST"), os.getenv("SMTP_FROM")
    if not host or not sender:
        raise HTTPException(503, "Email recovery is unavailable")
    client = request.client.host if request.client else "unknown"
    email = data.email.lower()
    reserve_attempt(db, f"recovery-request:{client}")
    reserve_attempt(db, f"recovery-address:{email}")
    background.add_task(issue_recovery, email, host, sender)
    return {"detail": "If the account exists, a recovery code will be sent."}


@router.post("/recovery/confirm", status_code=204)
def confirm_recovery(
    data: RecoveryConfirm, request: Request, db: Session = Depends(get_db)
) -> None:
    client = request.client.host if request.client else "unknown"
    reserve_attempt(db, f"recovery-confirm:{client}")
    digest = token_hash(data.code)
    user_id = db.scalar(select(PasswordReset.user_id).where(PasswordReset.token_hash == digest))
    if user_id is None:
        raise HTTPException(400, "Invalid or expired recovery code")
    user = db.scalar(select(User).where(User.id == user_id).with_for_update())
    consumed = db.scalar(delete(PasswordReset).where(
        PasswordReset.token_hash == digest, PasswordReset.expires_at > int(time())
    ).returning(PasswordReset.user_id))
    if user is None or consumed is None:
        raise HTTPException(400, "Invalid or expired recovery code")
    user.password_hash = _passwords.hash(data.new_password)
    db.execute(delete(PasswordReset).where(PasswordReset.user_id == user_id))
    db.execute(delete(UserSession).where(UserSession.user_id == user_id))
    db.commit()
