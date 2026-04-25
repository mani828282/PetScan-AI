import os
import uuid
import shutil
from datetime import date
from typing import Optional
from fastapi import FastAPI, Depends, HTTPException, UploadFile, File, Form
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy.orm import Session
from dotenv import load_dotenv

from database import engine, get_db, Base
from models import Pet, Vaccine, ScanHistory, User
from schemas import PetCreate, PetOut, PetProfile, ScanOut, UserCreate, UserLogin, UserOut, Token, UserUpdate, PasswordChange
from vision_service import analyze_image
from auth_utils import get_password_hash, verify_password, create_access_token, decode_access_token
from fastapi.security import OAuth2PasswordBearer

from sqlalchemy import inspect, text

load_dotenv()

# --- Startup: Create tables ---
try:
    from database import verify_db_connection
    verify_db_connection()
    Base.metadata.create_all(bind=engine)
    print("✅ Database tables created/verified")
except Exception as e:
    print(f"❌ Startup DB error: {e}")

# --- Self-Healing Migration (safe, wrapped in try-except) ---
def run_migrations():
    try:
        from database import engine
        inspector = inspect(engine)

        tables = inspector.get_table_names()
        if 'users' in tables:
            user_cols = [c['name'] for c in inspector.get_columns('users')]
            with engine.begin() as conn:
                if 'full_name' not in user_cols:
                    print("DEBUG: Adding missing 'full_name' column to 'users' table...")
                    conn.execute(text("ALTER TABLE users ADD COLUMN full_name VARCHAR(100);"))
                
                # Handle password column (rename from hashed_password if it exists)
                if 'password' not in user_cols:
                    if 'hashed_password' in user_cols:
                        print("DEBUG: Renaming 'hashed_password' to 'password'...")
                        conn.execute(text("ALTER TABLE users RENAME COLUMN hashed_password TO password;"))
                    else:
                        print("DEBUG: Adding missing 'password' column to 'users' table...")
                        conn.execute(text("ALTER TABLE users ADD COLUMN password VARCHAR(255);"))

                if 'profile_photo_url' not in user_cols:
                    print("DEBUG: Adding missing 'profile_photo_url' column to 'users' table...")
                    conn.execute(text("ALTER TABLE users ADD COLUMN profile_photo_url VARCHAR(255);"))
                if 'created_at' not in user_cols:
                    print("DEBUG: Adding missing 'created_at' column to 'users' table...")
                    conn.execute(text("ALTER TABLE users ADD COLUMN created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;"))

        if 'pets' in tables:
            pet_cols = [c['name'] for c in inspector.get_columns('pets')]
            with engine.begin() as conn:
                if 'owner_id' not in pet_cols:
                    print("DEBUG: Adding missing 'owner_id' column to 'pets' table...")
                    conn.execute(text("ALTER TABLE pets ADD COLUMN owner_id VARCHAR(36) REFERENCES users(id) ON DELETE CASCADE;"))
                if 'owner_name' not in pet_cols:
                    print("DEBUG: Adding missing 'owner_name' column to 'pets' table...")
                    conn.execute(text("ALTER TABLE pets ADD COLUMN owner_name VARCHAR(100);"))
                if 'owner_email' not in pet_cols:
                    print("DEBUG: Adding missing 'owner_email' column to 'pets' table...")
                    conn.execute(text("ALTER TABLE pets ADD COLUMN owner_email VARCHAR(150);"))
                if 'created_at' not in pet_cols:
                    print("DEBUG: Adding missing 'created_at' column to 'pets' table...")
                    conn.execute(text("ALTER TABLE pets ADD COLUMN created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;"))

        print("✅ Migration check complete!")
    except Exception as e:
        print(f"⚠️ Migration warning (non-fatal): {e}")

run_migrations()

app = FastAPI(title="PetScan API", version="1.0.0")

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="login")

def get_current_user(token: str = Depends(oauth2_scheme), db: Session = Depends(get_db)):
    payload = decode_access_token(token)
    if not payload:
        raise HTTPException(status_code=401, detail="Invalid or expired token")
    email = payload.get("sub")
    user = db.query(User).filter(User.email == email).first()
    if not user:
        raise HTTPException(status_code=401, detail="User not found")
    return user

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

BASE_URL = os.getenv("PET_PROFILE_BASE_URL", "https://petscan.app/profile")
UPLOAD_DIR = "uploads"
os.makedirs(UPLOAD_DIR, exist_ok=True)


# ── Health Check ─────────────────────────────────────────────────────────────

@app.get("/")
def health_check():
    return {"status": "PetScan API is running 🐾"}

# --- Global Error Handler for Production ---
from fastapi.responses import JSONResponse
import logging

# Configure logging to see errors in terminal but not in response
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("PetScanAPI")

@app.exception_handler(Exception)
async def global_exception_handler(request, exc):
    logger.error(f"Unhandled exception: {exc}", exc_info=True)
    return JSONResponse(
        status_code=500,
        content={"detail": "An internal server error occurred. Please try again later."},
        headers={"Access-Control-Allow-Origin": "*"}
    )


@app.get("/test-db")
def test_db(db: Session = Depends(get_db)):
    """Diagnostic endpoint to test DB read and write."""
    from sqlalchemy import text
    try:
        db.execute(text("SELECT 1"))
        user_count = db.execute(text("SELECT COUNT(*) FROM users")).scalar()
        return {
            "status": "✅ Database is working",
            "user_count": user_count,
        }
    except Exception as e:
        logger.error(f"Database test error: {e}")
        return {"status": "❌ Database error", "error": "Unable to connect to the database."}


@app.get("/seed-dummy-user")
def seed_user(db: Session = Depends(get_db)):
    """Seed a dummy user for testing login."""
    from datetime import datetime
    try:
        test_email = "test@petscan.com"
        test_pass = "12345"
        
        # 1. Delete the old corrupted version if it exists
        old_user = db.query(User).filter(User.email == test_email).first()
        if old_user:
            db.delete(old_user)
            db.commit()
            print(f"🗑️ Deleted old corrupted user {test_email}")
        
        # 2. Create user cleanly with explicit timestamp
        uid = str(uuid.uuid4())
        hashed = get_password_hash(test_pass)
        new_user = User(
            id=uid,
            full_name="Test User",
            email=test_email,
            password=hashed,
            created_at=datetime.utcnow()
        )
        db.add(new_user)
        db.commit()
        return {"status": "✅ Dummy user created successfully!", "email": test_email, "pass": test_pass}
    except Exception as e:
        db.rollback()
        logger.error(f"Seed error: {e}")
        return {"status": "❌ Seed error", "error": "Operation failed."}


# ── User Authentication ──────────────────────────────────────────────────────

@app.post("/signup", response_model=Token)
def signup(user_data: UserCreate, db: Session = Depends(get_db)):
    # Check if user exists
    db_user = db.query(User).filter(User.email == user_data.email).first()
    if db_user:
        raise HTTPException(status_code=400, detail="Email already registered")
    
    # Create new user
    new_user = User(
        full_name=user_data.full_name,
        email=user_data.email,
        password=get_password_hash(user_data.password)
    )
    db.add(new_user)
    db.commit()
    db.refresh(new_user)
    
    # Generate token
    access_token = create_access_token(data={"sub": new_user.email})
    return {
        "access_token": access_token,
        "token_type": "bearer",
        "user": UserOut.model_validate(new_user)
    }

@app.post("/login", response_model=Token)
def login(login_data: UserLogin, db: Session = Depends(get_db)):
    db_user = db.query(User).filter(User.email == login_data.email).first()
    if not db_user or not verify_password(login_data.password, db_user.password):
        raise HTTPException(status_code=401, detail="Invalid email or password")
    
    access_token = create_access_token(data={"sub": db_user.email})
    return {
        "access_token": access_token,
        "token_type": "bearer",
        "user": UserOut.model_validate(db_user)
    }

@app.patch("/user/me", response_model=UserOut)
def update_profile(update_data: UserUpdate, current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    if update_data.full_name is not None:
        current_user.full_name = update_data.full_name
    db.commit()
    db.refresh(current_user)
    return current_user

@app.post("/user/me/change-password")
def change_password(data: PasswordChange, current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    if not verify_password(data.old_password, current_user.password):
        raise HTTPException(status_code=400, detail="Incorrect old password")
    
    current_user.password = get_password_hash(data.new_password)
    db.commit()
    return {"message": "Password updated successfully"}

@app.post("/user/me/avatar")
def update_avatar(photo_url: str = Form(...), current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    current_user.profile_photo_url = photo_url
    db.commit()
    return {"message": "Avatar updated", "photo_url": photo_url}


# ── Register Pet ─────────────────────────────────────────────────────────────

@app.post("/register", response_model=PetOut)
def register_pet(pet_data: PetCreate, current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    pet_id = str(uuid.uuid4())

    db_pet = Pet(
        id=pet_id,
        owner_id=current_user.id,
        name=pet_data.name,
        species=pet_data.species,
        breed=pet_data.breed,
        age=pet_data.age,
        owner_name=current_user.full_name,
        owner_email=current_user.email,
    )
    db.add(db_pet)
    db.flush()  # flush so pet_id is available for vaccines

    for v in (pet_data.vaccines or []):
        db_vaccine = Vaccine(
            pet_id=pet_id,
            vaccine_name=v.vaccine_name,
            date_administered=v.date_administered,
            next_due_date=v.next_due_date,
            administered_by=v.administered_by,
        )
        db.add(db_vaccine)

    db.commit()
    db.refresh(db_pet)

    result = PetOut.model_validate(db_pet)
    result.profile_url = f"{BASE_URL}/{pet_id}"
    return result


# ── Get Pet Profile ───────────────────────────────────────────────────────────

@app.get("/pet/{pet_id}", response_model=PetProfile)
def get_pet(pet_id: str, db: Session = Depends(get_db)):
    db_pet = db.query(Pet).filter(Pet.id == pet_id).first()
    if not db_pet:
        raise HTTPException(status_code=404, detail="Pet not found")

    result = PetProfile.model_validate(db_pet)
    result.profile_url = f"{BASE_URL}/{pet_id}"
    return result


# ── List All Pets ─────────────────────────────────────────────────────────────

@app.get("/pets", response_model=list[PetOut])
def list_pets(species: Optional[str] = None, db: Session = Depends(get_db)):
    print(f"DEBUG: Fetching pets, species filter: {species}")
    query = db.query(Pet)
    if species:
        query = query.filter(Pet.species == species.lower())
    pets = query.order_by(Pet.created_at.desc()).all()

    result = []
    for p in pets:
        pet_out = PetOut.model_validate(p)
        pet_out.profile_url = f"{BASE_URL}/{p.id}"
        result.append(pet_out)
    return result


# ── Analyze Image ─────────────────────────────────────────────────────────────

@app.post("/analyze", response_model=ScanOut)
async def analyze(
    file: UploadFile = File(...),
    species: str = Form(...),
    pet_id: Optional[str] = Form(None),
    db: Session = Depends(get_db),
):
    species = species.lower()
    if species not in ("cat", "dog"):
        raise HTTPException(status_code=400, detail="species must be 'cat' or 'dog'")

    if pet_id:
        db_pet = db.query(Pet).filter(Pet.id == pet_id).first()
        if not db_pet:
            raise HTTPException(status_code=404, detail="Pet not found")

    # Save uploaded image
    file_ext = file.filename.split(".")[-1] if file.filename else "jpg"
    save_filename = f"{uuid.uuid4()}.{file_ext}"
    save_path = os.path.join(UPLOAD_DIR, save_filename)

    image_bytes = await file.read()
    with open(save_path, "wb") as f:
        f.write(image_bytes)

    # Call Vision AI
    try:
        ai_result = analyze_image(image_bytes, species)
    except Exception as e:
        logger.error(f"Vision AI error: {e}")
        raise HTTPException(status_code=502, detail="Vision AI analysis failed. Please try again.")

    # Save scan to DB
    db_scan = ScanHistory(
        pet_id=pet_id,
        species=species,
        pain_score=ai_result["score"],
        confidence=float(ai_result["confidence"]),
        findings=ai_result["findings"],
        recommendation=ai_result["recommendation"],
        image_filename=save_filename,
    )
    db.add(db_scan)
    db.commit()
    db.refresh(db_scan)

    return db_scan


# ── Scan History for a Pet ────────────────────────────────────────────────────

@app.get("/pet/{pet_id}/scans", response_model=list[ScanOut])
def get_pet_scans(pet_id: str, db: Session = Depends(get_db)):
    db_pet = db.query(Pet).filter(Pet.id == pet_id).first()
    if not db_pet:
        raise HTTPException(status_code=404, detail="Pet not found")
    return db.query(ScanHistory).filter(ScanHistory.pet_id == pet_id).order_by(ScanHistory.scanned_at.desc()).all()


# ── Add Vaccine ───────────────────────────────────────────────────────────────

@app.post("/pet/{pet_id}/vaccine")
def add_vaccine(pet_id: str, vaccine_name: str = Form(...),
                date_administered: Optional[str] = Form(None),
                next_due_date: Optional[str] = Form(None),
                administered_by: Optional[str] = Form(None),
                db: Session = Depends(get_db)):
    db_pet = db.query(Pet).filter(Pet.id == pet_id).first()
    if not db_pet:
        raise HTTPException(status_code=404, detail="Pet not found")

    db_vaccine = Vaccine(
        pet_id=pet_id,
        vaccine_name=vaccine_name,
        date_administered=date.fromisoformat(date_administered) if date_administered else None,
        next_due_date=date.fromisoformat(next_due_date) if next_due_date else None,
        administered_by=administered_by,
    )
    db.add(db_vaccine)
    db.commit()
    db.refresh(db_vaccine)
    return {"message": "Vaccine added", "id": db_vaccine.id}


# ── Entry Point ───────────────────────────────────────────────────────────────

if __name__ == "__main__":
    import uvicorn
    uvicorn.run("main:app", host="0.0.0.0", port=8000, reload=True)
