from fastapi import FastAPI

app = FastAPI()


@app.get("/")
def home():
    return {"message": "Backend running 🚀"}


@app.post("/predict")
def predict(data: dict):
    # Temporary ML logic for demo deployment.
    return {
        "prediction": "Normal",
        "received": data,
    }
