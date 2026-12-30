from flask import Flask, request, jsonify
from flask_cors import CORS

import tensorflow as tf
import numpy as np

from PIL import Image, ImageOps, UnidentifiedImageError

import os
import traceback


# ============================================================
# FLASK APP
# ============================================================

app = Flask(__name__)
CORS(app)

# Maximum uploaded ECG image size: 15 MB
app.config["MAX_CONTENT_LENGTH"] = 15 * 1024 * 1024


# ============================================================
# BASE DIRECTORY
# ============================================================

BASE_DIR = os.path.dirname(os.path.abspath(__file__))


# ============================================================
# ECG MODEL PATH
#
# Use the BEST checkpoint compared in Google Colab.
# Place this file in the backend's model folder:
# model/best_ecg_efficientnetb0.keras
# ============================================================

MODEL_PATH = os.path.join(
    BASE_DIR,
    "model",
    "best_ecg_efficientnetb0.keras"
)


# ============================================================
# CHECK MODEL
# ============================================================

if not os.path.isfile(MODEL_PATH):
    raise FileNotFoundError(
        "ECG model not found. Expected model file at:\n"
        f"{MODEL_PATH}\n"
        "Copy best_ecg_efficientnetb0.keras into the backend's model folder."
    )


# ============================================================
# LOAD ECG MODEL
# ============================================================

print("\n" + "=" * 60)
print("MEDISCAN AI - ECG MODEL")
print("=" * 60)
print("Loading BEST ECG EfficientNetB0 model...")

model = tf.keras.models.load_model(
    MODEL_PATH,
    compile=False
)

print("\nECG MODEL LOADED SUCCESSFULLY")
print("Model:", MODEL_PATH)
print("Input Shape:", model.input_shape)
print("Output Shape:", model.output_shape)
print("=" * 60)


# ============================================================
# MODEL SETTINGS
# ============================================================

IMG_SIZE = 224
THRESHOLD = 0.50

# Training labels from the Colab notebook:
# 0 = NORMAL
# 1 = ABNORMAL
# The sigmoid output is therefore ABNORMAL probability.


# ============================================================
# VERIFY MODEL INPUT / OUTPUT
# ============================================================

if model.output_shape[-1] != 1:
    raise ValueError(
        "Expected a binary ECG model with one output neuron. "
        f"Received output shape: {model.output_shape}"
    )

expected_input_shape = (None, IMG_SIZE, IMG_SIZE, 3)
if tuple(model.input_shape) != expected_input_shape:
    raise ValueError(
        "Unexpected ECG model input shape. "
        f"Expected {expected_input_shape}, received {model.input_shape}."
    )


# ============================================================
# ECG IMAGE PREPROCESSING
#
# This matches the preprocessing in the supplied Colab
# training / prediction notebook:
# 1. Correct EXIF orientation
# 2. Convert to RGB
# 3. Preserve aspect ratio using thumbnail()
# 4. Resize with LANCZOS (do not stretch)
# 5. Paste centered on a white 224 x 224 canvas
# 6. Keep float32 pixel values in the 0-255 range
# ============================================================

def preprocess_ecg_image(image_file):
    try:
        with Image.open(image_file.stream) as source:
            # Correct camera / EXIF orientation.
            img = ImageOps.exif_transpose(source)

            # Convert to RGB.
            img = img.convert("RGB")

            # Preserve aspect ratio, exactly as in Colab.
            img.thumbnail(
                (IMG_SIZE, IMG_SIZE),
                Image.Resampling.LANCZOS
            )

            # Create a white square canvas.
            canvas = Image.new(
                "RGB",
                (IMG_SIZE, IMG_SIZE),
                (255, 255, 255)
            )

            # Center the resized image.
            x = (IMG_SIZE - img.width) // 2
            y = (IMG_SIZE - img.height) // 2
            canvas.paste(img, (x, y))

            # Convert to NumPy float32; keep values in [0, 255].
            img_array = np.asarray(
                canvas,
                dtype=np.float32
            )

        # Add batch dimension: (1, 224, 224, 3).
        image_batch = np.expand_dims(img_array, axis=0)

        return image_batch

    except (UnidentifiedImageError, OSError, ValueError) as exc:
        raise ValueError(
            "Uploaded file is not a valid or readable ECG image."
        ) from exc


# ============================================================
# HOME ROUTE
# ============================================================

@app.route("/", methods=["GET"])
def home():
    return jsonify({
        "success": True,
        "message": "MediScan AI ECG Server Running",
        "model": "EfficientNetB0",
        "status": "Ready"
    }), 200


# ============================================================
# HEALTH CHECK
# ============================================================

@app.route("/health", methods=["GET"])
def health():
    return jsonify({
        "success": True,
        "model_loaded": model is not None,
        "message": "ECG AI service is healthy"
    }), 200


# ============================================================
# ECG PREDICTION API
# ============================================================

@app.route("/ecg/predict", methods=["POST"])
def predict_ecg():
    try:
        # ----------------------------------------------------
        # CHECK IMAGE
        # ----------------------------------------------------

        if "image" not in request.files:
            return jsonify({
                "success": False,
                "error": "No ECG image uploaded. Use the 'image' field."
            }), 400

        image_file = request.files["image"]

        if image_file.filename == "":
            return jsonify({
                "success": False,
                "error": "Empty image filename"
            }), 400

        # ----------------------------------------------------
        # PREPROCESS USING THE SAME COLAB PIPELINE
        # ----------------------------------------------------

        image_batch = preprocess_ecg_image(image_file)

        print("\n" + "-" * 55)
        print("NEW ECG PREDICTION REQUEST")
        print("Image:", image_file.filename)
        print("Input shape:", image_batch.shape)
        print("Input dtype:", image_batch.dtype)
        print(
            "Input pixel range:",
            float(np.min(image_batch)),
            "to",
            float(np.max(image_batch))
        )

        # ----------------------------------------------------
        # MODEL PREDICTION
        # ----------------------------------------------------

        model_output = model.predict(
            image_batch,
            verbose=0
        )

        raw_prediction = float(
            np.asarray(model_output).reshape(-1)[0]
        )

        # ----------------------------------------------------
        # VALIDATE MODEL OUTPUT
        # ----------------------------------------------------

        if not np.isfinite(raw_prediction):
            raise ValueError("Model returned an invalid prediction.")

        if not 0.0 <= raw_prediction <= 1.0:
            raise ValueError(
                "Model output is outside the expected sigmoid probability range."
            )

        # ----------------------------------------------------
        # CLASS PROBABILITIES
        #
        # Class 0 = NORMAL
        # Class 1 = ABNORMAL
        # ----------------------------------------------------

        abnormal_probability = raw_prediction
        normal_probability = 1.0 - raw_prediction

        # ----------------------------------------------------
        # CLASSIFICATION
        # ----------------------------------------------------

        if raw_prediction >= THRESHOLD:
            prediction = "Abnormal"
            confidence = abnormal_probability * 100.0
        else:
            prediction = "Normal"
            confidence = normal_probability * 100.0

        print("Raw prediction (abnormal probability):", round(raw_prediction, 6))
        print("Normal probability:", round(normal_probability * 100.0, 2), "%")
        print("Abnormal probability:", round(abnormal_probability * 100.0, 2), "%")
        print("Prediction:", prediction)
        print("Confidence:", round(confidence, 2), "%")
        print("-" * 55)

        # ----------------------------------------------------
        # JSON RESPONSE (same fields as the original API)
        # ----------------------------------------------------

        return jsonify({
            "success": True,
            "prediction": prediction,
            "confidence": round(float(confidence), 2),
            "normal_probability": round(float(normal_probability), 4),
            "abnormal_probability": round(float(abnormal_probability), 4),
            "raw_prediction": round(float(raw_prediction), 4)
        }), 200

    except ValueError as exc:
        return jsonify({
            "success": False,
            "error": str(exc)
        }), 400

    except Exception as exc:
        print("\nECG PREDICTION ERROR")
        traceback.print_exc()

        return jsonify({
            "success": False,
            "error": str(exc)
        }), 500


# ============================================================
# FILE SIZE ERROR
# ============================================================

@app.errorhandler(413)
def file_too_large(error):
    return jsonify({
        "success": False,
        "error": "Image file is too large. Maximum size is 15 MB."
    }), 413


# ============================================================
# RUN SERVER
# ============================================================

if __name__ == "__main__":
    print("\nStarting MediScan AI ECG Server...")

    app.run(
        host="0.0.0.0",
        port=5001,
        debug=False
    )
