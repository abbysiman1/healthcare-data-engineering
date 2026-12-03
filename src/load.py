import pandas as pd
from pathlib import Path
from sqlalchemy import create_engine
from transform import transform_data


PROJECT_DIR = Path(__file__).resolve().parent.parent
DATABASE_DIR = PROJECT_DIR / "data" / "processed"

DATABASE_DIR.mkdir(parents=True, exist_ok=True)

DATABASE_PATH = DATABASE_DIR / "healthcare.db"


def load_data():
    """Load transformed healthcare data into SQLite."""

    patients, encounters = transform_data()

    engine = create_engine(f"sqlite:///{DATABASE_PATH}")

    # Load patient and encounter data into SQLite
    patients.to_sql(
        "patients",
        con=engine,
        if_exists="replace",
        index=False
    )

    encounters.to_sql(
        "encounters",
        con=engine,
        if_exists="replace",
        index=False
    )

    print("Patient and encounter tables loaded successfully!")
    
    print("\nDatabase connection created successfully!")


if __name__ == "__main__":
    load_data()