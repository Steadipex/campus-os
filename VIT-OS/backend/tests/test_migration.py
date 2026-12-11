import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from sqlalchemy import create_engine, inspect


class MigrationTest(unittest.TestCase):
    def test_fresh_database_upgrade(self):
        with tempfile.TemporaryDirectory() as directory:
            database = Path(directory) / "test.db"
            url = f"sqlite:///{database.as_posix()}"
            environment = {**os.environ, "DATABASE_URL": url}
            subprocess.run([sys.executable, "-m", "alembic", "upgrade", "head"], env=environment, check=True)
            engine = create_engine(url)
            try:
                self.assertTrue({"users", "user_sessions", "tasks", "timetable_entries", "exams"}.issubset(inspect(engine).get_table_names()))
                self.assertIn("due_date", {column['name'] for column in inspect(engine).get_columns('tasks')})
                self.assertIn("courses", inspect(engine).get_table_names())
                self.assertIn("login_windows", inspect(engine).get_table_names())
                self.assertIn("study_materials", inspect(engine).get_table_names())
                self.assertIn("password_resets", inspect(engine).get_table_names())
                self.assertEqual(
                    {column["name"] for column in inspect(engine).get_columns("courses")}
                    & {"attended", "held"},
                    {"attended", "held"},
                )
            finally:
                engine.dispose()
