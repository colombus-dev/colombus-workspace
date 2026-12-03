ENV ?= dev
APPS ?= colombus annotation mlprofiler colombus-flink
BUILD ?= false

KNOWN_APPS := colombus annotation mlprofiler colombus-flink caddy wud

NETWORK_dev  := colombus-dev_network
NETWORK_prod := colombus-net
NETWORK      := $(NETWORK_$(ENV))

COMPOSE := docker compose -f docker-compose.$(ENV).yml

SERVICES_colombus       := colombus_ui colombus_app colombus_postgresql
SERVICES_annotation     := annotate_app annotate_api annotate_redis
SERVICES_mlprofiler     := mlprofiler_api vespucci_parser_api
SERVICES_colombus-flink := flink_gateway
SERVICES_caddy          := caddy
SERVICES_wud            := wud

UNKNOWN_APPS := $(filter-out $(KNOWN_APPS),$(APPS))
ifneq ($(UNKNOWN_APPS),)
$(error Unknown app(s) in APPS: $(UNKNOWN_APPS) -- known apps are: $(KNOWN_APPS))
endif

SERVICES := $(foreach app,$(APPS),$(SERVICES_$(app)))

ifneq ($(filter colombus-flink,$(APPS)),)
export FLINK_GATEWAY_API_URL_PREFIX ?= http://flink_gateway:8000
else
export FLINK_GATEWAY_API_URL_PREFIX :=
endif

ifneq ($(filter mlprofiler,$(APPS)),)
export ML_PROFILER_API_URL_PREFIX ?= http://mlprofiler_api:8081
else
export ML_PROFILER_API_URL_PREFIX :=
endif

ENV_INIT_dev := submodules/colombus/.env:submodules/colombus/.env.sample.dev \
                submodules/annotation/.env:submodules/annotation/.env.sample.dev \
                submodules/mlprofiler/docker/.env:submodules/mlprofiler/docker/.env.sample \
                submodules/colombus-flink/.env:submodules/colombus-flink/.env.sample.dev

ENV_INIT_prod := submodules/colombus/.env:submodules/colombus/.env.sample.prod \
                 submodules/annotation/.env:submodules/annotation/.env.sample.prod \
                 submodules/mlprofiler/docker/.env:submodules/mlprofiler/docker/.env.sample \
                 submodules/colombus-flink/.env:submodules/colombus-flink/.env.sample.prod \
                 .env:.env.sample.prod

.PHONY: up down logs ps env-init

up:
	docker network inspect $(NETWORK) >/dev/null 2>&1 || docker network create $(NETWORK) >/dev/null 2>&1 || true
ifeq ($(ENV),dev)
	$(COMPOSE) up -d $(if $(filter true,$(BUILD)),--build,) $(SERVICES)
else
	$(COMPOSE) pull --ignore-buildable $(SERVICES) caddy wud
	$(COMPOSE) up -d $(SERVICES) caddy wud
endif

down:
	$(COMPOSE) down $(SERVICES)

logs:
	$(COMPOSE) logs -f $(SERVICES)

ps:
	$(COMPOSE) ps $(SERVICES)

env-init:
	@for pair in $(ENV_INIT_$(ENV)); do \
		dest=$${pair%%:*}; src=$${pair#*:}; \
		[ -f "$$dest" ] || cp "$$src" "$$dest"; \
	done
