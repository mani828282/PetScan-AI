import os
import json
import base64
import re
from PIL import Image, ImageEnhance
import io
from openai import OpenAI
from dotenv import load_dotenv

load_dotenv()

client = OpenAI(
  base_url="https://openrouter.ai/api/v1",
  api_key=os.getenv("OPENROUTER_API_KEY", ""),
)

CAT_PROMPT = """You are an AI Veterinary Specialist.
Analyze the image for a CAT's facial pain indicators.
CRITICAL: If the image does NOT clearly contain a CAT (e.g. it is a human, dog, or object), you MUST set "is_target_animal" to false.

Respond ONLY with valid JSON in this exact format:
{
  "is_target_animal": <boolean, true if cat, false otherwise>,
  "score": <integer 0-10 estimating pain, MUST be 0 if not a cat>,
  "confidence": <integer 0-100>,
  "findings": "<If not a cat: 'Invalid subject'. If a cat, you MUST meticulously format your response exactly like this: '🩺 Health & Risk Level: ...\\n\\n🧑‍⚕️ Veterinary Advice: ...\\n\\n📋 Pain Score Explained: ...\\n\\n🔍 What I See: ...'>",
  "recommendation": "<Normal, Monitor, or Urgent Vet Visit>"
}"""

DOG_PROMPT = """You are an AI Veterinary Specialist.
Analyze the image for a DOG's facial pain indicators.
CRITICAL: If the image does NOT clearly contain a DOG (e.g. it is a human, cat, or object), you MUST set "is_target_animal" to false.

Respond ONLY with valid JSON in this exact format:
{
  "is_target_animal": <boolean, true if dog, false otherwise>,
  "score": <integer 0-10 estimating pain, MUST be 0 if not a dog>,
  "confidence": <integer 0-100>,
  "findings": "<If not a dog: 'Invalid subject'. If a dog, you MUST meticulously format your response exactly like this: '🩺 Health & Risk Level: ...\\n\\n🧑‍⚕️ Veterinary Advice: ...\\n\\n📋 Pain Score Explained: ...\\n\\n🔍 What I See: ...'>",
  "recommendation": "<Normal, Monitor, or Urgent Vet Visit>"
}"""

def _extract_json(text: str) -> dict:
    """Robustly extract JSON from text that may have markdown fences."""
    text = text.strip()
    text = re.sub(r"^```(?:json)?\s*", "", text)
    text = re.sub(r"\s*```$", "", text)
    try:
        return json.loads(text)
    except Exception as e:
        print(f"Error parsing JSON from OpenRouter: {e}\nRaw text: {text}")
        return {
            "score": 0, 
            "confidence": 0, 
            "findings": "Could not parse AI vision response cleanly. System error.", 
            "recommendation": "Monitor"
        }

def optimize_image_for_ai(image_bytes: bytes) -> tuple[bytes, str]:
    """Intelligently crops and resizes the image to focus on the facial markers."""
    img = Image.open(io.BytesIO(image_bytes))
    
    if img.mode in ("RGBA", "P"):
        img = img.convert("RGB")
        
    width, height = img.size
    
    # 1. Central Square Crop (targets the 260x260 UI overlay area)
    min_dim = min(width, height)
    left = (width - min_dim) / 2
    top = (height - min_dim) / 2
    right = (width + min_dim) / 2
    bottom = (height + min_dim) / 2
    img_cropped = img.crop((left, top, right, bottom))
    
    # 2. Optimal Resize for Vision tokens
    img_resized = img_cropped.resize((800, 800), Image.Resampling.LANCZOS)
    
    # 3. Enhance Contrast to make tension lines/whiskers distinct
    enhancer = ImageEnhance.Contrast(img_resized)
    img_enhanced = enhancer.enhance(1.15)
    
    out_io = io.BytesIO()
    img_enhanced.save(out_io, format="JPEG", quality=90)
    return out_io.getvalue(), "image/jpeg"

def analyze_image(image_bytes: bytes, species: str) -> dict:
    """Send image to OpenRouter API and return structured pain assessment."""
    species = species.lower()
    if species not in ("cat", "dog"):
        raise ValueError("species must be 'cat' or 'dog'")

    prompt = CAT_PROMPT if species == "cat" else DOG_PROMPT

    # Optimize and Crop Image automatically
    opt_bytes, mime_type = optimize_image_for_ai(image_bytes)
    base64_image = base64.b64encode(opt_bytes).decode("utf-8")

    # Call OpenRouter API with a guaranteed free Google Gemini 2.0 Vision Model
    response = client.chat.completions.create(
        model="nvidia/nemotron-nano-12b-v2-vl:free",
        messages=[
            {
                "role": "user",
                "content": [
                    {"type": "text", "text": prompt},
                    {
                        "type": "image_url",
                        "image_url": {
                            "url": f"data:{mime_type};base64,{base64_image}"
                        },
                    },
                ],
            }
        ],
        temperature=0.0,
    )

    result_text = response.choices[0].message.content
    result = _extract_json(result_text)

    # Defensive Validation: Override if the AI flagged it, OR if 'human'/'invalid' is found in findings
    is_target = result.get("is_target_animal")
    is_target_bool = str(is_target).strip().lower() == "true" if is_target is not None else True
    
    findings_lower = str(result.get("findings", "")).lower()
    if not is_target_bool or "invalid" in findings_lower or "human" in findings_lower or "not a " in findings_lower:
        species_cap = species.capitalize()
        return {
            "score": 0,
            "confidence": 0,
            "findings": f"❌ **Invalid Subject Detected**\n\nThe AI detected something other than a {species_cap} (e.g., a human face, a different animal, or an object). Please ensure you upload a clear photo of a {species_cap}'s face.",
            "recommendation": "Normal"
        }

    # Validate and clamp values
    result["score"] = max(0, min(10, int(result.get("score", 0))))
    result["confidence"] = max(0, min(100, int(result.get("confidence", 0))))
    if result.get("recommendation") not in ("Normal", "Monitor", "Urgent Vet Visit"):
        result["recommendation"] = "Monitor"

    # Remove the internal flag from result to prevent confusing frontend
    result.pop("is_target_animal", None)

    return result
