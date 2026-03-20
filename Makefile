SHELL := /bin/bash

.DEFAULT_GOAL := help

SCRIPT_DIR := ./scripts

.PHONY: help init-config gen-certs install preflight configure up down restart status logs doctor install-certs send-certs create-admin create-user create-registration-token list-registration-tokens revoke-registration-token pull update clean uninstall

help:
	@printf '%s\n' \
	'Available targets:' \
	'  init-config                 Create a minimal .env from domain and public IP' \
	'  gen-certs                   Issue apex + wildcard certs with Certbot manual DNS challenge' \
	'  install                     Install host dependencies, create layout, enable service, run preflight' \
	'  install-certs               Validate and activate cert files at /etc/matrix/certs, or import from CERT=... KEY=...' \
	'  preflight                   Validate host, ports, TLS files, and env values' \
	'  configure                   Generate secrets, render configs, and validate output' \
	'  up                          Configure and start the stack' \
	'  down                        Stop the stack' \
	'  restart                     Restart the stack' \
	'  status                      Show compose status' \
	'  logs                        Tail stack logs (set SERVICE=name to filter)' \
	'  doctor                      Run runtime diagnostics' \
	'  send-certs                  Copy local cert files to /etc/matrix/certs on a remote host (TARGET=... or CERT=... KEY=... TARGET=...)' \
	'  create-admin                Bootstrap the first Synapse admin account' \
	'  create-user                 Create a normal Matrix user through the admin API' \
	'  create-registration-token   Create a registration token (USES, EXPIRY_TS_MS, EXPIRES_DAYS)' \
	'  list-registration-tokens    List active registration tokens' \
	'  revoke-registration-token   Revoke a registration token (TOKEN=...)' \
	'  pull                        Pull pinned images' \
	'  update                      Pull images and restart the stack' \
	'  clean                       Remove runtime config files under /opt/matrix/config' \
	'  uninstall                   Stop services and remove installed service wiring'

init-config:
	@python3 $(SCRIPT_DIR)/init_config.py

gen-certs:
	@$(SCRIPT_DIR)/gen-certs.sh

install-certs:
	@if [[ -n "$(CERT)" || -n "$(KEY)" ]]; then \
		$(SCRIPT_DIR)/install-certs.sh --cert "$(CERT)" --key "$(KEY)"; \
	else \
		$(SCRIPT_DIR)/install-certs.sh; \
	fi

install:
	@$(SCRIPT_DIR)/init-layout.sh
	@$(SCRIPT_DIR)/install-host.sh
	@$(SCRIPT_DIR)/preflight.sh

preflight:
	@$(SCRIPT_DIR)/preflight.sh

configure:
	@$(SCRIPT_DIR)/init-layout.sh
	@$(SCRIPT_DIR)/init-secrets.sh
	@$(SCRIPT_DIR)/render-configs.sh
	@$(SCRIPT_DIR)/validate-config.sh

up: configure
	@$(SCRIPT_DIR)/compose-up.sh
	@$(SCRIPT_DIR)/wait-healthy.sh

down:
	@$(SCRIPT_DIR)/compose-down.sh

restart:
	@$(SCRIPT_DIR)/compose-down.sh
	@$(SCRIPT_DIR)/compose-up.sh
	@$(SCRIPT_DIR)/wait-healthy.sh

status:
	@$(SCRIPT_DIR)/compose-up.sh --status

logs:
	@$(SCRIPT_DIR)/logs.sh

doctor:
	@$(SCRIPT_DIR)/doctor.sh

send-certs:
	@$(SCRIPT_DIR)/send-certs.sh --cert "$(CERT)" --key "$(KEY)" --target "$(TARGET)"

create-admin:
	@$(SCRIPT_DIR)/create-admin.sh

create-user:
	@$(SCRIPT_DIR)/create-user.sh

create-registration-token:
	@$(SCRIPT_DIR)/create-registration-token.sh

list-registration-tokens:
	@$(SCRIPT_DIR)/list-registration-tokens.sh

revoke-registration-token:
	@$(SCRIPT_DIR)/revoke-registration-token.sh

pull:
	@$(SCRIPT_DIR)/update-images.sh --pull-only

update:
	@$(SCRIPT_DIR)/update-images.sh

clean:
	@rm -rf /opt/matrix/config/*
	@printf 'Removed runtime config files under /opt/matrix/config\n'

uninstall:
	@$(SCRIPT_DIR)/uninstall.sh
