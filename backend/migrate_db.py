import os
from sqlalchemy import create_engine, text
from dotenv import load_dotenv

load_dotenv()

DATABASE_URL = os.getenv("DATABASE_URL")
if not DATABASE_URL:
    print("DATABASE_URL not found in .env")
    exit(1)

engine = create_engine(DATABASE_URL)

with engine.connect() as conn:
    print("Adding 'owner_id' column to 'pets' table...")
    try:
        conn.execute(text("ALTER TABLE pets ADD COLUMN owner_id VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE;"))
        conn.commit()
        print("Migration successful! ✅")
    except Exception as e:
        print(f"Migration failed: {e}")
