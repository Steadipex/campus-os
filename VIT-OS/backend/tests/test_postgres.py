import os
import unittest
from concurrent.futures import ThreadPoolExecutor
from unittest.mock import patch
from uuid import uuid4

from fastapi import HTTPException
from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from login_throttle import LIMIT, reserve_attempt


@unittest.skipUnless(os.getenv("CAMPUSOS_TEST_POSTGRES_URL"), "requires a PostgreSQL test database")
class PostgreSQLTest(unittest.TestCase):
    def test_concurrent_login_reservations_share_one_limit(self):
        engine = create_engine(os.environ["CAMPUSOS_TEST_POSTGRES_URL"])
        self.addCleanup(engine.dispose)
        client = uuid4().hex

        def reserve(_):
            with Session(engine) as db:
                try:
                    reserve_attempt(db, client)
                except HTTPException as error:
                    return error.status_code
            return 200

        with patch("login_throttle.time", return_value=601):
            with ThreadPoolExecutor(max_workers=5) as pool:
                results = list(pool.map(reserve, range(LIMIT + 4)))
        self.assertEqual(results.count(200), LIMIT)
        self.assertEqual(results.count(429), 4)
