# ============================================================
# MEDISCAN AI - BLOOD / CBC REPORT API
# FINAL CORRECTED VERSION
# ============================================================

from flask import Flask, request, jsonify
from flask_cors import CORS

import os
import re
import traceback
import joblib
import numpy as np
import pandas as pd
import cv2
import pytesseract

from difflib import SequenceMatcher


# ============================================================
# FLASK APP
# ============================================================

app = Flask(__name__)
CORS(app)


# ============================================================
# BASE DIRECTORY
# ============================================================

BASE_DIR = os.path.dirname(os.path.abspath(__file__))


# ============================================================
# CBC MODEL DIRECTORY
# ============================================================

CBC_MODEL_DIR = os.path.join(
    BASE_DIR,
    "model",
    "MediScan_CBC_Model"
)


# ============================================================
# MODEL FILE PATHS
# ============================================================

XGB_MODEL_PATH = os.path.join(
    CBC_MODEL_DIR,
    "cbc_diagnosis_model.joblib"
)

LABEL_ENCODER_PATH = os.path.join(
    CBC_MODEL_DIR,
    "cbc_label_encoder.joblib"
)

SCALER_PATH = os.path.join(
    CBC_MODEL_DIR,
    "cbc_scaler.joblib"
)

KERAS_MODEL_PATH = os.path.join(
    CBC_MODEL_DIR,
    "cbc_model.keras"
)


# ============================================================
# TESSERACT
# ============================================================

TESSERACT_PATH = r"C:\Program Files\Tesseract-OCR\tesseract.exe"

if os.path.exists(TESSERACT_PATH):

    pytesseract.pytesseract.tesseract_cmd = TESSERACT_PATH

    print("=" * 60)
    print("TESSERACT FOUND")
    print("Path:", TESSERACT_PATH)
    print("=" * 60)

else:

    print("=" * 60)
    print("WARNING: TESSERACT NOT FOUND")
    print("Expected:", TESSERACT_PATH)
    print("=" * 60)


# ============================================================
# CBC FEATURES
# ============================================================

FEATURE_NAMES = [
    "WBC",
    "LYMp",
    "NEUTp",
    "LYMn",
    "NEUTn",
    "RBC",
    "HGB",
    "HCT",
    "MCV",
    "MCH",
    "MCHC",
    "PLT",
    "PDW",
    "PCT"
]


# ============================================================
# FALLBACK VALUES
#
# IMPORTANT:
# These values are ONLY used when the report does not provide
# a usable value.
#
# They are NOT added to detected_fields.
# ============================================================

DEFAULT_VALUES = {

    "WBC": 7.0,
    "LYMp": 30.0,
    "NEUTp": 60.0,
    "LYMn": 2.0,
    "NEUTn": 4.5,
    "RBC": 4.8,
    "HGB": 13.5,
    "HCT": 40.0,
    "MCV": 88.0,
    "MCH": 29.0,
    "MCHC": 32.5,
    "PLT": 250.0,
    "PDW": 12.0,
    "PCT": 0.25
}


# ============================================================
# LABEL ALIASES
#
# OCR on medical reports is often imperfect.
# ============================================================

LABEL_ALIASES = {

    "WBC": [
        "WBC",
        "W.B.C",
        "WHITE BLOOD CELL",
        "WHITE BLOOD CELLS",
        "TOTAL WBC",
        "TOTAL WBC COUNT",
        "TOTAL WHITE BLOOD CELL COUNT",
        "TLC"
    ],

    "LYMp": [
        "LYMP",
        "LYM %",
        "LYM%",
        "LYMPHOCYTES",
        "LYMPHOCYTE",
        "LYMPHOCYTE %",
        "LYMPHOCYTES %"
    ],

    "NEUTp": [
        "NEUTP",
        "NEUT %",
        "NEUT%",
        "NEUTROPHILS",
        "NEUTROPHIL",
        "NEUTROPHILS %",
        "NEUTROPHIL %"
    ],

    "LYMn": [
        "LYMN",
        "LYM #",
        "LYM#",
        "LYMPHOCYTES #",
        "LYMPHOCYTE #"
    ],

    "NEUTn": [
        "NEUTN",
        "NEUT #",
        "NEUT#",
        "NEUTROPHILS #",
        "NEUTROPHIL #"
    ],

    "RBC": [
        "RBC",
        "R.B.C",
        "RED BLOOD CELL",
        "RED BLOOD CELLS",
        "TOTAL RBC",
        "TOTAL RBC COUNT"
    ],

    "HGB": [
        "HGB",
        "H.G.B",
        "HB",
        "HEMOGLOBIN",
        "HAEMOGLOBIN"
    ],

    "HCT": [
        "HCT",
        "H.C.T",
        "HEMATOCRIT",
        "HAEMATOCRIT",
        "PCV",
        "PACKED CELL VOLUME"
    ],

    "MCV": [
        "MCV",
        "M.C.V",
        "MEAN CORPUSCULAR VOLUME"
    ],

    "MCH": [
        "MCH",
        "M.C.H",
        "MEAN CORPUSCULAR HEMOGLOBIN"
    ],

    "MCHC": [
        "MCHC",
        "M.C.H.C",
        "MEAN CORPUSCULAR HEMOGLOBIN CONCENTRATION"
    ],

    "PLT": [
        "PLT",
        "P.L.T",
        "PLATELET",
        "PLATELETS",
        "PLATELET COUNT"
    ],

    "PDW": [
        "PDW",
        "P.D.W",
        "PLATELET DISTRIBUTION WIDTH"
    ],

    "PCT": [
        "PCT",
        "P.C.T",
        "PLATELETCRIT",
        "PLATELET CRIT"
    ]
}


# ============================================================
# FEATURE VALIDATION RANGES
#
# These prevent random OCR numbers from becoming CBC values.
# ============================================================

VALID_RANGES = {

    "WBC": (0.1, 100.0),

    "LYMp": (0.1, 100.0),

    "NEUTp": (0.1, 100.0),

    "LYMn": (0.01, 100.0),

    "NEUTn": (0.01, 100.0),

    "RBC": (0.1, 15.0),

    "HGB": (1.0, 30.0),

    "HCT": (1.0, 80.0),

    "MCV": (30.0, 150.0),

    "MCH": (5.0, 60.0),

    "MCHC": (15.0, 45.0),

    "PLT": (1.0, 2000.0),

    "PDW": (1.0, 40.0),

    "PCT": (0.01, 10.0)
}


# ============================================================
# LOAD MODELS
# ============================================================

print()
print("=" * 60)
print("MEDISCAN AI - CBC BLOOD MODEL")
print("=" * 60)

print("CBC Model Directory:")
print(CBC_MODEL_DIR)

print()
print("Checking model files...")

required_files = [
    XGB_MODEL_PATH,
    LABEL_ENCODER_PATH
]

for file_path in required_files:

    if not os.path.exists(file_path):

        raise FileNotFoundError(
            f"CBC model file not found:\n{file_path}"
        )

    print(
        "FOUND:",
        os.path.basename(file_path)
    )


# ============================================================
# LOAD XGBOOST
# ============================================================

print()
print("Loading XGBoost CBC model...")

cbc_model = joblib.load(
    XGB_MODEL_PATH
)

print(
    "XGBoost CBC model loaded successfully."
)


# ============================================================
# LOAD LABEL ENCODER
# ============================================================

print("Loading CBC label encoder...")

label_encoder = joblib.load(
    LABEL_ENCODER_PATH
)

print(
    "Label encoder loaded successfully."
)


# ============================================================
# LOAD SCALER
# ============================================================

scaler = None

if os.path.exists(SCALER_PATH):

    try:

        scaler = joblib.load(
            SCALER_PATH
        )

        print(
            "CBC scaler loaded successfully."
        )

    except Exception as e:

        print(
            "WARNING: scaler could not be loaded:",
            e
        )


# ============================================================
# KERAS MODEL INFORMATION
# ============================================================

if os.path.exists(KERAS_MODEL_PATH):

    print(
        "Keras CBC model found."
    )

    print(
        "Prediction engine:",
        "XGBoost"
    )

else:

    print(
        "Keras CBC model not found."
    )


# ============================================================
# PRINT CLASSES
# ============================================================

try:

    print()
    print("CBC DIAGNOSIS CLASSES:")

    for index, class_name in enumerate(
        label_encoder.classes_
    ):

        print(
            index,
            "->",
            class_name
        )

except Exception:
    pass


print()
print("=" * 60)
print("CBC MODEL READY")
print("=" * 60)
print()


# ============================================================
# NORMALIZE TEXT
# ============================================================

def normalize_text(text):

    if text is None:
        return ""

    text = str(text).upper()

    text = text.replace(
        "\r",
        "\n"
    )

    # OCR punctuation cleanup
    text = text.replace(
        "—",
        "-"
    )

    text = text.replace(
        "–",
        "-"
    )

    text = re.sub(
        r"[ \t]+",
        " ",
        text
    )

    return text.strip()


# ============================================================
# NORMALIZE OCR LABEL
# ============================================================

def normalize_label(text):

    text = normalize_text(
        text
    )

    text = re.sub(
        r"[^A-Z0-9%# ]",
        " ",
        text
    )

    text = re.sub(
        r"\s+",
        " ",
        text
    )

    return text.strip()


# ============================================================
# FUZZY MATCH
# ============================================================

def similarity(a, b):

    a = normalize_label(a)
    b = normalize_label(b)

    if not a or not b:
        return 0.0

    if a == b:
        return 1.0

    if a in b or b in a:
        return 0.92

    return SequenceMatcher(
        None,
        a,
        b
    ).ratio()


# ============================================================
# MATCH OCR WORD TO CBC FEATURE
# ============================================================

def identify_feature(text):

    normalized = normalize_label(
        text
    )

    if not normalized:
        return None, 0.0

    best_feature = None
    best_score = 0.0

    for feature, aliases in LABEL_ALIASES.items():

        for alias in aliases:

            score = similarity(
                normalized,
                alias
            )

            if score > best_score:

                best_score = score
                best_feature = feature

    # Exact / near exact
    if best_score >= 0.82:

        return (
            best_feature,
            best_score
        )

    return None, best_score


# ============================================================
# NUMBER PARSER
# ============================================================

def parse_number(text):

    if text is None:
        return None

    text = str(text).strip()

    # Remove obvious OCR garbage
    text = text.replace(
        ",",
        ""
    )

    text = text.replace(
        "O",
        "0"
    )

    text = text.replace(
        "o",
        "0"
    )

    # Accept decimal numbers
    match = re.search(
        r"[-+]?\d+(?:\.\d+)?",
        text
    )

    if not match:
        return None

    try:

        value = float(
            match.group()
        )

        return value

    except Exception:

        return None


# ============================================================
# VALIDATE CBC VALUE
# ============================================================

def valid_feature_value(
    feature,
    value
):

    if value is None:
        return False

    if not np.isfinite(value):
        return False

    low, high = VALID_RANGES[
        feature
    ]

    return (
        low <= value <= high
    )


# ============================================================
# IMAGE DECODER
# ============================================================

def decode_image(image_bytes):

    image_array = np.frombuffer(
        image_bytes,
        dtype=np.uint8
    )

    image = cv2.imdecode(
        image_array,
        cv2.IMREAD_COLOR
    )

    if image is None:

        raise ValueError(
            "Unable to decode uploaded image."
        )

    return image


# ============================================================
# CREATE OCR VARIANTS
# ============================================================

def create_ocr_variants(image):

    gray = cv2.cvtColor(
        image,
        cv2.COLOR_BGR2GRAY
    )

    # --------------------------------------------------------
    # Upscale
    # --------------------------------------------------------

    enlarged = cv2.resize(
        gray,
        None,
        fx=3,
        fy=3,
        interpolation=cv2.INTER_CUBIC
    )

    # --------------------------------------------------------
    # Light denoise
    # --------------------------------------------------------

    denoised = cv2.GaussianBlur(
        enlarged,
        (3, 3),
        0
    )

    # --------------------------------------------------------
    # OTSU
    # --------------------------------------------------------

    otsu = cv2.threshold(
        denoised,
        0,
        255,
        cv2.THRESH_BINARY + cv2.THRESH_OTSU
    )[1]

    # --------------------------------------------------------
    # Adaptive threshold
    # --------------------------------------------------------

    adaptive = cv2.adaptiveThreshold(
        denoised,
        255,
        cv2.ADAPTIVE_THRESH_GAUSSIAN_C,
        cv2.THRESH_BINARY,
        31,
        11
    )

    return [
        ("gray", enlarged),
        ("otsu", otsu),
        ("adaptive", adaptive)
    ]


# ============================================================
# OCR DATA
# ============================================================

def get_ocr_data(image):

    """
    Run Tesseract image_to_data.

    Coordinate information is critical because we need to
    determine which number belongs to which CBC label.
    """

    variants = create_ocr_variants(
        image
    )

    best = None

    for variant_name, processed in variants:

        try:

            data = pytesseract.image_to_data(
                processed,
                config="--oem 3 --psm 6",
                output_type=pytesseract.Output.DICT
            )

            words = []

            for i in range(
                len(data["text"])
            ):

                raw_text = data["text"][i]

                if raw_text is None:
                    continue

                raw_text = str(
                    raw_text
                ).strip()

                if not raw_text:
                    continue

                try:
                    confidence = float(
                        data["conf"][i]
                    )
                except Exception:
                    confidence = 0.0

                words.append({

                    "text": raw_text,

                    "conf": confidence,

                    "left": int(
                        data["left"][i]
                    ),

                    "top": int(
                        data["top"][i]
                    ),

                    "width": int(
                        data["width"][i]
                    ),

                    "height": int(
                        data["height"][i]
                    ),

                    "right": int(
                        data["left"][i]
                    ) + int(
                        data["width"][i]
                    ),

                    "center_y": (
                        int(data["top"][i])
                        +
                        int(data["height"][i]) / 2
                    )
                })

            score = sum(
                max(
                    0,
                    w["conf"]
                )
                for w in words
            )

            if best is None or score > best["score"]:

                best = {

                    "variant": variant_name,

                    "words": words,

                    "score": score
                }

        except Exception as e:

            print(
                "OCR variant error:",
                variant_name,
                e
            )

    if best is None:

        return []

    return best["words"]


# ============================================================
# GROUP WORDS INTO OCR LINES
# ============================================================

def group_words_into_lines(words):

    if not words:
        return []

    sorted_words = sorted(
        words,
        key=lambda w: (
            w["center_y"],
            w["left"]
        )
    )

    lines = []

    for word in sorted_words:

        placed = False

        for line in lines:

            avg_y = np.mean([
                w["center_y"]
                for w in line
            ])

            avg_height = np.mean([
                w["height"]
                for w in line
            ])

            tolerance = max(
                12,
                avg_height * 0.7
            )

            if abs(
                word["center_y"] - avg_y
            ) <= tolerance:

                line.append(
                    word
                )

                placed = True

                break

        if not placed:

            lines.append([
                word
            ])

    # Sort words inside each line
    for line in lines:

        line.sort(
            key=lambda w: w["left"]
        )

    return lines


# ============================================================
# EXTRACT VALUE FROM SAME OCR LINE
# ============================================================

def extract_value_from_line(
    feature,
    line
):

    if not line:
        return None

    # --------------------------------------------------------
    # Find best label word
    # --------------------------------------------------------

    best_index = None
    best_score = 0.0

    for i, word in enumerate(line):

        candidate_feature, score = identify_feature(
            word["text"]
        )

        if candidate_feature == feature:

            if score > best_score:

                best_score = score
                best_index = i

    # --------------------------------------------------------
    # Some labels consist of multiple OCR words.
    # Search combined neighboring words.
    # --------------------------------------------------------

    if best_index is None:

        for i in range(
            len(line)
        ):

            for length in (
                2,
                3,
                4,
                5
            ):

                if i + length > len(line):
                    continue

                combined = " ".join(
                    w["text"]
                    for w in line[
                        i:i + length
                    ]
                )

                candidate_feature, score = identify_feature(
                    combined
                )

                if candidate_feature == feature:

                    if score > best_score:

                        best_score = score
                        best_index = i

    if best_index is None:

        return None

    # --------------------------------------------------------
    # Search numbers AFTER label
    #
    # We deliberately do NOT search before the label.
    # --------------------------------------------------------

    label_word = line[
        best_index
    ]

    label_right = label_word[
        "right"
    ]

    candidates = []

    for word in line:

        if word["left"] <= label_right:
            continue

        value = parse_number(
            word["text"]
        )

        if value is None:
            continue

        if not valid_feature_value(
            feature,
            value
        ):
            continue

        distance = (
            word["left"] - label_right
        )

        # Ignore very distant numbers.
        if distance > 500:
            continue

        candidates.append(
            (
                distance,
                value,
                word
            )
        )

    if not candidates:

        return None

    candidates.sort(
        key=lambda x: x[0]
    )

    # Closest valid number on same row
    return candidates[0][1]


# ============================================================
# DIRECT TEXT-BASED EXTRACTION
#
# This is a secondary fallback for reports where coordinate
# OCR splits labels and values into separate lines.
# ============================================================

def extract_from_text_lines(
    feature,
    ocr_text
):

    if not ocr_text:
        return None

    lines = [
        line.strip()
        for line in ocr_text.splitlines()
        if line.strip()
    ]

    # --------------------------------------------------------
    # First: inspect each line independently.
    # --------------------------------------------------------

    for index, line in enumerate(lines):

        candidate_feature, score = identify_feature(
            line
        )

        if candidate_feature == feature:

            # Find numbers in current line
            numbers = re.findall(
                r"(?<![A-Za-z])\d+(?:\.\d+)?",
                line
            )

            for raw in numbers:

                value = parse_number(
                    raw
                )

                if valid_feature_value(
                    feature,
                    value
                ):

                    return value

            # ------------------------------------------------
            # If value is on next line, inspect next few lines.
            # ------------------------------------------------

            for offset in range(
                1,
                4
            ):

                next_index = (
                    index + offset
                )

                if next_index >= len(lines):
                    break

                next_line = lines[
                    next_index
                ]

                numbers = re.findall(
                    r"(?<![A-Za-z])\d+(?:\.\d+)?",
                    next_line
                )

                for raw in numbers:

                    value = parse_number(
                        raw
                    )

                    if valid_feature_value(
                        feature,
                        value
                    ):

                        return value

    # --------------------------------------------------------
    # Special aliases searched directly in text
    # --------------------------------------------------------

    special_patterns = {

        "HGB": [
            r"HEMOGLOBIN.*?(\d+(?:\.\d+)?)",
            r"HAEMOGLOBIN.*?(\d+(?:\.\d+)?)",
            r"HGB.*?(\d+(?:\.\d+)?)",
            r"\bHB\b.*?(\d+(?:\.\d+)?)"
        ],

        "RBC": [
            r"TOTAL\s+RBC\s+COUNT.*?(\d+(?:\.\d+)?)",
            r"RBC.*?(\d+(?:\.\d+)?)"
        ],

        "HCT": [
            r"PACKED\s+CELL\s+VOLUME.*?(\d+(?:\.\d+)?)",
            r"HEMATOCRIT.*?(\d+(?:\.\d+)?)",
            r"PCV.*?(\d+(?:\.\d+)?)",
            r"HCT.*?(\d+(?:\.\d+)?)"
        ],

        "MCV": [
            r"MEAN\s+CORPUSCULAR\s+VOLUME.*?(\d+(?:\.\d+)?)",
            r"MCV.*?(\d+(?:\.\d+)?)"
        ],

        "MCH": [
            r"MEAN\s+CORPUSCULAR\s+HEMOGLOBIN.*?(\d+(?:\.\d+)?)",
            r"MCH.*?(\d+(?:\.\d+)?)"
        ],

        "MCHC": [
            r"MEAN\s+CORPUSCULAR\s+HEMOGLOBIN\s+CONCENTRATION.*?(\d+(?:\.\d+)?)",
            r"MCHC.*?(\d+(?:\.\d+)?)"
        ],

        "WBC": [
            r"TOTAL\s+WBC\s+COUNT.*?(\d+(?:\.\d+)?)",
            r"TOTAL\s+WHITE\s+BLOOD\s+CELL\s+COUNT.*?(\d+(?:\.\d+)?)",
            r"\bWBC\b.*?(\d+(?:\.\d+)?)"
        ],

        "NEUTp": [
            r"NEUTROPHILS.*?(\d+(?:\.\d+)?)",
            r"NEUTROPHIL.*?(\d+(?:\.\d+)?)"
        ],

        "LYMp": [
            r"LYMPHOCYTES.*?(\d+(?:\.\d+)?)",
            r"LYMPHOCYTE.*?(\d+(?:\.\d+)?)"
        ],

        "PLT": [
            r"PLATELET\s+COUNT.*?(\d+(?:\.\d+)?)",
            r"PLATELETS.*?(\d+(?:\.\d+)?)",
            r"\bPLT\b.*?(\d+(?:\.\d+)?)"
        ],

        "PDW": [
            r"\bPDW\b.*?(\d+(?:\.\d+)?)"
        ],

        "PCT": [
            r"\bPCT\b.*?(\d+(?:\.\d+)?)",
            r"PLATELETCRIT.*?(\d+(?:\.\d+)?)"
        ]
    }

    patterns = special_patterns.get(
        feature,
        []
    )

    upper_text = normalize_text(
        ocr_text
    )

    for pattern in patterns:

        try:

            match = re.search(
                pattern,
                upper_text,
                re.IGNORECASE |
                re.DOTALL
            )

            if match:

                value = parse_number(
                    match.group(1)
                )

                if valid_feature_value(
                    feature,
                    value
                ):

                    return value

        except Exception:
            pass

    return None


# ============================================================
# MAIN CBC EXTRACTION
# ============================================================

def extract_features(
    image_bytes,
    ocr_text
):

    image = decode_image(
        image_bytes
    )

    words = get_ocr_data(
        image
    )

    lines = group_words_into_lines(
        words
    )

    extracted = {}

    detected_fields = []

    missing_fields = []

    extraction_sources = {}

    # ========================================================
    # COORDINATE OCR
    # ========================================================

    for feature in FEATURE_NAMES:

        value = None

        # ----------------------------------------------------
        # Search coordinate lines
        # ----------------------------------------------------

        for line in lines:

            value = extract_value_from_line(
                feature,
                line
            )

            if value is not None:
                break

        # ----------------------------------------------------
        # Text fallback
        # ----------------------------------------------------

        if value is None:

            value = extract_from_text_lines(
                feature,
                ocr_text
            )

            if value is not None:

                extraction_sources[
                    feature
                ] = "text_ocr"

        else:

            extraction_sources[
                feature
            ] = "coordinate_ocr"

        # ----------------------------------------------------
        # Save detected value
        # ----------------------------------------------------

        if value is not None:

            extracted[
                feature
            ] = round(
                float(value),
                4
            )

            detected_fields.append(
                feature
            )

        else:

            extracted[
                feature
            ] = None

            missing_fields.append(
                feature
            )

            extraction_sources[
                feature
            ] = "missing"

    # ========================================================
    # DERIVE ABSOLUTE LYMPHOCYTES
    # ========================================================

    if (
        extracted["LYMn"] is None
        and
        extracted["WBC"] is not None
        and
        extracted["LYMp"] is not None
    ):

        derived_value = (
            extracted["WBC"]
            *
            extracted["LYMp"]
            /
            100.0
        )

        if valid_feature_value(
            "LYMn",
            derived_value
        ):

            extracted["LYMn"] = round(
                derived_value,
                4
            )

            if "LYMn" in missing_fields:

                missing_fields.remove(
                    "LYMn"
                )

            detected_fields.append(
                "LYMn"
            )

            extraction_sources[
                "LYMn"
            ] = "derived_from_WBC_and_LYMp"

    # ========================================================
    # DERIVE ABSOLUTE NEUTROPHILS
    # ========================================================

    if (
        extracted["NEUTn"] is None
        and
        extracted["WBC"] is not None
        and
        extracted["NEUTp"] is not None
    ):

        derived_value = (
            extracted["WBC"]
            *
            extracted["NEUTp"]
            /
            100.0
        )

        if valid_feature_value(
            "NEUTn",
            derived_value
        ):

            extracted["NEUTn"] = round(
                derived_value,
                4
            )

            if "NEUTn" in missing_fields:

                missing_fields.remove(
                    "NEUTn"
                )

            detected_fields.append(
                "NEUTn"
            )

            extraction_sources[
                "NEUTn"
            ] = "derived_from_WBC_and_NEUTp"

    # ========================================================
    # REMOVE DUPLICATES
    # ========================================================

    detected_fields = list(
        dict.fromkeys(
            detected_fields
        )
    )

    missing_fields = list(
        dict.fromkeys(
            missing_fields
        )
    )

    # ========================================================
    # MODEL FEATURES
    #
    # The XGBoost model requires all 14 features.
    #
    # Missing values are filled only here.
    # They remain missing in the metadata.
    # ========================================================

    model_features = {}

    for feature in FEATURE_NAMES:

        value = extracted[
            feature
        ]

        if value is None:

            model_features[
                feature
            ] = DEFAULT_VALUES[
                feature
            ]

        else:

            model_features[
                feature
            ] = value

    # ========================================================
    # LOG EXTRACTION
    # ========================================================

    print()
    print("=" * 60)
    print("CBC EXTRACTION RESULT")
    print("=" * 60)

    for feature in FEATURE_NAMES:

        print(
            f"{feature:<7} = "
            f"{extracted[feature]} "
            f"[{extraction_sources[feature]}]"
        )

    print()
    print(
        "Detected fields:",
        detected_fields
    )

    print(
        "Detected count:",
        len(detected_fields),
        "/",
        len(FEATURE_NAMES)
    )

    print(
        "Missing fields:",
        missing_fields
    )

    print("=" * 60)

    return (
        model_features,
        extracted,
        detected_fields,
        missing_fields,
        extraction_sources
    )


# ============================================================
# OCR TEXT EXTRACTION
# ============================================================

def extract_ocr_text(
    image_bytes
):

    image = decode_image(
        image_bytes
    )

    variants = create_ocr_variants(
        image
    )

    results = []

    for variant_name, processed in variants:

        try:

            # PSM 6
            text6 = pytesseract.image_to_string(
                processed,
                config="--oem 3 --psm 6"
            )

            results.append(
                (
                    variant_name + "_psm6",
                    text6
                )
            )

        except Exception as e:

            print(
                "OCR PSM6 error:",
                e
            )

        try:

            # PSM 11
            text11 = pytesseract.image_to_string(
                processed,
                config="--oem 3 --psm 11"
            )

            results.append(
                (
                    variant_name + "_psm11",
                    text11
                )
            )

        except Exception as e:

            print(
                "OCR PSM11 error:",
                e
            )

    if not results:
        return ""

    # ========================================================
    # Score OCR result
    #
    # Prefer text containing CBC labels rather than simply
    # selecting the longest OCR output.
    # ========================================================

    important_terms = [
        "CBC",
        "HEMOGLOBIN",
        "RBC",
        "WBC",
        "MCV",
        "MCH",
        "MCHC",
        "PLATELET",
        "NEUTROPHILS",
        "LYMPHOCYTES",
        "PACKED CELL",
        "HEMATOCRIT"
    ]

    best_text = ""
    best_score = -1

    for variant_name, text in results:

        upper = normalize_text(
            text
        )

        score = len(
            upper
        ) * 0.01

        for term in important_terms:

            if term in upper:

                score += 100

        if score > best_score:

            best_score = score
            best_text = text

    return best_text


# ============================================================
# CLEAN OCR TEXT
# ============================================================

def clean_ocr_text(
    text
):

    if not text:
        return ""

    text = text.replace(
        "\r\n",
        "\n"
    )

    text = text.replace(
        "\r",
        "\n"
    )

    replacements = {

        "W.B.C": "WBC",
        "W.B.C.": "WBC",

        "R.B.C": "RBC",
        "R.B.C.": "RBC",

        "H.G.B": "HGB",
        "H.G.B.": "HGB",

        "H.C.T": "HCT",
        "H.C.T.": "HCT",

        "M.C.V": "MCV",
        "M.C.V.": "MCV",

        "M.C.H": "MCH",
        "M.C.H.": "MCH",

        "M.C.H.C": "MCHC",
        "M.C.H.C.": "MCHC",

        "P.L.T": "PLT",
        "P.L.T.": "PLT",

        "P.D.W": "PDW",
        "P.D.W.": "PDW",

        "P.C.T": "PCT",
        "P.C.T.": "PCT"
    }

    for old, new in replacements.items():

        text = text.replace(
            old,
            new
        )

    return text


# ============================================================
# PREDICT CBC
# ============================================================

def predict_cbc(
    model_features
):

    input_df = pd.DataFrame(
        [model_features],
        columns=FEATURE_NAMES
    )

    print()
    print("=" * 60)
    print("MODEL INPUT")
    print("=" * 60)

    print(
        input_df.to_string(
            index=False
        )
    )

    # ========================================================
    # SCALE ONLY IF THE TRAINED MODEL EXPECTS IT
    # ========================================================

    prediction_df = input_df

    # Most XGBoost tree models do NOT require scaling.
    # Therefore we intentionally do not apply scaler here.
    #
    # If your XGBoost model was explicitly trained using the
    # scaler, uncomment the following:
    #
    # if scaler is not None:
    #     prediction_df = pd.DataFrame(
    #         scaler.transform(input_df),
    #         columns=FEATURE_NAMES
    #     )

    # ========================================================
    # PREDICTION
    # ========================================================

    prediction_raw = cbc_model.predict(
        prediction_df
    )[0]

    try:

        prediction_index = int(
            prediction_raw
        )

    except Exception:

        prediction_index = prediction_raw

    # ========================================================
    # LABEL
    # ========================================================

    try:

        diagnosis = label_encoder.inverse_transform(
            [prediction_index]
        )[0]

    except Exception:

        # Some models may already return string labels.
        diagnosis = str(
            prediction_raw
        )

    # ========================================================
    # PROBABILITIES
    # ========================================================

    probabilities_raw = cbc_model.predict_proba(
        prediction_df
    )[0]

    probabilities_raw = np.asarray(
        probabilities_raw,
        dtype=float
    )

    # ========================================================
    # MAP MODEL CLASSES CORRECTLY
    # ========================================================

    class_probabilities = {}

    # XGBoost classes_ may be numeric indices.
    # label_encoder.classes_ contains actual diagnosis names.

    model_classes = getattr(
        cbc_model,
        "classes_",
        None
    )

    if model_classes is not None:

        for model_index, probability in zip(
            model_classes,
            probabilities_raw
        ):

            try:

                encoded_index = int(
                    model_index
                )

                class_name = label_encoder.inverse_transform(
                    [encoded_index]
                )[0]

            except Exception:

                class_name = str(
                    model_index
                )

            class_probabilities[
                str(class_name)
            ] = round(
                float(probability) * 100,
                2
            )

    else:

        for index, probability in enumerate(
            probabilities_raw
        ):

            try:

                class_name = label_encoder.inverse_transform(
                    [index]
                )[0]

            except Exception:

                class_name = str(
                    index
                )

            class_probabilities[
                str(class_name)
            ] = round(
                float(probability) * 100,
                2
            )

    # ========================================================
    # CONFIDENCE
    # ========================================================

    confidence = class_probabilities.get(
        str(diagnosis),
        0.0
    )

    return (
        str(diagnosis),
        round(
            float(confidence),
            2
        ),
        class_probabilities
    )


# ============================================================
# HOME
# ============================================================

@app.route(
    "/",
    methods=["GET"]
)
def home():

    return jsonify({

        "success": True,

        "status": "success",

        "message":
            "MediScan AI Blood / CBC Server Running",

        "endpoint":
            "/blood/predict",

        "alternative_endpoint":
            "/predict/blood",

        "port":
            5002
    })


# ============================================================
# BLOOD PREDICTION
# ============================================================

@app.route(
    "/blood/predict",
    methods=["POST"]
)
def blood_predict():

    try:

        print()
        print("=" * 60)
        print("NEW BLOOD REPORT REQUEST")
        print("=" * 60)

        # ====================================================
        # CHECK FILE
        # ====================================================

        if "image" not in request.files:

            return jsonify({

                "success": False,

                "error":
                    "No image uploaded. Please send image field."

            }), 400

        uploaded_file = request.files[
            "image"
        ]

        if not uploaded_file.filename:

            return jsonify({

                "success": False,

                "error":
                    "No image selected."

            }), 400

        print(
            "Image:",
            uploaded_file.filename
        )

        # ====================================================
        # READ BYTES
        # ====================================================

        image_bytes = uploaded_file.read()

        if not image_bytes:

            return jsonify({

                "success": False,

                "error":
                    "Uploaded image is empty."

            }), 400

        print(
            "Image bytes:",
            len(image_bytes)
        )

        # ====================================================
        # OCR
        # ====================================================

        print()
        print("Running OCR...")

        raw_ocr_text = extract_ocr_text(
            image_bytes
        )

        raw_ocr_text = clean_ocr_text(
            raw_ocr_text
        )

        print()
        print("=" * 60)
        print("OCR TEXT")
        print("=" * 60)

        print(
            raw_ocr_text
        )

        # ====================================================
        # CBC EXTRACTION
        # ====================================================

        print()
        print(
            "Extracting CBC parameters..."
        )

        (
            model_features,
            extracted_features,
            detected_fields,
            missing_fields,
            extraction_sources
        ) = extract_features(
            image_bytes,
            raw_ocr_text
        )

        # ====================================================
        # PREDICTION
        # ====================================================

        print()
        print(
            "Running CBC XGBoost prediction..."
        )

        (
            diagnosis,
            confidence,
            class_probabilities
        ) = predict_cbc(
            model_features
        )

        # ====================================================
        # FINAL RESULT
        # ====================================================

        print()
        print("=" * 60)
        print("CBC FINAL RESULT")
        print("=" * 60)

        print(
            "Diagnosis:",
            diagnosis
        )

        print(
            "Confidence:",
            confidence,
            "%"
        )

        print(
            "Detected:",
            len(detected_fields),
            "/",
            len(FEATURE_NAMES)
        )

        print("=" * 60)

        # ====================================================
        # RESPONSE
        # ====================================================

        response = {

            "success": True,

            # Main diagnosis
            "prediction":
                diagnosis,

            "diagnosis":
                diagnosis,

            # Confidence
            "confidence":
                confidence,

            # BOTH probability names for Flutter/backend
            "probabilities":
                class_probabilities,

            "class_probabilities":
                class_probabilities,

            # Actual OCR-derived / derived values
            "cbc_values":
                extracted_features,

            "extracted_features":
                extracted_features,

            # Detection information
            "detected_fields":
                detected_fields,

            "detected_count":
                len(detected_fields),

            "total_fields":
                len(FEATURE_NAMES),

            "missing_fields":
                missing_fields,

            "extraction_sources":
                extraction_sources,

            # Raw OCR
            "ocr_text":
                raw_ocr_text
        }

        return jsonify(
            response
        ), 200

    except Exception as e:

        print()
        print("=" * 60)
        print("BLOOD PREDICTION ERROR")
        print("=" * 60)

        print(
            str(e)
        )

        traceback.print_exc()

        print("=" * 60)

        return jsonify({

            "success": False,

            "error":
                str(e)

        }), 500


# ============================================================
# ALIAS ENDPOINT
# ============================================================

@app.route(
    "/predict/blood",
    methods=["POST"]
)
def predict_blood_alias():

    return blood_predict()


# ============================================================
# RUN SERVER
# ============================================================

if __name__ == "__main__":

    print()
    print("=" * 60)
    print("MEDISCAN AI BLOOD SERVER")
    print("=" * 60)

    print(
        "Server:"
    )

    print(
        "http://127.0.0.1:5002"
    )

    print()

    print(
        "Blood API:"
    )

    print(
        "http://127.0.0.1:5002/blood/predict"
    )

    print()

    print(
        "Alternative API:"
    )

    print(
        "http://127.0.0.1:5002/predict/blood"
    )

    print("=" * 60)
    print()

    app.run(
    host="0.0.0.0",
    port=5002,
    debug=False
)
    