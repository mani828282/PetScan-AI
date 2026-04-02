import uuid
from datetime import datetime, date
from sqlalchemy import Column, String, Integer, Float, Text, ForeignKey, DateTime, Date, func
from sqlalchemy.orm import relationship
from database import Base


def generate_uuid():
    return str(uuid.uuid4())


class User(Base):
    __tablename__ = "users"

    id = Column(String(36), primary_key=True, default=generate_uuid, index=True)
    full_name = Column(String(100), nullable=False)
    email = Column(String(150), unique=True, index=True, nullable=False)
    hashed_password = Column(String(255), nullable=False)
    profile_photo_url = Column(String(255), nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow, server_default=func.now())

    pets = relationship("Pet", back_populates="owner", cascade="all, delete-orphan")


class Pet(Base):
    __tablename__ = "pets"

    id = Column(String(36), primary_key=True, default=generate_uuid, index=True)
    owner_id = Column(String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=True) # Optional for now
    name = Column(String(100), nullable=False)
    species = Column(String(20), nullable=False)  # 'dog' or 'cat'
    breed = Column(String(100), nullable=True)
    age = Column(Float, nullable=True)  # in years
    owner_name = Column(String(100), nullable=True)
    owner_email = Column(String(150), nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow, server_default=func.now())

    owner = relationship("User", back_populates="pets")
    vaccines = relationship("Vaccine", back_populates="pet", cascade="all, delete-orphan")
    scans = relationship("ScanHistory", back_populates="pet", cascade="all, delete-orphan")


class Vaccine(Base):
    __tablename__ = "vaccines"

    id = Column(Integer, primary_key=True, autoincrement=True)
    pet_id = Column(String(36), ForeignKey("pets.id", ondelete="CASCADE"), nullable=False)
    vaccine_name = Column(String(150), nullable=False)
    date_administered = Column(Date, nullable=True)
    next_due_date = Column(Date, nullable=True)
    administered_by = Column(String(150), nullable=True)

    pet = relationship("Pet", back_populates="vaccines")


class ScanHistory(Base):
    __tablename__ = "scan_history"

    id = Column(Integer, primary_key=True, autoincrement=True)
    pet_id = Column(String(36), ForeignKey("pets.id", ondelete="CASCADE"), nullable=True)
    species = Column(String(20), nullable=False)  # from the scan itself
    pain_score = Column(Integer, nullable=False)   # 0-10
    confidence = Column(Float, nullable=False)     # percentage
    findings = Column(Text, nullable=False)
    recommendation = Column(String(50), nullable=False)  # Normal / Monitor / Urgent Vet Visit
    image_filename = Column(String(255), nullable=True)
    scanned_at = Column(DateTime, default=datetime.utcnow, server_default=func.now())

    pet = relationship("Pet", back_populates="scans")
