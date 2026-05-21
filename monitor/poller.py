import os
import time
import json
import requests
from datetime import datetime

# Absolute project root
BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

ENVS_DIR = os.path.join(BASE_DIR, "envs")
LOGS_DIR = os.path.join(BASE_DIR, "logs")

fail_counts = {}

print(f"[INFO] Poller started")
print(f"[INFO] ENVS_DIR={ENVS_DIR}")
print(f"[INFO] LOGS_DIR={LOGS_DIR}")

while True:
    try:
        env_files = os.listdir(ENVS_DIR)
    except Exception as e:
        print(f"[ERROR] Cannot read envs directory: {e}")
        time.sleep(30)
        continue

    for filename in env_files:
        if not filename.endswith(".json"):
            continue

        path = os.path.join(ENVS_DIR, filename)

        try:
            with open(path) as f:
                env = json.load(f)
        except Exception as e:
            print(f"[ERROR] Failed reading {filename}: {e}")
            continue

        env_id = env["id"]
        url = f"http://{env_id}.local/health"

        start = time.time()
        status_code = None
        latency = None

        try:
            r = requests.get(url, timeout=5)
            status_code = r.status_code
            latency = round((time.time() - start) * 1000, 2)
            ok = (status_code == 200)
        except Exception as e:
            print(f"[WARN] Request failed for {env_id}: {e}")
            ok = False

        # Ensure log directory exists
        log_dir = os.path.join(LOGS_DIR, env_id)
        os.makedirs(log_dir, exist_ok=True)

        log_file = os.path.join(log_dir, "health.log")

        try:
            with open(log_file, "a") as lf:
                lf.write(
                    f"{datetime.now()} "
                    f"status={status_code} "
                    f"latency={latency}ms\n"
                )
        except Exception as e:
            print(f"[ERROR] Failed writing health log for {env_id}: {e}")
            continue

        # Failure tracking
        if not ok:
            fail_counts[env_id] = fail_counts.get(env_id, 0) + 1
        else:
            fail_counts[env_id] = 0

        # Mark degraded after 3 failures
        if fail_counts[env_id] >= 3:
            env["status"] = "degraded"

            try:
                with open(path, "w") as wf:
                    json.dump(env, wf, indent=2)
            except Exception as e:
                print(f"[ERROR] Failed updating env status for {env_id}: {e}")

            print(f"[WARNING] {env_id} is degraded")

    time.sleep(30)
