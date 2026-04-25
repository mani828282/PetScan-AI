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

CAT_PROMPT = """You are an AI Veterinary Specialist specializing in feline pain assessment.
Analyze the image using the Feline Grimace Scale (FGS), evaluating these 5 Action Units:
1. EAR POSITION: (0: forward, 1: slightly pulled apart, 2: flattened/rotated outwards)
2. ORBITAL TIGHTENING: (0: eyes opened, 1: eyes partially opened, 2: eyes squinted/tightened)
3. MUZZLE TENSION: (0: relaxed/round, 1: mild tension, 2: tense/elliptical)
4. WHISKER POSITION: (0: relaxed/curved, 1: slightly tense, 2: tense/moved forward)
5. HEAD POSITION: (0: above shoulders, 1: level with shoulders, 2: below shoulders/tucked)

INSTRUCTIONS:
- Assess each unit strictly. Sum the points (0-10 total).
- Look for subtle signs of distress. Do not default to 0 if any tension is visible.
- If the image does NOT clearly contain a CAT, set "is_target_animal" to false.

Respond ONLY with valid JSON in this exact format:
{
  "is_target_animal": <boolean>,
  "score": <integer 0-10 representing total FGS score>,
  "confidence": <integer 0-100 based on image clarity>,
  "findings": "<If not a cat: 'Invalid subject'. If a cat, meticulously format as: '🩺 Health & Risk Level: [Briefly describe the risk based on score]\\n\\n🧑‍⚕️ Veterinary Advice: [Specific actionable advice]\\n\\n📋 Pain Score Explained: [Explain the FGS points for Ears, Eyes, Muzzle, etc.]\\n\\n🔍 What I See: [Describe specific visible indicators, e.g., "Ears are flattened, eyes are squinting"]'>",
  "recommendation": "<Normal (0-2), Monitor (3-4), or Urgent Vet Visit (5+)>"
}"""

DOG_PROMPT = """You are an AI Veterinary Specialist specializing in canine behavior and pain assessment.
Analyze the image for these DOG facial pain indicators:
1. EYES: Relaxed and soft vs. orbital tightening (squinting), "whale eye", or glazed look.
2. EARS: Neutral/forward vs. pinned back, held low, or wide apart (asymmetrical).
3. MUZZLE/MOUTH: Relaxed jaw vs. tightened lips (grimace), furrowed brow, or tense muzzle.
4. BROW TENSION: Smooth forehead vs. furrowed or "worried" brow.
5. OVERALL EXPRESSION: Bright and alert vs. anxious, depressed, or withdrawn.

INSTRUCTIONS:
- Evaluate tension in the facial muscles. Do not default to 0. 
- A score of 0 is for a completely relaxed, happy dog. 
- Higher scores (5-10) should be reserved for clear signs of distress, squinting, or severe ear pinning.
- If the image does NOT clearly contain a DOG, set "is_target_animal" to false.

Respond ONLY with valid JSON in this exact format:
{
  "is_target_animal": <boolean>,
  "score": <integer 0-10 estimating severity>,
  "confidence": <integer 0-100 based on image clarity>,
  "findings": "<If not a dog: 'Invalid subject'. If a dog, meticulously format as: '🩺 Health & Risk Level: [Briefly describe the risk]\\n\\n🧑‍⚕️ Veterinary Advice: [Specific actionable advice]\\n\\n📋 Pain Score Explained: [Breakdown of findings for Eyes, Ears, Muzzle]\\n\\n🔍 What I See: [Describe specific visible indicators, e.g., "The brow is furrowed and ears are pinned back"]'>",
  "recommendation": "<Normal (0-3), Monitor (4-6), or Urgent Vet Visit (7+)>"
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
    # Clean and Validate Recommendation
    rec = str(result.get("recommendation", "")).split('(')[0].strip()
    if rec not in ("Normal", "Monitor", "Urgent Vet Visit"):
        # Fallback based on score if the AI output is messy
        score = result.get("score", 0)
        if score <= 2: rec = "Normal"
        elif score <= 5: rec = "Monitor"
        else: rec = "Urgent Vet Visit"
    
    result["recommendation"] = rec

    # Remove the internal flag from result to prevent confusing frontend
    result.pop("is_target_animal", None)

    return result
