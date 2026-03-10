.DEFAULT_GOAL := help

SHELL := /bin/bash

# ── New spec scaffold ──────────────────────────────────────────────
.PHONY: new-spec
new-spec: ## Create a new spec. Usage: make new-spec NAME=orders
ifndef NAME
	$(error NAME is required. Usage: make new-spec NAME=<service-name>)
endif
	@if [ -d "specs/$(NAME)" ]; then \
		echo "Error: specs/$(NAME) already exists"; exit 1; \
	fi
	mkdir -p specs/$(NAME)/v1
	cp templates/openapi-stub.yaml specs/$(NAME)/v1/openapi.yaml
	sed -i.bak 's|TODO-service|$(NAME)|g' specs/$(NAME)/v1/openapi.yaml && rm -f specs/$(NAME)/v1/openapi.yaml.bak
	@echo ""
	@echo "✅  Created specs/$(NAME)/v1/openapi.yaml"
	@echo ""
	@echo "Next steps:"
	@echo "  1. Edit specs/$(NAME)/v1/openapi.yaml — replace all TODO markers"
	@echo "  2. Add entry to registry.yaml under 'specs:'"
	@echo "  3. Add entry to redocly.yaml under 'apis:'"
	@echo "  4. git add specs/$(NAME) registry.yaml redocly.yaml"
	@echo ""

# ── Linting ───────────────────────────────────────────────────────
.PHONY: lint
lint: ## Lint all registered specs (requires apis: entries in redocly.yaml)
	@SPECS=$$(find specs -name 'openapi.yaml' 2>/dev/null); \
	if [ -z "$$SPECS" ]; then \
		echo "No specs found under specs/. Add one with: make new-spec NAME=<service>"; \
		exit 0; \
	fi; \
	FAILED=0; \
	for spec in $$SPECS; do \
		echo "Linting $$spec..."; \
		spectral lint "$$spec" --ruleset .spectral.yaml || FAILED=1; \
	done; \
	exit $$FAILED

.PHONY: lint-spec
lint-spec: ## Lint a single spec. Usage: make lint-spec NAME=orders
ifndef NAME
	$(error NAME is required. Usage: make lint-spec NAME=<service-name>)
endif
	spectral lint specs/$(NAME)/v1/openapi.yaml --ruleset .spectral.yaml

# ── Breaking change check ──────────────────────────────────────────
.PHONY: check-breaking
check-breaking: ## Check breaking changes against main. Usage: make check-breaking NAME=orders
ifndef NAME
	$(error NAME is required. Usage: make check-breaking NAME=<service-name>)
endif
	@echo "Checking breaking changes for specs/$(NAME)/v1/openapi.yaml vs origin/main..."
	@BASE_SPEC=$$(git show origin/main:specs/$(NAME)/v1/openapi.yaml 2>/dev/null); \
	if [ -z "$$BASE_SPEC" ]; then \
		echo "No base version found on origin/main — this appears to be a new spec. Skipping."; \
		exit 0; \
	fi; \
	TMPFILE=$$(mktemp /tmp/oasdiff-base-XXXXXX.yaml); \
	echo "$$BASE_SPEC" > "$$TMPFILE"; \
	oasdiff breaking "$$TMPFILE" specs/$(NAME)/v1/openapi.yaml \
		--warn-ignore .oasdiff-warn-ignore; \
	rm -f "$$TMPFILE"

# ── Docs ───────────────────────────────────────────────────────────
.PHONY: docs
docs: ## Build docs for a spec. Usage: make docs NAME=orders
ifndef NAME
	$(error NAME is required. Usage: make docs NAME=<service-name>)
endif
	mkdir -p dist/docs/$(NAME)
	redocly build-docs specs/$(NAME)/v1/openapi.yaml \
		--output dist/docs/$(NAME)/index.html
	@echo "Docs at dist/docs/$(NAME)/index.html"

.PHONY: docs-serve
docs-serve: ## Preview docs locally. Usage: make docs-serve NAME=orders
ifndef NAME
	$(error NAME is required. Usage: make docs-serve NAME=<service-name>)
endif
	redocly preview-docs specs/$(NAME)/v1/openapi.yaml

# ── Bundle ─────────────────────────────────────────────────────────
.PHONY: bundle
bundle: ## Bundle a spec (resolve all $refs). Usage: make bundle NAME=orders
ifndef NAME
	$(error NAME is required. Usage: make bundle NAME=<service-name>)
endif
	mkdir -p dist/bundled
	redocly bundle specs/$(NAME)/v1/openapi.yaml \
		--output dist/bundled/$(NAME)-v1.yaml
	@echo "Bundled: dist/bundled/$(NAME)-v1.yaml"

# ── Validate registry ──────────────────────────────────────────────
.PHONY: validate-registry
validate-registry: ## Validate registry.yaml consistency
	node tools/breaking-change-detector/src/validate-registry.js

# ── Help ───────────────────────────────────────────────────────────
.PHONY: help
help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
		| awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'
