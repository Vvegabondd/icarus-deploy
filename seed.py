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
    
    print("Inserting data...", flush=True)
    db.users.insert_many([
        {'username': 'senior_john', 'password': 'password123', 'name': 'John Doe'},
        {'username': 'senior_mary', 'password': 'password123', 'name': 'Mary Smith'},
        {'username': 'senior_david', 'password': 'password123', 'name': 'David Jones'},
    ])

    db.caretakers.insert_many([
        {'username': 'nurse_sarah', 'password': 'adminpassword', 'name': 'Nurse Sarah'},
        {'username': 'dr_smith', 'password': 'adminpassword', 'name': 'Dr. Smith'},
    ])
    
    print("Data inserted successfully!", flush=True)

except Exception as e:
    print(f"An error occurred: {e}", file=sys.stderr)
    sys.exit(1)
