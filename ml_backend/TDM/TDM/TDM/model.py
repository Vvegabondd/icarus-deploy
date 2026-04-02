import pandas as pd
from sklearn.preprocessing import MultiLabelBinarizer
from sklearn.ensemble import RandomForestClassifier

# Load dataset
df = pd.read_csv("medical_dataset_500.csv")

# Convert symptoms string → list
df["symptoms"] = df["symptoms"].apply(lambda x: x.split(";"))

# Encode symptoms
mlb = MultiLabelBinarizer()
X = mlb.fit_transform(df["symptoms"])

# Encode disease labels
y = df["disease"]

# Train model
model = RandomForestClassifier()
model.fit(X, y)

# 🔮 Prediction function
def predict(symptoms_input):
    input_encoded = mlb.transform([symptoms_input])
    prediction = model.predict(input_encoded)[0]

    result = df[df["disease"] == prediction].iloc[0]

    return {
        "disease": prediction,
        "medicines": result["medicines"],
        "home_remedies": result["home_remedies"],
        "severity": result["severity"]
    }

# Example
print(predict(["fever", "cough", "fatigue"]))
