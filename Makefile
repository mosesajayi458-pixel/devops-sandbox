up:
	docker compose up -d
	nohup bash platform/cleanup_daemon.sh &
	nohup python3 monitor/poller.py &

down:
	docker compose down
	rm -rf envs/*.json logs/*

create:
	@read -p "Enter name: " name; \
	read -p "Enter TTL (seconds): " ttl; \
	bash platform/create_env.sh $$name $$ttl

destroy:
	bash platform/destroy_env.sh $(ENV)

logs:
	tail -f logs/$(ENV)/app.log

health:
	@for f in envs/*.json; do \
	  [ -e $$f ] || continue; \
	  jq -r '.id + " status=" + .status' $$f; \
	done

simulate:
	bash platform/simulate_outage.sh --env $(ENV) --mode $(MODE)

clean:
	rm -rf envs/* logs/* nginx/conf.d/*
