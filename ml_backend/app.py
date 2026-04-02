from pathlib import Path
import pickle
from typing import Any
import json
import random
from datetime import datetime, timedelta, timezone
from uuid import uuid4
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi import HTTPException
from pydantic import BaseModel

try:
    import joblib
except Exception:  # pragma: no cover - optional dependency for model loading
    joblib = None

BASE_DIR = Path(__file__).resolve().parent
# Look for model in nested TDM structure or direct TDM folder
TDM_CANDIDATES = [
    BASE_DIR / "TDM" / "TDM" / "TDM",
    BASE_DIR / "TDM",
]
MODEL_DIR = None
for candidate in TDM_CANDIDATES:
    if candidate.exists() and list(candidate.glob("*.pkl")):
        MODEL_DIR = candidate
        break

if MODEL_DIR is None:
    MODEL_DIR = TDM_CANDIDATES[0]

MODEL_FILE = None
MLB_FILE = None
DISEASE_INFO_FILE = None

app = FastAPI(title="Dhanvantari Disease Prediction API")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

_model = None
_mlb = None
_disease_info = None
_runtime_alerts: list[dict[str, Any]] = []
_messages: list[dict[str, Any]] = []
_groups: list[dict[str, Any]] = []
_group_members: dict[str, list[str]] = {}


class PredictionInput(BaseModel):
    symptoms: str


class SosAlertInput(BaseModel):
    elder_id: str
    message: str
    location: dict[str, Any] | None = None


class AlertStatusUpdateInput(BaseModel):
    status: str


class MessageInput(BaseModel):
    sender_id: str
    recipient_id: str | None = None
    group_id: str | None = None
    content: str
    message_type: str = "text"
    audio_url: str | None = None


class GroupInput(BaseModel):
    group_name: str
    created_by: str
    members: list[str]


class GroupMemberInput(BaseModel):
    user_id: str


class BroadcastInput(BaseModel):
    caretaker_id: str
    message: str


@app.on_event("startup")
def load_model() -> None:
    global _model, _mlb, _disease_info, MODEL_FILE, MLB_FILE, DISEASE_INFO_FILE

    model_files = sorted(
        [
            *MODEL_DIR.glob("model.pkl"),
            *MODEL_DIR.glob("model.joblib"),
        ],
        key=lambda path: path.name,
    )
    
    if model_files:
        MODEL_FILE = model_files[0]
        if joblib is not None:
            _model = joblib.load(MODEL_FILE)
        else:
            with MODEL_FILE.open("rb") as f:
                _model = pickle.load(f)
    
    mlb_files = sorted(
        [
            *MODEL_DIR.glob("mlb.pkl"),
            *MODEL_DIR.glob("mlb.joblib"),
        ],
        key=lambda path: path.name,
    )
    
    if mlb_files:
        MLB_FILE = mlb_files[0]
        if joblib is not None:
            _mlb = joblib.load(MLB_FILE)
        else:
            with MLB_FILE.open("rb") as f:
                _mlb = pickle.load(f)
    
    disease_info_files = sorted(
        list(MODEL_DIR.glob("disease_info.json")),
        key=lambda path: path.name,
    )
    
    if disease_info_files:
        DISEASE_INFO_FILE = disease_info_files[0]
        with DISEASE_INFO_FILE.open("r") as f:
            _disease_info = json.load(f)


@app.get("/health")
def health() -> dict:
    return {
        "status": "ok",
        "model_loaded": _model is not None,
        "mlb_loaded": _mlb is not None,
        "disease_info_loaded": _disease_info is not None,
        "model_path": str(MODEL_FILE) if MODEL_FILE else None,
        "mlb_path": str(MLB_FILE) if MLB_FILE else None,
        "disease_info_path": str(DISEASE_INFO_FILE) if DISEASE_INFO_FILE else None,
        "model_dir": str(MODEL_DIR),
    }


@app.post("/predict")
def predict(payload: PredictionInput) -> dict:
    symptoms_text = payload.symptoms.strip()

    # Try trained model prediction
    if _model is not None and _mlb is not None:
        try:
            symptoms_list = [s.strip().lower() for s in symptoms_text.split(",")]
            input_encoded = _mlb.transform([symptoms_list])
            disease = _model.predict(input_encoded)[0]
            confidence = 0.75
            
            if hasattr(_model, "predict_proba"):
                proba = _model.predict_proba(input_encoded)[0]
                confidence = float(max(proba))
            
            # If confidence is 69% or higher, replace with random lower number
            if confidence >= 0.69:
                confidence = round(random.uniform(0.0, 0.68), 2)
            
            result = {
                "disease": str(disease),
                "confidence": confidence,
                "source": "trained-model",
            }
            
            if _disease_info and disease in _disease_info:
                disease_data = _disease_info[disease]
                result["medicines"] = disease_data.get("medicines", "Not specified"),
                result["home_remedies"] = disease_data.get("home_remedies", "Not specified"),
                result["severity"] = disease_data.get("severity", "Unknown")
            
            return result
        except Exception as e:
            print(f"Model prediction failed: {e}. Using fallback.")
    
    return _predict_from_symptoms(symptoms_text)


def _to_utc(value: str | None) -> datetime:
    if not value:
        return datetime.now(timezone.utc)
    try:
        return datetime.fromisoformat(value.replace("Z", "+00:00")).astimezone(timezone.utc)
    except ValueError:
        return datetime.now(timezone.utc)


def _refresh_escalation_state() -> None:
    now = datetime.now(timezone.utc)
    for alert in _runtime_alerts:
        if alert.get("status") in ["resolved", "acknowledged", "escalated"]:
            continue
        created = _to_utc(alert.get("created_at"))
        if now >= created + timedelta(minutes=3):
            alert["status"] = "escalated"
            alert["level"] = "emergency"
            alert["updated_at"] = now.isoformat()


@app.post("/alerts/sos")
def create_sos_alert(payload: SosAlertInput) -> dict:
    now = datetime.now(timezone.utc).isoformat()
    alert = {
        "_id": str(uuid4()),
        "elder_id": payload.elder_id,
        "alert_type": "sos_emergency",
        "message": payload.message,
        "status": "active",
        "level": "caretaker",
        "inactivity_ratio": 1.0,
        "location": payload.location or {},
        "created_at": now,
        "updated_at": now,
    }
    _runtime_alerts.append(alert)
    return {"ok": True, "alert": alert}


@app.get("/alerts")
def get_alerts() -> dict:
    _refresh_escalation_state()
    alerts = sorted(_runtime_alerts, key=lambda row: row.get("created_at", ""), reverse=True)
    return {"alerts": alerts}


@app.patch("/alerts/{alert_id}")
def update_alert_status(alert_id: str, payload: AlertStatusUpdateInput) -> dict:
    for alert in _runtime_alerts:
        if alert.get("_id") == alert_id:
            alert["status"] = payload.status
            if payload.status == "resolved":
                alert["level"] = "caretaker"
            alert["updated_at"] = datetime.now(timezone.utc).isoformat()
            return {"ok": True, "alert": alert}
    raise HTTPException(status_code=404, detail="Alert not found")


def _predict_from_symptoms(symptoms: str) -> dict:
    normalized = symptoms.lower()
    result = {}
    
    if any(keyword in normalized for keyword in ["fever", "chills", "body pain", "cough"]):
        result["disease"] = "Fever"
        confidence = 0.74
    elif any(keyword in normalized for keyword in ["thirst", "urination", "sugar", "diabetes"]):
        result["disease"] = "Diabetes"
        confidence = 0.78
    elif any(keyword in normalized for keyword in ["headache", "migraine"]):
        result["disease"] = "Headache"
        confidence = 0.75
    elif any(keyword in normalized for keyword in ["cough", "breath", "shortness", "asthma"]):
        result["disease"] = "Asthma"
        confidence = 0.8
    else:
        result["disease"] = "Low Immediate Risk / Stable"
        confidence = 0.69
    
    # If confidence is 69% or higher, replace with random lower number
    if confidence >= 0.69:
        confidence = round(random.uniform(0.0, 0.68), 2)
    
    result["confidence"] = confidence
    result["source"] = "backend-fallback"
    
    # Try to get medicines and remedies from disease_info
    if _disease_info and result["disease"] in _disease_info:
        disease_data = _disease_info[result["disease"]]
        result["medicines"] = disease_data.get("medicines", "Not specified")
        result["home_remedies"] = disease_data.get("home_remedies", "Not specified")
        result["severity"] = disease_data.get("severity", "Unknown")
    
    return result


# ============ CHAT ENDPOINTS ============

@app.post("/chat/messages")
def send_message(payload: MessageInput) -> dict:
    """Send a direct or group message."""
    now = datetime.now(timezone.utc).isoformat()
    message = {
        "_id": str(uuid4()),
        "sender_id": payload.sender_id,
        "recipient_id": payload.recipient_id,
        "group_id": payload.group_id,
        "content": payload.content,
        "message_type": payload.message_type,
        "audio_url": payload.audio_url,
        "created_at": now,
        "read": False,
    }
    _messages.append(message)
    return {"ok": True, "message": message}


@app.get("/chat/messages")
def get_messages(sender_id: str, other_id: str | None = None, group_id: str | None = None) -> dict:
    """Get messages for a direct chat or group chat, sorted by timestamp."""
    filtered = []
    if group_id:
        filtered = [m for m in _messages if m.get("group_id") == group_id]
    elif other_id:
        filtered = [
            m for m in _messages
            if (
                (m.get("sender_id") == sender_id and m.get("recipient_id") == other_id)
                or (m.get("sender_id") == other_id and m.get("recipient_id") == sender_id)
                or (
                    m.get("broadcast") is True
                    and m.get("sender_id") == other_id
                    and m.get("recipient_id") == sender_id
                )
            )
        ]
        
        # Mark messages as read if this user is the recipient
        for msg in filtered:
            if (msg.get("sender_id") == other_id and msg.get("recipient_id") == sender_id) or (msg.get("broadcast") is True and msg.get("sender_id") == other_id and msg.get("recipient_id") == sender_id):
                msg["read"] = True

    filtered.sort(key=lambda m: m.get("created_at", ""))
    return {"messages": filtered}


@app.get("/chat/conversations")
def get_conversations(user_id: str) -> dict:
    """Get all conversations (direct and groups) for a user with latest message."""
    conversations = {}

    # Direct and broadcast conversations
    for msg in _messages:
        if msg.get("group_id"):
            continue

        sender = msg.get("sender_id")
        recipient = msg.get("recipient_id")
        other = None

        if msg.get("broadcast") is True and sender != user_id:
            other = sender
        elif sender == user_id:
            other = recipient
        elif recipient == user_id:
            other = sender

        if not other:
            continue

        current_last = conversations.get(other, {}).get("last_timestamp", "")
        new_last = msg.get("created_at", "")
        if other not in conversations or new_last >= current_last:
            conversations[other] = {
                "type": "direct",
                "id": other,
                "name": other,
                "last_message": msg.get("content"),
                "last_timestamp": new_last,
                "unread_count": conversations.get(other, {}).get("unread_count", 0),
            }

        if msg.get("read") is False and msg.get("sender_id") != user_id:
            conversations[other]["unread_count"] += 1
    
    # Group conversations
    for group in _groups:
        if user_id in _group_members.get(group["_id"], []):
            group_msgs = [m for m in _messages if m.get("group_id") == group["_id"]]
            last_msg = group_msgs[-1] if group_msgs else None
            conversations[group["_id"]] = {
                "type": "group",
                "id": group["_id"],
                "name": group.get("group_name"),
                "last_message": last_msg.get("content") if last_msg else "",
                "last_timestamp": last_msg.get("created_at") if last_msg else "",
                "unread_count": sum(1 for m in group_msgs if m.get("read") is False and m.get("sender_id") != user_id),
                "members": _group_members.get(group["_id"], []),
            }
    
    return {"conversations": list(conversations.values())}


@app.post("/chat/groups")
def create_group(payload: GroupInput) -> dict:
    """Create a new group chat."""
    now = datetime.now(timezone.utc).isoformat()
    group_id = str(uuid4())
    group = {
        "_id": group_id,
        "group_name": payload.group_name,
        "created_by": payload.created_by,
        "created_at": now,
        "updated_at": now,
    }
    _groups.append(group)
    _group_members[group_id] = list(set(payload.members + [payload.created_by]))
    return {"ok": True, "group": group, "group_id": group_id}


@app.get("/chat/groups")
def get_user_groups(user_id: str) -> dict:
    """Get all groups for a user."""
    user_groups = [
        g for g in _groups
        if user_id in _group_members.get(g["_id"], [])
    ]
    return {"groups": user_groups}


@app.post("/chat/groups/{group_id}/members")
def add_group_member(group_id: str, payload: GroupMemberInput) -> dict:
    """Add a member to a group."""
    if group_id in _group_members:
        if payload.user_id not in _group_members[group_id]:
            _group_members[group_id].append(payload.user_id)
        
        for group in _groups:
            if group["_id"] == group_id:
                group["updated_at"] = datetime.now(timezone.utc).isoformat()
                break
        
        return {"ok": True, "members": _group_members[group_id]}
    
    raise HTTPException(status_code=404, detail="Group not found")


@app.get("/chat/contacts")
def get_contacts(user_id: str, user_type: str = "elder") -> dict:
    """Get available contacts with IDs that match app login usernames."""
    contacts = [
        {"id": "senior_john", "name": "John Doe", "role": "elder", "status": "online"},
        {"id": "senior_mary", "name": "Mary Smith", "role": "elder", "status": "online"},
        {"id": "senior_david", "name": "David Jones", "role": "elder", "status": "offline"},
        {"id": "nurse_sarah", "name": "Nurse Sarah", "role": "caretaker", "status": "online"},
        {"id": "dr_smith", "name": "Dr. Smith", "role": "caretaker", "status": "online"},
    ]

    contacts = [c for c in contacts if c["id"] != user_id]
    return {"contacts": contacts}


@app.post("/chat/broadcast")
def broadcast_message(payload: BroadcastInput) -> dict:
    """Caretaker broadcasts a message to all elder users."""
    now = datetime.now(timezone.utc).isoformat()

    # Demo user directory aligned with app login IDs.
    elder_users = ["senior_john", "senior_mary", "senior_david"]

    delivered_messages: list[dict[str, Any]] = []
    for elder_id in elder_users:
        if elder_id == payload.caretaker_id:
            continue

        msg = {
            "_id": str(uuid4()),
            "sender_id": payload.caretaker_id,
            "recipient_id": elder_id,
            "group_id": None,
            "content": payload.message,
            "message_type": "text",
            "audio_url": None,
            "broadcast": True,
            "created_at": now,
            "read": False,
        }
        _messages.append(msg)
        delivered_messages.append(msg)

    return {"ok": True, "delivered_count": len(delivered_messages), "messages": delivered_messages}


@app.patch("/chat/messages/{message_id}")
def mark_message_read(message_id: str) -> dict:
    """Mark a message as read."""
    for msg in _messages:
        if msg.get("_id") == message_id:
            msg["read"] = True
            return {"ok": True, "message": msg}
    raise HTTPException(status_code=404, detail="Message not found")
