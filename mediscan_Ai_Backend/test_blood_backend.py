import json
import tkinter as tk
from tkinter import filedialog, messagebox
import requests


# ============================================================
# BLOOD BACKEND TESTER
# ============================================================
# Make sure your Flask blood backend is already running on:
# http://127.0.0.1:5002
#
# Expected endpoint:
# POST http://127.0.0.1:5002/predict/blood
#
# This tool:
# 1. Lets you select a blood report image
# 2. Sends it directly to Flask
# 3. Prints the COMPLETE backend response
# 4. Verifies prediction, confidence, OCR and CBC values
# ============================================================

API_URL = "http://127.0.0.1:5002/predict/blood"


def select_and_test():
    file_path = filedialog.askopenfilename(
        title="Select CBC Blood Report",
        filetypes=[
            ("Image Files", "*.png *.jpg *.jpeg *.webp"),
            ("PNG", "*.png"),
            ("JPG/JPEG", "*.jpg *.jpeg"),
            ("All Files", "*.*"),
        ],
    )

    if not file_path:
        return

    print("\n" + "=" * 70)
    print("BLOOD BACKEND TEST")
    print("=" * 70)
    print("Image:", file_path)
    print("API:", API_URL)
    print("\nSending image to Flask backend...\n")

    try:
        with open(file_path, "rb") as image_file:
            files = {
                "image": (
                    file_path.split("/")[-1].split("\\")[-1],
                    image_file,
                    "image/jpeg",
                )
            }

            response = requests.post(
                API_URL,
                files=files,
                timeout=120,
            )

        print("HTTP STATUS:", response.status_code)
        print("-" * 70)

        # --------------------------------------------------------
        # PRINT RAW RESPONSE
        # --------------------------------------------------------

        print("RAW SERVER RESPONSE:")
        print(response.text)
        print("-" * 70)

        # --------------------------------------------------------
        # DECODE JSON
        # --------------------------------------------------------

        try:
            data = response.json()
        except Exception:
            print("RESULT: FAIL")
            print("The backend did NOT return valid JSON.")
            print("This means we need to inspect the Flask backend.")
            messagebox.showerror(
                "Backend Test Failed",
                "Backend did not return valid JSON.\n\n"
                "Check the terminal for the complete response.",
            )
            return

        print("\nPARSED JSON:")
        print(json.dumps(data, indent=4, ensure_ascii=False))

        # --------------------------------------------------------
        # HTTP STATUS CHECK
        # --------------------------------------------------------

        if response.status_code != 200:
            print("\nRESULT: FAIL")
            print("Backend returned an HTTP error.")

            error = data.get("error") if isinstance(data, dict) else None

            if error:
                print("Backend error:", error)

            messagebox.showerror(
                "Backend Error",
                f"HTTP {response.status_code}\n\n"
                f"{error or 'See terminal for details.'}",
            )
            return

        if not isinstance(data, dict):
            print("\nRESULT: FAIL")
            print("JSON response is not an object/map.")
            return

        # --------------------------------------------------------
        # CHECK PREDICTION
        # --------------------------------------------------------

        prediction = data.get("prediction")
        confidence = data.get("confidence")
        probabilities = data.get("probabilities")
        cbc_values = data.get("cbc_values")
        ocr_text = data.get("ocr_text")

        print("\n" + "=" * 70)
        print("VERIFICATION")
        print("=" * 70)

        print("\n[1] PREDICTION")
        print("    Value:", prediction)

        if prediction is None:
            print("    STATUS: FAIL - 'prediction' is missing")
        else:
            print("    STATUS: OK")

        # --------------------------------------------------------
        # CHECK CONFIDENCE
        # --------------------------------------------------------

        print("\n[2] CONFIDENCE")
        print("    Value:", confidence)

        if confidence is None:
            print("    STATUS: FAIL - 'confidence' is missing")
        else:
            print("    STATUS: OK")

        # --------------------------------------------------------
        # CHECK PROBABILITIES
        # --------------------------------------------------------

        print("\n[3] PROBABILITIES")
        print("    Value:", probabilities)

        if not isinstance(probabilities, dict):
            print("    STATUS: FAIL - 'probabilities' missing or not a JSON object")
        elif not probabilities:
            print("    STATUS: WARNING - probabilities object is empty")
        else:
            print("    STATUS: OK")
            for key, value in probabilities.items():
                print(f"        {key}: {value}")

        # --------------------------------------------------------
        # CHECK CBC VALUES
        # --------------------------------------------------------

        expected_cbc = [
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
            "PCT",
        ]

        print("\n[4] CBC VALUES")

        if not isinstance(cbc_values, dict):
            print("    STATUS: FAIL")
            print("    'cbc_values' is missing or is not a JSON object.")
            print("    Flutter will therefore show N/A for the CBC fields.")
        elif not cbc_values:
            print("    STATUS: FAIL")
            print("    'cbc_values' is EMPTY.")
            print("    This is the likely reason Flutter shows N/A.")
        else:
            print("    STATUS: OK - CBC object contains data")
            print("\n    Extracted values:")

            found_count = 0

            for key in expected_cbc:
                value = cbc_values.get(key)

                if value is not None and str(value).strip() != "":
                    print(f"        {key:6} = {value}")
                    found_count += 1
                else:
                    print(f"        {key:6} = MISSING")

            print(
                f"\n    CBC fields found: {found_count}/{len(expected_cbc)}"
            )

        # --------------------------------------------------------
        # CHECK OCR
        # --------------------------------------------------------

        print("\n[5] OCR TEXT")

        if ocr_text is None:
            print("    STATUS: FAIL - 'ocr_text' is missing")
        elif not str(ocr_text).strip():
            print("    STATUS: FAIL - OCR text is EMPTY")
            print("    OCR is probably not extracting the report text.")
        else:
            print("    STATUS: OK")
            print("\n    OCR PREVIEW:")
            print("    " + str(ocr_text)[:1500].replace("\n", "\n    "))

        # --------------------------------------------------------
        # FINAL DIAGNOSIS
        # --------------------------------------------------------

        print("\n" + "=" * 70)
        print("FINAL DIAGNOSIS")
        print("=" * 70)

        cbc_ok = isinstance(cbc_values, dict) and bool(cbc_values)
        ocr_ok = ocr_text is not None and bool(str(ocr_text).strip())
        prediction_ok = prediction is not None

        if not prediction_ok:
            print("PROBLEM: Prediction is not being returned by backend.")
        elif not ocr_ok:
            print("PROBLEM: OCR text is empty/missing.")
            print("NEXT: Check OCR implementation in Flask backend.")
        elif not cbc_ok:
            print("PROBLEM: CBC extraction is empty/missing.")
            print("NEXT: Check OCR-to-CBC parsing/extraction logic in Flask backend.")
        else:
            print("CBC extraction: WORKING")
            print("OCR extraction: WORKING")
            print("Prediction response: WORKING")
            print("\nBackend is returning the required data.")
            print("If Flutter still shows N/A, then Flutter JSON mapping is the issue.")

        print("=" * 70 + "\n")

        messagebox.showinfo(
            "Backend Test Complete",
            "Test completed.\n\n"
            "Check the terminal window for the complete verification "
            "and the actual CBC/OCR values.",
        )

    except requests.exceptions.ConnectionError:
        print("\nRESULT: CONNECTION FAILED")
        print("Could not connect to:", API_URL)
        print("\nMake sure Flask is running on port 5002.")

        messagebox.showerror(
            "Connection Failed",
            "Could not connect to Flask.\n\n"
            "Make sure your blood backend is running on:\n"
            "http://127.0.0.1:5002",
        )

    except requests.exceptions.Timeout:
        print("\nRESULT: TIMEOUT")
        print("The backend took longer than 120 seconds.")

        messagebox.showerror(
            "Timeout",
            "Backend took too long to respond.\n\n"
            "Check the Flask terminal for errors.",
        )

    except Exception as e:
        print("\nUNEXPECTED ERROR:")
        print(repr(e))

        messagebox.showerror(
            "Test Error",
            f"Unexpected error:\n\n{e}",
        )


# ============================================================
# SIMPLE TEST WINDOW
# ============================================================

root = tk.Tk()
root.title("MediScan AI - Blood Backend Tester")
root.geometry("520x300")
root.resizable(False, False)

title = tk.Label(
    root,
    text="MediScan AI",
    font=("Segoe UI", 22, "bold"),
)

title.pack(pady=(35, 5))

subtitle = tk.Label(
    root,
    text="Blood Report Backend Verification",
    font=("Segoe UI", 13),
)

subtitle.pack(pady=(0, 10))

info = tk.Label(
    root,
    text=(
        "Make sure Flask is running on port 5002.\n"
        "Then select the same CBC report image you used in Flutter."
    ),
    font=("Segoe UI", 10),
    justify="center",
)

info.pack(pady=10)

button = tk.Button(
    root,
    text="SELECT BLOOD REPORT & TEST",
    command=select_and_test,
    font=("Segoe UI", 11, "bold"),
    padx=20,
    pady=12,
)

button.pack(pady=20)

endpoint = tk.Label(
    root,
    text=API_URL,
    font=("Consolas", 9),
)

endpoint.pack()

root.mainloop()
