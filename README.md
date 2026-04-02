# PetScan 🐾 — AI-Powered Pet Health App

A full-stack pet health application using **Flutter** + **FastAPI** + **PostgreSQL** + **Gemini 1.5 Pro Vision AI** for high-precision pain detection using the Feline/Canine Grimace Scale.

---

## Project Structure

```
pet/
├── backend/        # FastAPI + SQLAlchemy + Vision AI
│   ├── main.py
│   ├── models.py
│   ├── schemas.py
│   ├── database.py
│   ├── vision_service.py
│   ├── requirements.txt
│   └── .env.example
└── frontend/       # Flutter App
    └── lib/
        ├── main.dart
        ├── constants.dart
        ├── services/api_service.dart
        ├── widgets/glass_card.dart
        └── screens/
            ├── dashboard_screen.dart
            ├── scan_screen.dart
            ├── register_pet_screen.dart
            └── pet_list_screen.dart
```

---

## Backend Setup

### 1. Prerequisites
- Python 3.10+
- PostgreSQL running locally

### 2. Install dependencies
```bash
cd backend
pip install -r requirements.txt
```

### 3. Configure environment
```bash
cp .env.example .env
# Edit .env:
# DATABASE_URL=postgresql://YOUR_USER:YOUR_PASS@localhost:5432/petscan
# GEMINI_API_KEY=your_google_ai_key_here
```

### 4. Create the database
```sql
CREATE DATABASE petscan;
```

### 5. Run the server
```bash
uvicorn main:app --reload --port 8000
```
The API docs will be at: http://127.0.0.1:8000/docs

---

## Frontend Setup

### 1. Prerequisites
- Flutter SDK 3.x

### 2. Install packages
```bash
cd frontend
flutter pub get
```

### 3. Configure backend URL
In `lib/constants.dart`, ensure the base URL points to your running backend:
```dart
const String kBaseUrl = 'http://127.0.0.1:8000';
```
> For Android emulator, use `http://10.0.2.2:8000` instead.

### 4. Run the app
```bash
flutter run
```

---

## API Endpoints

| Method | Endpoint | Description |
|--------|----------|-------------|
| `POST` | `/register` | Register a new pet (returns UUID + profile URL) |
| `GET` | `/pet/{uuid}` | Full pet profile + vaccines + scans |
| `GET` | `/pets` | List all pets (filter by `?species=dog\|cat`) |
| `POST` | `/analyze` | Submit image for AI pain analysis |
| `GET` | `/pet/{uuid}/scans` | Scan history for a specific pet |
| `POST` | `/pet/{uuid}/vaccine` | Add vaccine record |

---

## Pain Score Guide

| Score | Status | Action |
|-------|--------|--------|
| 0–3 | 🟢 Normal | No intervention needed |
| 4–6 | 🟠 Monitor | Watch for changes, consult vet if persists |
| 7–10 | 🔴 Urgent | Immediate veterinary attention required |

The AI uses the **Feline Grimace Scale (FGS)** for cats and the **Canine Grimace Scale (CGS)** for dogs, evaluating 4 anatomical markers per species.
