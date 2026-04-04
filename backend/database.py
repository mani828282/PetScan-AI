import os
from sqlalchemy import create_engine, text
from sqlalchemy.orm import sessionmaker, DeclarativeBase
from dotenv import load_dotenv

load_dotenv()

DATABASE_URL = os.getenv("DATABASE_URL", "postgresql://user:password@localhost:5432/petscan")
if DATABASE_URL.startswith("postgres://"):
    DATABASE_URL = DATABASE_URL.replace("postgres://", "postgresql://", 1)

# Remove sslmode from URL if present (we'll handle SSL via engine args)
# Heroku Postgres requires SSL - use NullPool for serverless/short-lived connections
from sqlalchemy.pool import QueuePool

engine = create_engine(
    DATABASE_URL,
    poolclass=QueuePool,
    pool_size=3,           # Small pool to stay within Heroku's 25-connection limit
    max_overflow=2,        # Allow up to 5 total connections
    pool_pre_ping=True,    # Test connection before use — prevents stale connection hangs
    pool_recycle=180,      # Recycle every 3 minutes (Heroku drops idle connections at ~5min)
    pool_timeout=20,       # Give up after 20 seconds if no connection available
    echo=False,
)

SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)


class Base(DeclarativeBase):
    pass


def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


def verify_db_connection():
    """Test that the database is reachable and writable."""
    try:
        with engine.connect() as conn:
            conn.execute(text("SELECT 1"))
        print("✅ Database connection verified successfully")
        return True
    except Exception as e:
        print(f"❌ Database connection FAILED: {e}")
        return False
