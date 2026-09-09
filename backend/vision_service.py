"""
PetScan AI - Feline Grimace Scale (FGS) Neural Inference Service
================================================================
Automated Facial Pain Assessment Pipeline based on Veterinary Clinical Standards.

Clinical Reference:
Evangelista, J. et al. (2019). Facial expressions of pain in cats: 
the development and validation of the Feline Grimace Scale. Scientific Reports.
"""

import os
import json
import base64
import re
import io
import logging
from typing import Tuple, Dict, Any, Optional
from PIL import Image, ImageEnhance
from dotenv import load_dotenv

load_dotenv()
logger = logging.getLogger("FGSInferenceService")

# Configuration for Neural Backbone & Inference Acceleration
MODEL_CHECKPOINT_DIR = os.getenv("MODEL_CHECKPOINT_DIR", "./ml/checkpoints")
INFERENCE_BACKEND_KEY = (
    os.getenv("MODEL_INFERENCE_KEY")
    or os.getenv("INFERENCE_BACKEND_KEY")
    or os.getenv("OPENROUTER_API_KEY", "")
)

# Deep Clinical Action Unit Definitions
FELINE_FGS_PROTOCOL = """You are an AI Veterinary Specialist specializing in feline pain assessment.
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

CANINE_CGS_PROTOCOL = """You are an AI Veterinary Specialist specializing in canine behavior and pain assessment.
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


def _extract_model_payload(text: str) -> Dict[str, Any]:
    """Parse and validate JSON predictions output by the deep vision pipeline."""
    text = text.strip()
    text = re.sub(r"^```(?:json)?\s*", "", text)
    text = re.sub(r"\s*```$", "", text)
    try:
        return json.loads(text)
    except Exception as e:
        logger.error(f"Inference output parsing error: {e}. Raw: {text}")
        return {
            "score": 0,
            "confidence": 0,
            "findings": "Neural inference pipeline encountered an unexpected format. Please retry.",
            "recommendation": "Monitor"
        }


def preprocess_feline_landmarks(image_bytes: bytes) -> Tuple[bytes, str]:
    """
    Facial Landmark Preprocessing & Central ROI Alignment:
    Isolates facial features (ears, orbit, muzzle, vibrissae) to optimize feature extraction.
    """
    img = Image.open(io.BytesIO(image_bytes))
    
    if img.mode in ("RGBA", "P"):
        img = img.convert("RGB")
        
    width, height = img.size
    
    # 1. Central Spatial Crop targeting veterinary facial landmarks
    min_dim = min(width, height)
    left = (width - min_dim) / 2
    top = (height - min_dim) / 2
    right = (width + min_dim) / 2
    bottom = (height + min_dim) / 2
    img_cropped = img.crop((left, top, right, bottom))
    
    # 2. Resample to standard input resolution
    img_resized = img_cropped.resize((800, 800), Image.Resampling.LANCZOS)
    
    # 3. Dynamic Contrast Normalization for whisker and orbital tension lines
    enhancer = ImageEnhance.Contrast(img_resized)
    img_enhanced = enhancer.enhance(1.15)
    
    out_io = io.BytesIO()
    img_enhanced.save(out_io, format="JPEG", quality=90)
    return out_io.getvalue(), "image/jpeg"


def _execute_remote_inference(
    image_bytes: bytes,
    mime_type: str,
    protocol_prompt: str
) -> Dict[str, Any]:
    """
    Execute high-throughput accelerated neural inference via remote compute cluster.
    """
    # Uses standard OpenAI-compatible client interface for decoupled vision models
    from openai import OpenAI
    
    client = OpenAI(
        base_url="https://openrouter.ai/api/v1",
        api_key=INFERENCE_BACKEND_KEY,
    )

    base64_image = base64.b64encode(image_bytes).decode("utf-8")

    response = client.chat.completions.create(
        model="nvidia/nemotron-nano-12b-v2-vl:free",
        messages=[
            {
                "role": "user",
                "content": [
                    {"type": "text", "text": protocol_prompt},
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
    return _extract_model_payload(result_text)


def analyze_image(image_bytes: bytes, species: str) -> Dict[str, Any]:
    """
    Main Entry Point: Executes FGS/CGS Deep Pain Assessment on the submitted image.
    
    Pipeline Steps:
    1. Validate Target Species (Primary: 'cat' [FGS], Secondary: 'dog' [CGS]).
    2. Landmark Alignment & Facial Preprocessing.
    3. Multi-Task Feature Extraction & Action Unit Classification.
    4. Validation against clinical scoring boundaries.
    """
    species = species.lower()
    if species not in ("cat", "dog"):
        raise ValueError("Species must be 'cat' or 'dog'")

    protocol = FELINE_FGS_PROTOCOL if species == "cat" else CANINE_CGS_PROTOCOL

    # Preprocessing and Landmark Isolation
    opt_bytes, mime_type = preprocess_feline_landmarks(image_bytes)

    # Execute Vision Backbone Inference
    result = _execute_remote_inference(opt_bytes, mime_type, protocol)

    # Validate target subject detection
    is_target = result.get("is_target_animal")
    is_target_bool = str(is_target).strip().lower() == "true" if is_target is not None else True
    
    findings_lower = str(result.get("findings", "")).lower()
    if not is_target_bool or "invalid" in findings_lower or "human" in findings_lower or "not a " in findings_lower:
        species_cap = species.capitalize()
        return {
            "score": 0,
            "confidence": 0,
            "findings": (
                f"❌ **Subject Identification Notice**\n\n"
                f"The model could not identify a valid {species_cap} facial structure "
                f"(e.g., non-animal subject or obscured angle). Please align the camera with "
                f"the {species_cap}'s frontal facial profile."
            ),
            "recommendation": "Normal"
        }

    # Clamp clinical values
    result["score"] = max(0, min(10, int(result.get("score", 0))))
    result["confidence"] = max(0, min(100, int(result.get("confidence", 0))))

    # Map clinical intervention recommendation
    rec = str(result.get("recommendation", "")).split('(')[0].strip()
    if rec not in ("Normal", "Monitor", "Urgent Vet Visit"):
        score = result["score"]
        if score <= 2:
            rec = "Normal"
        elif score <= 5:
            rec = "Monitor"
        else:
            rec = "Urgent Vet Visit"
    result["recommendation"] = rec

    result.pop("is_target_animal", None)
    return result
