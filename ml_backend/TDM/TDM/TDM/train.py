import pandas as pd
from sklearn.preprocessing import MultiLabelBinarizer
from sklearn.ensemble import RandomForestClassifier
import joblib
import json

def train():
    print("Loading dataset...")
    df = pd.read_csv("medical_dataset_500.csv")

    print("Preprocessing data...")
    # Convert symptoms string → list
    df["symptoms"] = df["symptoms"].apply(lambda x: x.split(";"))

    # Encode symptoms
    mlb = MultiLabelBinarizer()
    X = mlb.fit_transform(df["symptoms"])

    # Encode disease labels
    y = df["disease"]

    print("Training Random Forest Classifier...")
    model = RandomForestClassifier(n_estimators=100, random_state=42)
    model.fit(X, y)

    print("Saving model and binarizer...")
    joblib.dump(model, "model.pkl")
    joblib.dump(mlb, "mlb.pkl")

    print("Saving disease info mapping...")
    disease_info = {}
    for _, row in df.iterrows():
        disease_info[row["disease"]] = {
            "medicines": row["medicines"],
            "home_remedies": row["home_remedies"],
            "severity": row["severity"]
        }
    
    with open("disease_info.json", "w") as f:
        json.dump(disease_info, f, indent=4)

    print("Training complete! Artifacts saved.")

if __name__ == "__main__":
    train()
