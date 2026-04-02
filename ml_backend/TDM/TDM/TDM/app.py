from flask import Flask, request, jsonify
import joblib
import json

app = Flask(__name__)

# Load model, binarizer, and disease mapping globally
try:
    model = joblib.load("model.pkl")
    mlb = joblib.load("mlb.pkl")
    with open("disease_info.json", "r") as f:
        disease_info = json.load(f)
    print("Model and assets loaded successfully!")
except FileNotFoundError:
    print("Warning: Model artifacts not found. Please run train.py first.")
    model = mlb = disease_info = None

@app.route("/", methods=["GET"])
def index():
    return jsonify({
        "status": "active",
        "description": "Disease Symptom Prediction API",
        "usage": "POST to /predict with JSON: {'symptoms': ['fever', 'cough']}"
    })

@app.route("/predict", methods=["POST"])
def predict():
    if not model or not mlb:
        return jsonify({"error": "Model is not initialized on the server."}), 503
    
    data = request.get_json(silent=True)
    if not data or "symptoms" not in data:
        return jsonify({"error": "Missing 'symptoms' field in JSON."}), 400
    
    symptoms_input = data["symptoms"]
    if not isinstance(symptoms_input, list):
        return jsonify({"error": "'symptoms' must be a list of strings."}), 400
        
    if len(symptoms_input) == 0:
        return jsonify({"error": "Please provide at least one symptom."}), 400
        
    try:
        # Transform input symptoms
        input_encoded = mlb.transform([symptoms_input])
    except Exception as e:
        return jsonify({"error": f"Error encoding symptoms: {str(e)}"}), 500

    # Identify unrecognized symptoms
    known_symptoms = set(mlb.classes_)
    unrecognized = [s for s in symptoms_input if s not in known_symptoms]
    
    # Predict
    prediction = model.predict(input_encoded)[0]
    result = disease_info.get(prediction, {
        "medicines": "Consult Doctor",
        "home_remedies": "Rest and Hydration",
        "severity": "Unknown"
    })
    
    response = {
        "disease": prediction,
        "medicines": result["medicines"],
        "home_remedies": result["home_remedies"],
        "severity": result["severity"]
    }
    
    if unrecognized:
        response["unrecognized_symptoms"] = unrecognized
        
    return jsonify(response)

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=True)
