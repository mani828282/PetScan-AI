from pydantic import BaseModel, EmailStr, Field
from typing import Optional, List
from datetime import date, datetime


# ── Vaccine Schemas ──────────────────────────────────────────────────────────

class VaccineCreate(BaseModel):
    vaccine_name: str
    date_administered: Optional[date] = None
    next_due_date: Optional[date] = None
    administered_by: Optional[str] = None


class VaccineOut(VaccineCreate):
    id: int
    pet_id: str

    model_config = {"from_attributes": True}


# ── Pet Schemas ──────────────────────────────────────────────────────────────

class PetCreate(BaseModel):
    name: str
    species: str = Field(..., pattern="^(dog|cat)$")
    breed: Optional[str] = None
    age: Optional[float] = None
    owner_name: Optional[str] = None
    owner_email: Optional[str] = None
    vaccines: Optional[List[VaccineCreate]] = []


class PetOut(BaseModel):
    id: str
    name: str
    species: str
    breed: Optional[str]
    age: Optional[float]
    owner_name: Optional[str]
    owner_email: Optional[str]
    created_at: datetime
    profile_url: Optional[str] = None
    vaccines: List[VaccineOut] = []

    model_config = {"from_attributes": True}


# ── User Schemas ─────────────────────────────────────────────────────────────

class UserBase(BaseModel):
    full_name: str
    email: EmailStr

class UserCreate(UserBase):
    password: str

class UserLogin(BaseModel):
    email: EmailStr
    password: str

class UserOut(UserBase):
    id: str
    profile_photo_url: Optional[str] = None
    created_at: Optional[datetime] = None
    model_config = {"from_attributes": True}

class Token(BaseModel):
    access_token: str
    token_type: str
    user: UserOut

class UserUpdate(BaseModel):
    full_name: Optional[str] = None

class PasswordChange(BaseModel):
    old_password: str
    new_password: str

# ── Scan Schemas ─────────────────────────────────────────────────────────────

class ScanOut(BaseModel):
    id: int
    pet_id: Optional[str]
    species: str
    pain_score: int
    confidence: float
    findings: str
    recommendation: str
    image_filename: Optional[str]
    scanned_at: datetime

    model_config = {"from_attributes": True}


# ── Full Pet Profile ──────────────────────────────────────────────────────────

class PetProfile(PetOut):
    scans: List[ScanOut] = []

class UserProfile(UserOut):
    pets: List[PetOut] = []
