from flask import Flask, request, jsonify
import os, json, subprocess, time

app = Flask(__name__)

ENVS_DIR = "/envs"
LOGS_DIR = "/logs"

@app.route("/envs", methods=["POST"])
def create_env():
    data = request.json or {}
    name = data.get("name")
    ttl = data.get("ttl", 1800)

    if not name:
        return jsonify({"error": "name is required"}), 400

    result = subprocess.check_output(
        ["bash", "/platform/create_env.sh", name, str(ttl)]
    )

    return jsonify({"message": result.decode()}), 201


@app.route("/envs", methods=["GET"])
def list_envs():
    envs = []

    if not os.path.exists(ENVS_DIR):
        return jsonify({"error": "envs directory not found"}), 500

    for f in os.listdir(ENVS_DIR):
        if f.endswith(".json"):
            with open(os.path.join(ENVS_DIR, f)) as fp:
                env = json.load(fp)

                # Add TTL remaining
                now = int(time.time())
                created_at = env.get("created_at", now)
                ttl = env.get("ttl", 0)
                env["ttl_remaining"] = max(0, (created_at + ttl) - now)

                envs.append(env)

    return jsonify(envs)


@app.route("/envs/<env_id>", methods=["DELETE"])
def destroy_env(env_id):
    subprocess.check_output(["bash", "/platform/destroy_env.sh", env_id])
    return jsonify({"message": f"{env_id} destroyed"})


@app.route("/envs/<env_id>/logs", methods=["GET"])
def get_logs(env_id):
    logfile = os.path.join(LOGS_DIR, env_id, "app.log")

    if not os.path.exists(logfile):
        return jsonify({"error": "log not found"}), 404

    with open(logfile) as f:
        lines = f.readlines()[-100:]

    return jsonify({"logs": lines})


@app.route("/envs/<env_id>/health", methods=["GET"])
def get_health(env_id):
    logfile = os.path.join(LOGS_DIR, env_id, "health.log")

    if not os.path.exists(logfile):
        return jsonify({"error": "health log not found"}), 404

    with open(logfile) as f:
        lines = f.readlines()[-10:]

    return jsonify({"health": lines})


@app.route("/envs/<env_id>/outage", methods=["POST"])
def outage(env_id):
    data = request.json or {}
    mode = data.get("mode")

    if not mode:
        return jsonify({"error": "mode is required"}), 400

    subprocess.check_output(
        ["bash", "/platform/simulate_outage.sh", "--env", env_id, "--mode", mode]
    )

    return jsonify({"message": f"outage triggered: {mode} on {env_id}"})


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5001)
