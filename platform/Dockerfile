FROM python:3.10-slim

WORKDIR /app

RUN apt update && apt install -y bash jq docker.io curl

COPY api.py /app/api.py
COPY create_env.sh /platform/create_env.sh
COPY destroy_env.sh /platform/destroy_env.sh
COPY simulate_outage.sh /platform/simulate_outage.sh

RUN chmod +x /platform/create_env.sh /platform/destroy_env.sh /platform/simulate_outage.sh

RUN pip install flask

EXPOSE 5001
CMD ["python", "/app/api.py"]
