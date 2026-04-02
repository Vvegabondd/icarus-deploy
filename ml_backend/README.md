# ML Backend Setup

## Where to extract your model zip
Extract your trained model zip into this folder:

- TDM

After extraction, ensure your model file is available at:

- TDM/<your_model_file>

The model is now used with symptoms only. If your trained artifact is a text model or sklearn pipeline, it should accept a single string/list of symptoms. The backend will auto-load the first `.pkl`, `.pickle`, `.joblib`, or `.sav` file inside TDM.

If your zip contains nested folders, move the actual pickle model so the final path is exactly:

- ml_backend/model/model.pkl

## Run prediction API
From the ml_backend folder:

1. pip install -r requirements.txt
2. uvicorn app:app --host 127.0.0.1 --port 8000 --reload

The Flutter caretaker prediction feature calls:

- http://127.0.0.1:8000/predict

The request body contains only:

- symptoms

Health check endpoint:

- http://127.0.0.1:8000/health
