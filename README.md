# PetScan AI 🐾
### Automated Feline & Canine Pain Assessment via Vision LLM & the Feline Grimace Scale

[![FastAPI](https://img.shields.io/badge/FastAPI-0.111.0-009688?style=for-the-badge&logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com/)
[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev/)
[![OpenRouter](https://img.shields.io/badge/OpenRouter-Free_Vision_API-6366F1?style=for-the-badge)](https://openrouter.ai/)
[![Clinical Scale](https://img.shields.io/badge/Clinical_Scale-Feline_Grimace_Scale_(FGS)-blueviolet?style=for-the-badge)](https://www.nature.com/articles/s41598-019-55693-8)
[![License](https://img.shields.io/badge/License-MIT-green?style=for-the-badge)](LICENSE)

---

## 📌 Overview

Pain recognition in companion animals—particularly felines (*Felis catus*)—is a significant challenge in veterinary care due to evolutionary masking behaviors. When distressed or experiencing acute pain, cats often suppress vocalizations and overt behavioral signs.

**PetScan AI** is a full-stack mobile and backend application designed to assist pet owners and veterinary triage workflows with **structured, automated pain assessment** from smartphone photos.

Instead of a custom-trained local neural network, PetScan AI combines **Pillow-based image preprocessing** with **Vision-Language Models (VLMs) accessed via OpenRouter's free API**, guided by **clinically structured prompting** based on the **Feline Grimace Scale (FGS)** for cats and facial pain indicators for dogs. The system evaluates anatomical Action Units, computes a standardized pain score (0–10), and returns structured findings and triage recommendations.

```
+---------------------------------------------------------------------------------------+
|                                    PetScan AI Pipeline                                |
|  [ Mobile Camera / Upload ]                                                           |
|         │                                                                             |
|         ▼                                                                             |
|  [ Image Preprocessing (Pillow: Central ROI Alignment & Contrast Normalization) ]     |
|         │                                                                             |
|         ▼                                                                             |
|  [ OpenRouter Free Vision API + Structured Clinical FGS / Canine Prompting ]          |
|         ├── AU1: Ear Position (0/1/2)                                                 |
|         ├── AU2: Orbital Tightening (0/1/2)                                           |
|         ├── AU3: Muzzle Tension (0/1/2)                                               |
|         ├── AU4: Whisker Position (0/1/2)                                             |
|         └── AU5: Head Position (0/1/2)                                                |
|         │                                                                             |
|         ▼                                                                             |
|  [ Structured JSON Response: Pain Score (0-10), Confidence & Findings ]               |
|         │                                                                             |
|         ▼                                                                             |
|  [ Clinical Triage Recommendation: Normal (0-2) | Monitor (3-4) | Urgent Care (5+) ]  |
+---------------------------------------------------------------------------------------+
```

---

## 🔬 Clinical Foundation: The Feline Grimace Scale (FGS)

The feline assessment prompt is grounded in the standardized veterinary criteria established by **Evangelista et al. (2019)**. The Feline Grimace Scale evaluates five facial Action Units, each graded from 0 to 2:

| Action Unit | Score 0 (Absent) | Score 1 (Moderate) | Score 2 (Marked) |
| :--- | :--- | :--- | :--- |
| **AU1: Ear Position** | Ears facing forward, erect | Ears slightly pulled apart / lateral | Ears rotated outward, flattened |
| **AU2: Orbital Tightening** | Eyes fully opened, circular aperture | Partially closed eyes, moderate squint | Tightly shut or heavily narrowed eyelids |
| **AU3: Muzzle Tension** | Relaxed, smooth, rounded vibrissal pad | Mild tension, slight elliptical flattening | Marked flattening, tense elliptical shape |
| **AU4: Whisker Position** | Loose, curved naturally downward | Slightly curved or forward | Stiff, straight, fanned forward |
| **AU5: Head Position** | Head held high above shoulder plane | Head level with the shoulder line | Head held low, chin tucked to chest |

### Clinical Intervention Thresholds

$$\text{Composite FGS Score} = \sum_{i=1}^{5} \text{AU}_i \quad \in [0, 10]$$

- **Score 0–2 (Normal / Low Risk)**: Baseline facial relaxation. Analgesic intervention not indicated.
- **Score 3–4 (Borderline / Monitor)**: Mild-to-moderate discomfort. Recommended close observation and serial re-evaluation.
- **Score $\ge$ 5 (Analgesic Threshold / Urgent)**: Indicates clinically meaningful pain warranting veterinary evaluation.

---

## 🧠 How Image Analysis Works

```mermaid
flowchart TD
    A[Input Pet Image] --> B[Pillow Preprocessing: Resize & Contrast Normalization]
    B --> C[Base64 Encoding]
    C --> D[OpenRouter Free Vision LLM API]
    E[FGS / Canine Clinical Prompt] --> D
    D --> F[Strict JSON Extraction & Validation]
    F --> G[Composite Pain Score 0-10 + Confidence]
    F --> H[Structured Findings & Triage Recommendation]
```

1. **Image Preprocessing (`vision_service.py`)**: Incoming images are normalized and aligned using Pillow (`PIL`) to improve clarity around the face (ears, eyes, muzzle, whiskers, and head posture).
2. **Clinical Prompting**: A specialized system prompt instructs the Vision LLM to act as a veterinary specialist, verify that the target animal (cat or dog) is present, and strictly score each Action Unit according to the FGS (or canine facial pain indicators).
3. **OpenRouter Free Vision API**: The preprocessed image and clinical prompt are sent to a vision-capable model on OpenRouter's free tier, returning a structured JSON payload with `is_target_animal`, `score`, `confidence`, `findings`, and `recommendation`.

> **Disclaimer**: PetScan AI is an assistive screening tool and is **not** a substitute for professional veterinary diagnosis or care.

---

## 📱 Full-Stack System Architecture

```
petscan/
├── backend/
│   ├── vision_service.py         # Image Preprocessing & OpenRouter Vision API Integration
│   ├── main.py                   # FastAPI REST Endpoints & Authentication
│   ├── models.py                 # SQLAlchemy Database Entities (Pets, Scans, Vaccines)
│   ├── schemas.py                # Pydantic Schemas for Validation
│   ├── database.py               # PostgreSQL Session Management
│   ├── auth_utils.py             # JWT & Password Hashing Utilities
│   └── requirements.txt          # Backend Dependencies
│
└── frontend/                     # Flutter Mobile Client
    └── lib/
        ├── screens/
        │   ├── scan_screen.dart          # Camera Viewfinder & Pain Scan Upload
        │   ├── dashboard_screen.dart     # Health Telemetry Dashboard
        │   ├── passport_view_screen.dart # Digital Pet Health Passport & QR Codes
        │   ├── register_pet_screen.dart  # Pet Registration & Medical History
        │   └── pet_list_screen.dart      # Pet Record Browser & Filter
        ├── services/api_service.dart     # REST Client
        └── widgets/glass_card.dart       # UI Components
```

---

## 🚀 Quick Start Guide

### 1. Prerequisites
- **Python**: 3.10 or higher
- **PostgreSQL**: Local or cloud instance
- **OpenRouter API Key**: Free tier key from [openrouter.ai](https://openrouter.ai/)
- **Flutter SDK**: 3.x+ with Dart 3.x

### 2. Backend Setup
```bash
# Clone the repository
git clone https://github.com/mani828282/PetScan-AI.git
cd PetScan-AI/backend

# Create and activate virtual environment
python -m venv venv
# On Windows:
.\venv\Scripts\activate
# On Linux/macOS:
source venv/bin/activate

# Install dependencies
pip install -r requirements.txt

# Configure environment variables
cp .env.example .env
# Add your DATABASE_URL and OPENROUTER_API_KEY in .env

# Run FastAPI development server
uvicorn main:app --reload --port 8000
```
Interactive OpenAPI documentation will be accessible at: `http://127.0.0.1:8000/docs`.

### 3. Mobile Client Setup
```bash
cd ../frontend

# Install Flutter dependencies
flutter pub get

# Launch on connected mobile device or emulator
flutter run
```

---

## 📑 Research References

1. **Evangelista, J., Watanabe, R., Leung, V. S., Monteiro, B. P., O'Toole, E., Pang, D. S., & Steagall, P. V.** (2019). *Facial expressions of pain in cats: the development and validation of the Feline Grimace Scale*. **Scientific Reports**, 9(1), 19128. [DOI: 10.1038/s41598-019-55693-8](https://doi.org/10.1038/s41598-019-55693-8)
2. **Holden, E., et al.** (2014). *Evaluation of facial expression in acute pain in dogs*. **Veterinary Anaesthesia and Analgesia**, 41(4), 433-441.

---

## 📄 License

This project is licensed under the MIT License — see the [LICENSE](LICENSE) file for details.
