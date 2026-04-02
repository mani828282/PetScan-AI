import os
from openai import OpenAI
from dotenv import load_dotenv

load_dotenv()

client = OpenAI(
  base_url="https://openrouter.ai/api/v1",
  api_key=os.getenv("OPENROUTER_API_KEY", ""),
)

import base64

with open("../frontend/assets/avatars/avatar_dog.png", "rb") as f:
    img_bytes = f.read()

b64 = base64.b64encode(img_bytes).decode("utf-8")

DOG_PROMPT = """You are a World-Renowned Veterinary Anesthesiologist and Pain Management Specialist. Your task is to perform a highly accurate, clinical facial pain evaluation from the provided image.

IMPORTANT CONFIDENTIALITY RULE: Do NOT mention the terms "Feline Grimace Scale", "FGS", "Canine Grimace Scale", or "CGS" in your output. Refer to it simply as "PetScan AI Facial Analysis".

**STEP 1: STRICT IMAGE VALIDATION (CRITICAL)**
Look closely at the subject in the center of the image. Is the subject a DOG?
If you see a HUMAN face, a CAT, a non-animal object, or it is impossible to see a dog's face, YOU MUST NOT SCORE THE IMAGE. You must completely skip Step 2 and set "is_target_animal" to false in Step 3.

**STEP 2: CLINICAL RUBRIC & CHAIN OF THOUGHT**
ONLY IF the image is clearly a DOG, apply this rubric (0, 1, or 2 points each):
1. **Ear Position**: 0 (relaxed/natural for breed), 1 (slightly pulled back), or 2 (pinned back/flattened tightly).
2. **Eye Narrowing**: 0 (eyes fully open/relaxed), 1 (partially closed/slight tension), or 2 (squinting tightly/orbital tightening).
3. **Lip/Muzzle Tension**: 0 (relaxed, mouth may be slightly open), 1 (mild tension at commissures), or 2 (lips pulled back tightly, tense muzzle).
4. **Brow Furrowing**: 0 (smooth forehead), 1 (slight tension above eyes), or 2 (deep furrowing/raised inner brows/worried look).
5. **Head Posture**: 0 (upright/alert), 1 (lowered slightly/stiff), or 2 (cowering/curled tightly down).

**STEP 3: ENHANCED JSON OUTPUT**
Respond ONLY with valid JSON in this exact format:
{
  "is_target_animal": <boolean, true if it is a dog, false if human/cat/object/etc>,
  "score": <calculated integer 0-10, MUST be 0 if is_target_animal is false>,
  "confidence": <integer 0-100 indicating visual clarity/confidence in prediction>,
  "findings": "<If is_target_animal is false, write exactly: '❌ **Invalid Subject Detected**\\n\\nThe AI detected something other than a Dog (e.g., a human or cat). Please ensure you upload a clear photo of a Dog.'. If true, provide: '🩺 Health & Risk Level: ...\\n\\n🧑‍⚕️ Veterinary Advice: ...\\n\\n📋 Pain Score Explained: ...\\n\\n🔍 What I See: ...'>",
  "recommendation": "<Normal, Monitor, or Urgent Vet Visit. MUST be Normal if is_target_animal is false>"
}"""

print("Calling openrouter with full dog prompt...")
try:
    response = client.chat.completions.create(
        model="nvidia/nemotron-nano-12b-v2-vl:free",
        messages=[
            {
                "role": "user",
                "content": [
                    {"type": "text", "text": DOG_PROMPT},
                    {
                        "type": "image_url",
                        "image_url": {
                            "url": f"data:image/png;base64,{b64}"
                        },
                    },
                ],
            }
        ],
        temperature=0.0,
    )
    print("Success!")
    print(response.choices[0].message.content)
except Exception as e:
    print(f"Error: {e}")
