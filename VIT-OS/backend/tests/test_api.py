import os
import unittest

os.environ["DATABASE_URL"] = "sqlite://"

from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from database import Base, get_db
from main import app
from models import TimetableEntry
from datetime import time


class ApiTest(unittest.TestCase):
    def setUp(self):
        self.engine = create_engine(
            "sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool
        )
        Base.metadata.create_all(self.engine)
        self.sessions = sessionmaker(bind=self.engine)
        with self.sessions() as db:
            db.add(TimetableEntry(course_code="TEST", course_name="Testing", slot="A1", venue="101", faculty="Demo", day="Monday", start_time=time(9), end_time=time(10)))
            db.commit()

        def override_db():
            with self.sessions() as db:
                yield db

        app.dependency_overrides[get_db] = override_db
        self.client = TestClient(app)

    def tearDown(self):
        self.client.close()
        app.dependency_overrides.clear()
        self.engine.dispose()

    def test_health(self):
        self.assertEqual(self.client.get('/health').json(), {'status': 'ok'})

    def test_timetable_filters_and_validates_day(self):
        self.assertEqual(self.client.get('/api/timetable', params={'day': 'Monday'}).json()[0]['course_code'], 'TEST')
        self.assertEqual(self.client.get('/api/timetable', params={'day': 'Tuesday'}).json(), [])
        self.assertEqual(self.client.get('/api/timetable', params={'day': 'Invalid'}).status_code, 422)


if __name__ == '__main__':
    unittest.main()
