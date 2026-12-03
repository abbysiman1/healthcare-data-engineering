from sqlalchemy import create_engine, text
from pathlib import Path

PROJECT_DIR = Path(__file__).resolve().parent.parent
DATABASE_PATH = PROJECT_DIR / "data" / "processed" / "healthcare.db"

engine = create_engine(f"sqlite:///{DATABASE_PATH}")

with engine.connect() as connection:

    patients = connection.execute(
        text("SELECT COUNT(*) FROM patients")
    ).scalar()

    encounters = connection.execute(
        text("SELECT COUNT(*) FROM encounters")
    ).scalar()

    print("PATIENT RECORDS:", patients)
    print("ENCOUNTER RECORDS:", encounters)