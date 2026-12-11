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

    def test_authentication_and_task_isolation(self):
        def register_and_login(email):
            credentials = {'email': email, 'password': 'a strong test password'}
            self.assertEqual(self.client.post('/api/auth/register', json={**credentials, 'name': 'Student'}).status_code, 201)
            response = self.client.post('/api/auth/login', json=credentials)
            self.assertEqual(response.status_code, 200)
            return {'Authorization': 'Bearer ' + response.json()['access_token']}

        self.assertEqual(self.client.get('/api/tasks').status_code, 401)
        alice = register_and_login('alice@example.com')
        bob = register_and_login('bob@example.com')
        self.assertEqual(self.client.post('/api/auth/login', json={'email': 'alice@example.com', 'password': 'incorrect'}).status_code, 401)
        created = self.client.post('/api/tasks', headers=alice, json={'title': 'Study'}).json()
        self.assertEqual(self.client.get('/api/tasks', headers=bob).json(), [])
        self.assertEqual(self.client.patch(f"/api/tasks/{created['id']}", headers=bob, json={'completed': True}).status_code, 404)
        self.assertTrue(self.client.patch(f"/api/tasks/{created['id']}", headers=alice, json={'completed': True}).json()['completed'])
        self.assertEqual(self.client.post('/api/auth/logout', headers=alice).status_code, 204)
        self.assertEqual(self.client.get('/api/tasks', headers=alice).status_code, 401)


if __name__ == '__main__':
    unittest.main()
