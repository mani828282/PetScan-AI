import os
from sqlalchemy import create_engine, inspect
from dotenv import load_dotenv

load_dotenv()

DATABASE_URL = os.getenv("DATABASE_URL")
if not DATABASE_URL:
    print("DATABASE_URL not found in .env")
    exit(1)

engine = create_engine(DATABASE_URL)
inspector = inspect(engine)

print("Tables in database:", inspector.get_table_names())

columns = inspector.get_columns('pets')
print("\nColumns in 'pets' table:")
for col in columns:
    print(f"- {col['name']} ({col['type']})")
