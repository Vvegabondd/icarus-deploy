import pymongo
from pymongo.server_api import ServerApi
import sys

uri = "mongodb+srv://abhigna:abhigna@cluster0.fzutzlh.mongodb.net/abhigna?appName=Cluster0"

try:
    print("Connecting to MongoDB Atlas...", flush=True)
    client = pymongo.MongoClient(uri, server_api=ServerApi('1'), serverSelectionTimeoutMS=5000)
    client.admin.command('ping')
    print("Pinged your deployment. You successfully connected to MongoDB!", flush=True)

    db = client.abhigna

    print("Fetching user details...", flush=True)
    users = list(db.users.find({}, {'_id': 0}))  # Exclude _id for cleaner output
    print("Users:")
    for user in users:
        print(user)

    print("\nFetching caretaker details...", flush=True)
    caretakers = list(db.caretakers.find({}, {'_id': 0}))
    print("Caretakers:")
    for caretaker in caretakers:
        print(caretaker)

except Exception as e:
    print(f"An error occurred: {e}", file=sys.stderr)
    sys.exit(1)