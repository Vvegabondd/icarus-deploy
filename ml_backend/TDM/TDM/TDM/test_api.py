import urllib.request
import json

def predict(symptoms):
    url = "http://localhost:5000/predict"
    data = json.dumps({"symptoms": symptoms}).encode("utf-8")
    req = urllib.request.Request(url, data=data, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req) as resp:
        return json.loads(resp.read().decode("utf-8"))

test_cases = [
    ["fever", "cough", "fatigue"],
    ["headache", "nausea", "vomiting"],
    ["chest pain", "shortness of breath"],
    ["rash", "itching", "swelling"],
    ["back pain", "muscle ache", "stiffness"],
]

print("=" * 60)
for symptoms in test_cases:
    print(f"\n[Symptoms]: {', '.join(symptoms)}")
    result = predict(symptoms)
    print(f"   Disease      : {result.get('disease')}")
    print(f"   Severity     : {result.get('severity')}")
    print(f"   Medicines    : {result.get('medicines')}")
    print(f"   Home Remedies: {result.get('home_remedies')}")
    if result.get("unrecognized_symptoms"):
        print(f"   [WARN] Unrecognized: {result.get('unrecognized_symptoms')}")
print("\n" + "=" * 60)
