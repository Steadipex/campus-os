from hashlib import sha256
from time import time

from fastapi import HTTPException
from sqlalchemy import case, delete, or_
from sqlalchemy.dialects.postgresql import insert as postgresql_insert
from sqlalchemy.dialects.sqlite import insert as sqlite_insert
from sqlalchemy.orm import Session

from models import LoginWindow

LIMIT = 10
WINDOW_SECONDS = 60


def reserve_attempt(db: Session, client_address: str) -> None:
    """Reserve an attempt atomically before running password verification."""
    now = int(time())
    window = now // WINDOW_SECONDS
    key = sha256(client_address.encode()).hexdigest()
    dialect = db.get_bind().dialect.name
    insert = {"postgresql": postgresql_insert, "sqlite": sqlite_insert}[dialect]
    statement = insert(LoginWindow).values(client_key=key, window=window, attempts=1)
    statement = statement.on_conflict_do_update(
        index_elements=[LoginWindow.client_key],
        set_={
            "window": window,
            "attempts": case((LoginWindow.window < window, 1), else_=LoginWindow.attempts + 1),
        },
        where=or_(
            LoginWindow.window < window,
            (LoginWindow.window == window) & (LoginWindow.attempts < LIMIT),
        ),
    ).returning(LoginWindow.attempts)
    allowed = db.scalar(statement)
    db.commit()
    if allowed is None:
        raise HTTPException(
            status_code=429,
            detail="Too many sign-in attempts. Try again shortly.",
            headers={"Retry-After": str(WINDOW_SECONDS - now % WINDOW_SECONDS)},
        )


def prune_old_windows(db: Session) -> None:
    window = int(time()) // WINDOW_SECONDS
    db.execute(delete(LoginWindow).where(LoginWindow.window < window - 1))
    db.commit()


if __name__ == "__main__":
    from database import SessionLocal

    with SessionLocal() as session:
        prune_old_windows(session)
