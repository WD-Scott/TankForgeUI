SHELL := /bin/bash

.PHONY: help test

APP_DIR ?= ../excalibur.app

help: ## Show available commands
	@grep -E '^[a-zA-Z_-]+:.*##' $(MAKEFILE_LIST) | awk -F ':.*## ' '{printf "  make %-12s %s\n", $$1, $$2}'

test: ## Run test suite
	scripts/test.sh
