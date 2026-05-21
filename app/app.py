from flask import Flask
import os

app = Flask(__name__)

@app.route("/")
def home():
    return f"Hello from sandbox environment: {os.getenv('ENV_ID')}"

@app.route("/health")
def health():
    return {"status": "ok", "env": os.getenv("ENV_ID")}

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
