import os
import unittest
from unittest.mock import patch

os.environ["DATABASE_URL"] = "sqlite://"

from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from database import Base, get_db
from main import app
from login_throttle import LIMIT
from models import TimetableEntry, User, UserSession
from datetime import datetime, time, timedelta, timezone
from sqlalchemy import select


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
        response = self.client.get('/health')
        self.assertEqual(response.json(), {'status': 'ok'})
        self.assertEqual(response.headers['x-content-type-options'], 'nosniff')
        self.assertEqual(response.headers['referrer-policy'], 'no-referrer')

    def test_recovery_codes_are_private_expiring_and_single_use(self):
        email = 'recovery@example.com'
        old_password = 'original test password'
        credentials = {'email': email, 'password': old_password}
        self.assertEqual(self.client.post('/api/auth/register', json={**credentials, 'name': 'Student'}).status_code, 201)
        token = self.client.post('/api/auth/login', json=credentials).json()['access_token']
        self.assertEqual(self.client.post('/api/auth/recovery/request', json={'email': email}).status_code, 503)
        with patch.dict(os.environ, {'SMTP_HOST': 'smtp.example.com', 'SMTP_FROM': 'campus@example.com'}), \
             patch('recovery.SessionLocal', self.sessions), \
             patch('recovery.send_recovery_email') as send, \
             patch('recovery.time', return_value=10000):
            response = self.client.post('/api/auth/recovery/request', json={'email': email})
            unknown = self.client.post('/api/auth/recovery/request', json={'email': 'unknown@example.com'})
            self.assertEqual(response.status_code, 202)
            self.assertEqual(response.json(), unknown.json())
            send.assert_called_once()
            code = send.call_args.args[-1]
            self.assertNotIn(code, response.text)
            payload = {'code': code, 'new_password': 'a different test password'}
            with patch('recovery.time', return_value=10901):
                self.assertEqual(self.client.post('/api/auth/recovery/confirm', json=payload).status_code, 400)
            self.assertEqual(self.client.post('/api/auth/recovery/confirm', json=payload).status_code, 204)
            self.assertEqual(self.client.post('/api/auth/recovery/confirm', json=payload).status_code, 400)
        self.assertEqual(self.client.get('/api/auth/me', headers={'Authorization': f'Bearer {token}'}).status_code, 401)
        self.assertEqual(self.client.post('/api/auth/login', json=credentials).status_code, 401)
        self.assertEqual(self.client.post('/api/auth/login', json={'email': email, 'password': payload['new_password']}).status_code, 200)

    def test_study_materials_are_private_and_size_limited(self):
        def sign_in(email):
            data = {'email': email, 'password': 'test password for materials'}
            self.assertEqual(self.client.post('/api/auth/register', json={**data, 'name': 'Student'}).status_code, 201)
            token = self.client.post('/api/auth/login', json=data).json()['access_token']
            return {'Authorization': f'Bearer {token}', 'Content-Type': 'application/pdf'}

        owner = sign_in('reader@example.com')
        other = sign_in('other@example.com')
        params = {'title': 'Lecture notes.pdf'}
        pdf = b'%PDF-1.7\nfixture\n%%EOF'
        self.assertEqual(self.client.post('/api/materials', params=params, headers=owner, content=b'fake').status_code, 415)
        self.assertEqual(self.client.post('/api/materials', params=params, headers=owner, content=pdf + bytes(5 * 1024 * 1024)).status_code, 413)
        created = self.client.post('/api/materials', params=params, headers=owner, content=pdf)
        self.assertEqual(created.status_code, 201)
        self.assertEqual(self.client.get('/api/materials', headers=owner).json(), [created.json()])
        self.assertEqual(self.client.get('/api/materials', headers=other).json(), [])
        path = f"/api/materials/{created.json()['id']}"
        self.assertEqual(self.client.get(f'{path}/pdf').status_code, 401)
        self.assertEqual(self.client.get(f'{path}/pdf', headers=other).status_code, 404)
        self.assertEqual(self.client.delete(path, headers=other).status_code, 404)
        downloaded = self.client.get(f'{path}/pdf', headers=owner)
        self.assertEqual(downloaded.content, pdf)
        self.assertEqual(downloaded.headers['content-type'], 'application/pdf')
        self.assertEqual(downloaded.headers['cache-control'], 'no-store')
        self.assertEqual(self.client.delete(path, headers=owner).status_code, 204)
        self.assertEqual(self.client.get(f'{path}/pdf', headers=owner).status_code, 404)

    def test_auth_validation_does_not_echo_credentials(self):
        password = 'sensitive example password'
        response = self.client.post('/api/auth/login', json={
            'email': 'invalid-email', 'password': password,
        })
        self.assertEqual(response.status_code, 422)
        self.assertEqual(response.json(), {'detail': 'Invalid account input'})
        response = self.client.post('/api/auth/change-password', json={
            'current_password': password, 'new_password': 'too short',
        })
        self.assertNotIn(password, response.text)

    def test_course_management_is_private(self):
        def sign_in(email):
            data = {'email': email, 'password': 'test password for courses'}
            self.assertEqual(self.client.post('/api/auth/register', json={**data, 'name': 'Student'}).status_code, 201)
            token = self.client.post('/api/auth/login', json=data).json()['access_token']
            return {'Authorization': f'Bearer {token}'}

        owner = sign_in('owner@example.com')
        other = sign_in('other@example.com')
        payload = {'code': ' MTH101 ', 'name': 'Calculus'}
        created = self.client.post('/api/courses', headers=owner, json=payload)
        self.assertEqual(created.status_code, 201)
        self.assertEqual(created.json()['code'], 'MTH101')
        self.assertEqual(created.headers['cache-control'], 'no-store')
        path = f"/api/courses/{created.json()['id']}"
        self.assertEqual(created.json()['held'], 0)
        self.assertEqual(self.client.put(f'{path}/attendance', headers=other, json={'attended': 8, 'held': 10}).status_code, 404)
        self.assertEqual(self.client.put(f'{path}/attendance', headers=owner, json={'attended': 11, 'held': 10}).status_code, 422)
        self.assertEqual(self.client.put(f'{path}/attendance', headers=owner, json={'attended': 8, 'held': 10}).status_code, 200)
        self.assertEqual(self.client.get('/api/courses').status_code, 401)
        self.assertEqual(self.client.get('/api/courses', headers=other).json(), [])
        self.assertEqual(self.client.put(path, headers=other, json=payload).status_code, 404)
        self.assertEqual(self.client.delete(path, headers=other).status_code, 404)
        self.assertEqual(self.client.put(path, headers=owner, json={**payload, 'owner_id': 2}).status_code, 422)
        self.assertEqual(self.client.put(path, headers=owner, json={**payload, 'name': 'Advanced Calculus'}).status_code, 200)
        self.assertEqual(self.client.get('/api/courses', headers=owner).json()[0]['name'], 'Advanced Calculus')
        self.assertEqual(self.client.get('/api/courses', headers=owner).json()[0]['attended'], 8)
        self.assertEqual(self.client.delete(path, headers=owner).status_code, 204)
        self.assertEqual(self.client.get('/api/courses', headers=owner).json(), [])

    def test_login_throttle_rejects_before_verification_and_resets(self):
        credentials = {'email': 'student@example.com', 'password': 'a strong test password'}
        self.assertEqual(self.client.post('/api/auth/register', json={**credentials, 'name': 'Student'}).status_code, 201)
        with patch('login_throttle.time', return_value=601):
            for _ in range(LIMIT):
                response = self.client.post('/api/auth/login', json={**credentials, 'password': 'wrong password'})
                self.assertEqual(response.status_code, 401)
            response = self.client.post('/api/auth/login', json=credentials, headers={'X-Forwarded-For': '203.0.113.10'})
            self.assertEqual(response.status_code, 429)
            self.assertEqual(response.headers['retry-after'], '59')
        with patch('login_throttle.time', return_value=660):
            self.assertEqual(self.client.post('/api/auth/login', json=credentials).status_code, 200)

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
        self.assertEqual(self.client.get('/api/tasks').headers['cache-control'], 'no-store')
        alice = register_and_login('alice@example.com')
        self.assertEqual(self.client.get('/api/auth/me', headers=alice).headers['cache-control'], 'no-store')
        bob = register_and_login('bob@example.com')
        self.assertEqual(self.client.get('/api/exams').status_code, 401)
        exam = self.client.post('/api/exams', headers=alice, json={'title': 'Calculus', 'exam_date': '2027-03-15', 'venue': 'Hall A'}).json()
        self.assertEqual(self.client.get('/api/exams', headers=alice).json()[0]['title'], 'Calculus')
        self.assertEqual(self.client.get('/api/exams', headers=bob).json(), [])
        self.assertEqual(self.client.delete(f"/api/exams/{exam['id']}", headers=bob).status_code, 404)
        self.assertEqual(self.client.put(f"/api/exams/{exam['id']}", headers=bob, json={'title': 'Other', 'exam_date': '2027-03-16'}).status_code, 404)
        updated_exam = self.client.put(f"/api/exams/{exam['id']}", headers=alice, json={'title': 'Calculus revised', 'exam_date': '2027-03-16', 'venue': 'Hall B'})
        self.assertEqual(updated_exam.json()['exam_date'], '2027-03-16')
        self.assertEqual(self.client.put(f"/api/exams/{exam['id']}", headers=alice, json={'title': ' ', 'exam_date': '2027-03-16'}).status_code, 422)
        self.assertEqual(self.client.post('/api/exams', headers=alice, json={'title': 'Invalid', 'exam_date': 'bad'}).status_code, 422)
        self.assertEqual(self.client.get('/api/exams', headers=alice).headers['cache-control'], 'no-store')
        self.assertEqual(self.client.delete(f"/api/exams/{exam['id']}", headers=alice).status_code, 204)
        self.assertEqual(self.client.patch('/api/auth/me', headers=alice, json={'name': '  Alice  '}).json()['name'], 'Alice')
        self.assertEqual(self.client.get('/api/auth/me', headers=bob).json()['name'], 'Student')
        self.assertEqual(self.client.patch('/api/auth/me', headers=alice, json={'name': '  '}).status_code, 422)
        self.assertEqual(self.client.patch('/api/auth/me', headers=alice, json={'name': 'Alice', 'email': 'other@example.com'}).status_code, 422)
        self.assertEqual(self.client.patch('/api/auth/me', json={'name': 'Alice'}).status_code, 401)
        with self.sessions() as db:
            user = db.scalar(select(User).where(User.email == 'alice@example.com'))
            self.assertNotEqual(user.password_hash, 'a strong test password')
            session = db.scalar(select(UserSession).where(UserSession.user_id == user.id))
            self.assertNotEqual(session.token_hash, alice['Authorization'].removeprefix('Bearer '))
        self.assertEqual(self.client.post('/api/auth/login', json={'email': 'alice@example.com', 'password': 'incorrect'}).status_code, 401)
        created = self.client.post('/api/tasks', headers=alice, json={'title': 'Study', 'due_date': '2027-03-15'}).json()
        self.assertEqual(created['due_date'], '2027-03-15')
        self.assertEqual(self.client.get('/api/tasks', headers=alice).json()[0]['due_date'], '2027-03-15')
        self.assertEqual(self.client.post('/api/tasks', headers=alice, json={'title': 'Bad date', 'due_date': 'not-a-date'}).status_code, 422)
        self.assertEqual(self.client.get('/api/tasks', headers=bob).json(), [])
        self.assertEqual(self.client.patch(f"/api/tasks/{created['id']}", headers=bob, json={'completed': True}).status_code, 404)
        self.assertEqual(self.client.patch(f"/api/tasks/{created['id']}", headers=bob, json={'title': 'Hijacked'}).status_code, 404)
        self.assertEqual(self.client.patch(f"/api/tasks/{created['id']}", headers=alice, json={'title': '   '}).status_code, 422)
        self.assertEqual(self.client.patch(f"/api/tasks/{created['id']}", headers=alice, json={'owner_id': 42}).status_code, 422)
        updated = self.client.patch(f"/api/tasks/{created['id']}", headers=alice, json={'title': ' Revised ', 'due_date': None}).json()
        self.assertEqual(updated['title'], 'Revised')
        self.assertIsNone(updated['due_date'])
        self.assertTrue(self.client.patch(f"/api/tasks/{created['id']}", headers=alice, json={'completed': True}).json()['completed'])
        self.assertEqual(self.client.post('/api/auth/logout', headers=alice).status_code, 204)
        self.assertEqual(self.client.get('/api/tasks', headers=alice).status_code, 401)

        with self.sessions() as db:
            user = db.scalar(select(User).where(User.email == 'bob@example.com'))
            session = db.scalar(select(UserSession).where(UserSession.user_id == user.id))
            session.expires_at = datetime.now(timezone.utc) - timedelta(seconds=1)
            db.commit()
        self.assertEqual(self.client.get('/api/tasks', headers=bob).status_code, 401)

    def test_password_change_revokes_all_sessions(self):
        credentials = {'email': 'student@example.com', 'password': 'original password 123'}
        self.assertEqual(self.client.post('/api/auth/register', json={**credentials, 'name': 'Student'}).status_code, 201)
        first = self.client.post('/api/auth/login', json=credentials).json()['access_token']
        second = self.client.post('/api/auth/login', json=credentials).json()['access_token']
        headers = {'Authorization': f'Bearer {first}'}
        self.assertEqual(self.client.post('/api/auth/change-password', headers=headers, json={'current_password': 'incorrect', 'new_password': 'new secure password'}).status_code, 401)
        self.assertEqual(self.client.get('/api/auth/me', headers=headers).status_code, 200)
        self.assertEqual(self.client.post('/api/auth/change-password', headers=headers, json={'current_password': credentials['password'], 'new_password': 'new secure password'}).status_code, 204)
        for token in (first, second):
            self.assertEqual(self.client.get('/api/auth/me', headers={'Authorization': f'Bearer {token}'}).status_code, 401)
        self.assertEqual(self.client.post('/api/auth/login', json=credentials).status_code, 401)
        self.assertEqual(self.client.post('/api/auth/login', json={'email': credentials['email'], 'password': 'new secure password'}).status_code, 200)

    def test_logout_all_only_revokes_current_users_sessions(self):
        def login(email):
            credentials = {'email': email, 'password': 'a strong test password'}
            self.client.post('/api/auth/register', json={**credentials, 'name': 'Student'})
            return self.client.post('/api/auth/login', json=credentials).json()['access_token']
        alice = login('alice@example.com')
        bob = login('bob@example.com')
        alice_second = self.client.post('/api/auth/login', json={'email': 'alice@example.com', 'password': 'a strong test password'}).json()['access_token']
        self.assertEqual(self.client.post('/api/auth/logout-all', headers={'Authorization': f'Bearer {alice}'}).status_code, 204)
        for token in (alice, alice_second):
            self.assertEqual(self.client.get('/api/auth/me', headers={'Authorization': f'Bearer {token}'}).status_code, 401)
        self.assertEqual(self.client.get('/api/auth/me', headers={'Authorization': f'Bearer {bob}'}).status_code, 200)


if __name__ == '__main__':
    unittest.main()
