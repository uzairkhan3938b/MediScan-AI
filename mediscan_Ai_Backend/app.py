
from flask import Flask, request, jsonify
from flask_cors import CORS

import tensorflow as tf
import numpy as np
import os

from PIL import Image, UnidentifiedImageError
from tensorflow.keras.applications.mobilenet_v2 import preprocess_input


# ============================================================
# FLASK APP
# ============================================================

app = Flask(__name__)
CORS(app)

# Maximum upload size: 10 MB
app.config["MAX_CONTENT_LENGTH"] = 10 * 1024 * 1024


# ============================================================
# MODEL PATHS
# ============================================================

BASE_DIR = os.path.dirname(os.path.abspath(__file__))

PNEUMONIA_MODEL_PATH = os.path.join(
    BASE_DIR, "model", "mypneumonia_model.keras"
)

FRACTURE_MODEL_PATH = os.path.join(
    BASE_DIR, "model", "fracture_model.keras"
)


# ============================================================
# CHECK MODEL FILES
# ============================================================

for model_path in [PNEUMONIA_MODEL_PATH, FRACTURE_MODEL_PATH]:
    if not os.path.isfile(model_path):
        raise FileNotFoundError(
            f"Model file not found: {model_path}"
        )


# ============================================================
# LOAD MODELS
# ============================================================

pneumonia_model = tf.keras.models.load_model(
    PNEUMONIA_MODEL_PATH
)

fracture_model = tf.keras.models.load_model(
    FRACTURE_MODEL_PATH
)

print("=" * 50)
print("PNEUMONIA MODEL LOADED")
print("Input:", pneumonia_model.input_shape)
print("Output:", pneumonia_model.output_shape)

print("-" * 50)
print("FRACTURE MODEL LOADED")
print("Input:", fracture_model.input_shape)
print("Output:", fracture_model.output_shape)
print("=" * 50)


# ============================================================
# SETTINGS
# ============================================================

IMG_SIZE = 224

PNEUMONIA_THRESHOLD = 0.80
FRACTURE_THRESHOLD = 0.50001


# ============================================================
# IMAGE PREPROCESSING
# ============================================================

def load_rgb_image(file):
    """Load a valid uploaded image and resize it to 224x224."""

    try:
        with Image.open(file) as image:
            image = image.convert("RGB")
            image = image.resize(
                (IMG_SIZE, IMG_SIZE),
                Image.Resampling.BILINEAR
            )
            array = np.asarray(image, dtype=np.float32)

        return array

    except (UnidentifiedImageError, OSError, ValueError) as exc:
        raise ValueError(
            "Invalid or corrupted image. Please upload a valid X-ray image."
        ) from exc


def preprocess_pneumonia_image(file):
    """Preprocessing used for the MobileNetV2 pneumonia model."""

    array = load_rgb_image(file)

    # MobileNetV2 preprocessing: scale pixel values to [-1, 1]
    array = preprocess_input(array)

    return np.expand_dims(array, axis=0)


def preprocess_fracture_image(file):
    """Preprocessing for standard Keras EfficientNetB0 input."""

    array = load_rgb_image(file)

    # Standard Keras EfficientNetB0 includes its own rescaling.
    # Keep input pixel values in the [0, 255] range.
    return np.expand_dims(array, axis=0)


# ============================================================
# COMMON PREDICTION RESPONSE
# ============================================================

def make_prediction_response(
    model, image, threshold, positive_label, negative_label,
    positive_probability_key
):
    output = np.asarray(
        model.predict(image, verbose=0)
    ).reshape(-1)

    if output.size != 1:
        raise ValueError(
            f"Expected one binary prediction, received output shape: "
            f"{model.output_shape}"
        )

    raw_prediction = float(output[0])

    if not np.isfinite(raw_prediction):
        raise ValueError("Model returned an invalid prediction.")

    # This endpoint expects a sigmoid output representing
    # the positive class probability.
    if raw_prediction < 0.0 or raw_prediction > 1.0:
        raise ValueError(
            "Model output is outside [0, 1]. "
            "Check whether the model uses a sigmoid output."
        )

    positive_probability = raw_prediction
    negative_probability = 1.0 - raw_prediction

    if raw_prediction >= threshold:
        result = positive_label
        confidence = positive_probability * 100
    else:
        result = negative_label
        confidence = negative_probability * 100

    response = {
        "prediction": result,
        "confidence": round(float(confidence), 2),
        "normal_probability": round(float(negative_probability), 4),
        positive_probability_key: round(
            float(positive_probability), 4
        ),
        "raw_prediction": round(raw_prediction, 4)
    }

    print("-" * 50)
    print("Prediction:", result)
    print("Confidence:", round(float(confidence), 2), "%")
    print("Raw prediction:", round(raw_prediction, 4))
    print("-" * 50)

    return response


# ============================================================
# HOME
# ============================================================

@app.route("/", methods=["GET"])
def home():
    return jsonify({
        "message": "MediScan AI X-Ray Server Running",
        "endpoints": [
            "/predict/pneumonia",
            "/predict/fracture"
        ]
    })


# ============================================================
# PNEUMONIA PREDICTION
# ============================================================

@app.route("/predict/pneumonia", methods=["POST"])
def predict_pneumonia():
    try:
        if "image" not in request.files:
            return jsonify({
                "error": "No image uploaded. Use the 'image' field."
            }), 400

        image = preprocess_pneumonia_image(
            request.files["image"]
        )

        response = make_prediction_response(
            model=pneumonia_model,
            image=image,
            threshold=PNEUMONIA_THRESHOLD,
            positive_label="Pneumonia",
            negative_label="Normal",
            positive_probability_key="pneumonia_probability"
        )

        return jsonify(response), 200

    except ValueError as exc:
        return jsonify({"error": str(exc)}), 400

    except Exception:
        app.logger.exception("Pneumonia prediction failed")
        return jsonify({
            "error": "Pneumonia prediction failed. Check the backend logs."
        }), 500


# ============================================================
# FRACTURE PREDICTION
# ============================================================

@app.route("/predict/fracture", methods=["POST"])
def predict_fracture():
    try:
        if "image" not in request.files:
            return jsonify({
                "error": "No image uploaded. Use the 'image' field."
            }), 400

        image = preprocess_fracture_image(
            request.files["image"]
        )

        response = make_prediction_response(
            model=fracture_model,
            image=image,
            threshold=FRACTURE_THRESHOLD,
            positive_label="Fracture",
            negative_label="No Fracture",
            positive_probability_key="fracture_probability"
        )

        return jsonify(response), 200

    except ValueError as exc:
        return jsonify({"error": str(exc)}), 400

    except Exception:
        app.logger.exception("Fracture prediction failed")
        return jsonify({
            "error": "Fracture prediction failed. Check the backend logs."
        }), 500


# ============================================================
# RUN SERVER
# ============================================================

if __name__ == "__main__":
    app.run(
        host="0.0.0.0",
        port=5000,
        debug=False
    )

