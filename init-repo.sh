#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────
# init-repo.sh
# Sets up the initial directory structure for the api-specs repo.
#
# Usage:
#   chmod +x init-repo.sh
#   ./init-repo.sh
#
# Run this once from the root of your freshly cloned repo.
# It is idempotent — safe to run multiple times.
# ─────────────────────────────────────────────────────────────────

set -euo pipefail

# ── Colours ──────────────────────────────────────────────────────
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()    { echo -e "${BLUE}[info]${NC}  $*"; }
success() { echo -e "${GREEN}[ok]${NC}    $*"; }
warn()    { echo -e "${YELLOW}[warn]${NC}  $*"; }

# ── Guards ───────────────────────────────────────────────────────
if [ ! -d ".git" ]; then
  echo "Error: run this script from the root of your git repository."
  exit 1
fi

echo ""
echo "  API Specs Repo — Initial Structure Setup"
echo "  ────────────────────────────────────────"
echo ""

# ─────────────────────────────────────────────────────────────────
# 1. DIRECTORY SKELETON
# ─────────────────────────────────────────────────────────────────
info "Creating directory structure..."

mkdir -p specs
touch specs/.gitkeep
mkdir -p shared/models
mkdir -p templates
mkdir -p tools/breaking-change-detector/src
mkdir -p .github/workflows
mkdir -p docs

success "Directories created"

# ─────────────────────────────────────────────────────────────────
# 2. SHARED MODELS
# ─────────────────────────────────────────────────────────────────
info "Writing shared models..."

# ── error.yaml ───────────────────────────────────────────────────
cat > shared/models/error.yaml << 'EOF'
# RFC 7807 — Problem Details for HTTP APIs
# All 4xx/5xx responses across every service must use this shape.
$schema: "http://json-schema.org/draft-07/schema"
title: Error
type: object
required: [type, title, status]
properties:
  type:
    type: string
    format: uri
    description: URI identifying the problem type. Should resolve to human-readable docs.
    example: "https://api.example.com/errors/validation-error"
  title:
    type: string
    description: Short, stable summary of the problem type.
    example: "Validation Error"
  status:
    type: integer
    minimum: 400
    maximum: 599
    description: HTTP status code.
    example: 422
  detail:
    type: string
    description: Human-readable explanation specific to this occurrence.
    example: "Field 'email' must be a valid email address."
  instance:
    type: string
    format: uri
    description: URI identifying this specific occurrence. Useful for support lookups.
    example: "/errors/0d4b34f1-c9e2-4b3b-bb57"
  traceId:
    type: string
    description: Distributed trace ID for correlating with logs.
    example: "4bf92f3577b34da6a3ce929d0e0e4736"
additionalProperties: true
EOF

# ── money.yaml ───────────────────────────────────────────────────
cat > shared/models/money.yaml << 'EOF'
# Monetary amount — always use this, never plain numbers.
# Amount is in the minor unit of the currency (cents for USD/EUR).
$schema: "http://json-schema.org/draft-07/schema"
title: Money
type: object
required: [amount, currency]
properties:
  amount:
    type: integer
    minimum: 0
    description: Amount in minor currency unit. e.g. 1099 = $10.99
    example: 1099
  currency:
    type: string
    pattern: "^[A-Z]{3}$"
    description: ISO 4217 currency code.
    example: "USD"
additionalProperties: false
EOF

# ── address.yaml ─────────────────────────────────────────────────
cat > shared/models/address.yaml << 'EOF'
# Postal address.
$schema: "http://json-schema.org/draft-07/schema"
title: Address
type: object
required: [line1, city, countryCode]
properties:
  line1:
    type: string
    maxLength: 100
    example: "123 Main St"
  line2:
    type: string
    maxLength: 100
    example: "Apt 4B"
  city:
    type: string
    maxLength: 100
    example: "Lisbon"
  state:
    type: string
    maxLength: 100
    example: "Lisbon District"
  postalCode:
    type: string
    maxLength: 20
    example: "1000-001"
  countryCode:
    type: string
    pattern: "^[A-Z]{2}$"
    description: ISO 3166-1 alpha-2 country code.
    example: "PT"
additionalProperties: false
EOF

# ── pagination.yaml ───────────────────────────────────────────────
cat > shared/models/pagination.yaml << 'EOF'
# Cursor-based pagination envelope.
# All list endpoints must return this shape.
$schema: "http://json-schema.org/draft-07/schema"
title: PaginatedList
type: object
required: [data, pagination]
properties:
  data:
    type: array
    description: The page of items.
  pagination:
    type: object
    required: [hasNextPage]
    additionalProperties: false
    properties:
      hasNextPage:
        type: boolean
        description: Whether more pages exist after this one.
      nextCursor:
        type: string
        description: Opaque cursor to pass as `cursor` in the next request.
        example: "eyJpZCI6MTIzfQ=="
      totalCount:
        type: integer
        minimum: 0
        description: Total items across all pages. Omit if expensive to compute.
additionalProperties: false
EOF

success "Shared models written (error, money, address, pagination)"

# ─────────────────────────────────────────────────────────────────
# 3. OPENAPI STUB TEMPLATE
# ─────────────────────────────────────────────────────────────────
info "Writing OpenAPI stub template..."

cat > templates/openapi-stub.yaml << 'EOF'
openapi: "3.1.0"
info:
  title: "TODO: Service Name API"
  version: "1.0.0"
  description: |
    TODO: Describe what this service does.
  contact:
    name: "TODO: Team Name"
    email: "TODO: team@example.com"
  x-stability: experimental   # stable | beta | experimental
  x-visibility: internal      # public | internal | partner

servers:
  - url: https://api.example.com/TODO-service/v1
    description: Production
  - url: https://api.staging.example.com/TODO-service/v1
    description: Staging

tags:
  - name: TODO
    description: TODO

paths:
  /TODO:
    get:
      operationId: listTODO
      summary: TODO
      tags: [TODO]
      parameters:
        - name: cursor
          in: query
          schema:
            type: string
          description: Pagination cursor from a previous response.
        - name: limit
          in: query
          schema:
            type: integer
            minimum: 1
            maximum: 100
            default: 20
      responses:
        "200":
          description: Paginated list
          content:
            application/json:
              schema:
                $ref: "#/components/schemas/TODOList"
        "400":
          $ref: "#/components/responses/BadRequest"
        "401":
          $ref: "#/components/responses/Unauthorized"

components:
  schemas:
    TODO:
      type: object
      required: [id]
      properties:
        id:
          type: string
          format: uuid

    TODOList:
      allOf:
        - $ref: "../../../shared/models/pagination.yaml"
        - type: object
          properties:
            data:
              type: array
              items:
                $ref: "#/components/schemas/TODO"

  responses:
    BadRequest:
      description: Invalid request
      content:
        application/problem+json:
          schema:
            $ref: "../../../shared/models/error.yaml"
    Unauthorized:
      description: Missing or invalid credentials
      content:
        application/problem+json:
          schema:
            $ref: "../../../shared/models/error.yaml"
    NotFound:
      description: Resource not found
      content:
        application/problem+json:
          schema:
            $ref: "../../../shared/models/error.yaml"

  securitySchemes:
    bearerAuth:
      type: http
      scheme: bearer
      bearerFormat: JWT

security:
  - bearerAuth: []
EOF

success "OpenAPI stub template written"

# ─────────────────────────────────────────────────────────────────
# 4. REGISTRY
# ─────────────────────────────────────────────────────────────────
info "Writing registry.yaml..."

cat > registry.yaml << 'EOF'
# API Registry — Single Source of Truth
# Add every spec and shared model here.
# The CI pipeline reads this to resolve impact when shared models change.
#
# discovery_status values (for imported specs):
#   unverified — consumers not yet researched
#   partial    — some consumers found, investigation ongoing
#   complete   — all consumers identified via logs, codebase search, and team confirmation
#
# For new specs (created from scratch), omit discovery_status or set to complete.

version: "1.0"

shared_models:
  error:
    path: shared/models/error.yaml
    description: RFC 7807 error envelope — used by all services
    stability: stable
    owners:
      - team: platform
        slack: "#platform-team"
    consumers: []   # populate as services are added

  money:
    path: shared/models/money.yaml
    description: Monetary amount with ISO 4217 currency
    stability: stable
    owners:
      - team: platform
        slack: "#platform-team"
    consumers: []

  address:
    path: shared/models/address.yaml
    description: Postal address
    stability: stable
    owners:
      - team: platform
        slack: "#platform-team"
    consumers: []

  pagination:
    path: shared/models/pagination.yaml
    description: Cursor-based pagination envelope
    stability: stable
    owners:
      - team: platform
        slack: "#platform-team"
    consumers: []

# ── Spec entry shapes ────────────────────────────────────────────────────────
#
# New spec (created from scratch):
#
#   orders:
#     path: specs/orders/v1/openapi.yaml
#     service: orders-service
#     stability: experimental
#     visibility: internal
#     owners:
#       - team: commerce
#         slack: "#commerce-team"
#         github_team: org/commerce-team
#     consumers: []
#     versions:
#       active: [v1]
#       deprecated: []
#       sunset: {}
#
# Imported spec (existing production API):
#
#   payments:
#     path: specs/payments/v1/openapi.yaml
#     service: payments-service
#     stability: experimental        # always start here for imports
#     visibility: public
#     discovery_status: partial      # unverified | partial | complete
#     owners:
#       - team: fintech
#         slack: "#fintech-team"
#         github_team: org/fintech-team
#     consumers:
#       - service: orders-service
#         team: commerce
#         slack: "#commerce-team"
#         github_team: org/commerce-team
#         criticality: high
#         verified: true             # confirmed via codebase search
#       - service: unknown-mobile-app
#         team: unknown
#         slack: ""
#         criticality: high
#         verified: false            # found in API gateway logs, not yet identified
#     versions:
#       active: [v1]
#       deprecated: []
#       sunset: {}

specs: {}

governance:
  breaking_change:
    required_approvers:
      - role: api_guild
        github_team: org/api-guild
        min_approvals: 1
      - role: spec_owner
        min_approvals: 1
    override_labels:
      - breaking-change-approved
    exempt_stability:
      - experimental

  deprecation:
    min_notice_days:
      stable: 90
      beta: 30
      experimental: 0

  notifications:
    channels:
      breaking_change: "#api-breaking-changes"
      deprecation: "#api-deprecations"
      new_spec: "#api-new"
    open_consumer_issues: true
EOF

success "registry.yaml written"

# ─────────────────────────────────────────────────────────────────
# 5. REDOCLY CONFIG
# ─────────────────────────────────────────────────────────────────
info "Writing redocly.yaml..."

cat > redocly.yaml << 'EOF'
# Redocly CLI configuration
# Docs: https://redocly.com/docs/cli/configuration/
#
# Add entries under `apis` as services are onboarded, e.g.:
#   apis:
#     orders-v1:
#       root: specs/orders/v1/openapi.yaml
#     payments-v1:
#       root: specs/payments/v1/openapi.yaml

apis: {}

extends:
  - recommended

rules:
  # Required metadata
  info-contact: error
  info-license: off

  # Operations
  operation-operationId: error
  operation-summary: error
  operation-operationId-unique: error

  # Tags
  operation-tag-defined: warn

  # Responses
  no-invalid-media-type-examples: warn

  # Schemas
  no-undefined-refs: error
EOF

success "redocly.yaml written"

# ─────────────────────────────────────────────────────────────────
# 6. SPECTRAL RULESET
# ─────────────────────────────────────────────────────────────────
info "Writing .spectral.yaml..."

cat > .spectral.yaml << 'EOF'
extends:
  - spectral:oas

rules:
  has-x-stability:
    description: Every spec must declare x-stability
    message: "info must have x-stability: stable | beta | experimental"
    severity: error
    given: "$.info"
    then:
      field: x-stability
      function: enumeration
      functionOptions:
        values: [stable, beta, experimental]

  has-x-visibility:
    description: Every spec must declare x-visibility
    message: "info must have x-visibility: public | internal | partner"
    severity: error
    given: "$.info"
    then:
      field: x-visibility
      function: enumeration
      functionOptions:
        values: [public, internal, partner]

  has-contact:
    description: Every spec must have a contact for ownership
    severity: error
    given: "$.info"
    then:
      field: contact
      function: truthy

  operation-id-required:
    description: All operations must have an operationId
    severity: error
    given: "$.paths.*[get,post,put,patch,delete]"
    then:
      field: operationId
      function: truthy

  operation-summary-required:
    description: All operations must have a summary
    severity: error
    given: "$.paths.*[get,post,put,patch,delete]"
    then:
      field: summary
      function: truthy

  error-response-uses-problem-json:
    description: Error responses must use application/problem+json (RFC 7807)
    severity: error
    given: "$.paths.*.*.responses[400,401,403,404,409,422,500]"
    then:
      field: "content.application/problem+json"
      function: truthy
EOF

success ".spectral.yaml written"

# ─────────────────────────────────────────────────────────────────
# 7. OASDIFF WARN-IGNORE LIST
# ─────────────────────────────────────────────────────────────────
info "Writing .oasdiff-warn-ignore..."

# oasdiff --warn-ignore expects a plain text file: one check name per line.
# These checks are downgraded from error to warning.
# Reference: https://github.com/Tufin/oasdiff/blob/main/docs/breaking-changes.md
cat > .oasdiff-warn-ignore << 'EOF'
# New enum values are additive but may break strict generated clients — warn only
response-property-enum-value-added
request-parameter-enum-value-added
# Sunset header parse errors are noise in early-stage specs
api-path-sunset-parse
EOF

success ".oasdiff-warn-ignore written"

# ─────────────────────────────────────────────────────────────────
# 8. MAKEFILE
# ─────────────────────────────────────────────────────────────────
info "Writing Makefile..."

cat > Makefile << 'EOF'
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
EOF

success "Makefile written"

# ─────────────────────────────────────────────────────────────────
# 9. GITHUB CONFIG
# ─────────────────────────────────────────────────────────────────
info "Writing GitHub config files..."

cat > .github/CODEOWNERS << 'EOF'
# CODEOWNERS — GitHub auto-assigns reviewers based on path

# Registry and governance — always requires API Guild
registry.yaml                   @org/api-guild @org/platform-team
.spectral.yaml                  @org/api-guild
.oasdiff.yaml                   @org/api-guild
.oasdiff-warn-ignore            @org/api-guild
redocly.yaml                    @org/api-guild

# Shared models — Platform team owns + API Guild for any change
shared/models/                  @org/platform-team @org/api-guild

# Service specs — add a specific entry per team below, e.g.:
#   specs/orders/               @org/commerce-team
#   specs/payments/             @org/fintech-team
# Fallback: unowned specs require API Guild review
specs/                          @org/api-guild

# Tooling
tools/                          @org/platform-team
.github/                        @org/platform-team
Makefile                        @org/platform-team
EOF

cat > .github/pull_request_template.md << 'EOF'
## What changed?

<!-- Describe the API change. Link to the design doc or RFC if applicable. -->

## Why?

<!-- What product or technical requirement drives this change? -->

## Change type

- [ ] New spec (new service)
- [ ] Import existing spec — Phase 1 (faithful transcription only)
- [ ] Import existing spec — Phase 2 (convention alignment)
- [ ] Non-breaking change (new optional field, new endpoint, new enum value)
- [ ] Breaking change — requires `breaking-change-approved` label + API Guild approval
- [ ] New API version (v2, v3…)
- [ ] Deprecation / sunset notice
- [ ] Shared model change
- [ ] Tooling / governance change

## Spec checklist

- [ ] `x-stability` is set correctly
- [ ] `x-visibility` is set correctly
- [ ] `contact` is filled in
- [ ] All operations have `operationId` and `summary`
- [ ] Error responses use `application/problem+json`
- [ ] Shared models used for money, address, pagination, error
- [ ] `registry.yaml` updated if a new spec or consumer was added
EOF

success "GitHub config files written"

# ─────────────────────────────────────────────────────────────────
# 10. GITIGNORE
# ─────────────────────────────────────────────────────────────────
cat > .gitignore << 'EOF'
node_modules/
dist/
*.bak
.DS_Store
breaking-change-report.json
breaking-change-report.md
EOF

success ".gitignore written"

# ─────────────────────────────────────────────────────────────────
# 11. PACKAGE.JSON (for detector tool)
# ─────────────────────────────────────────────────────────────────
info "Writing tools/breaking-change-detector/package.json..."

cat > tools/breaking-change-detector/package.json << 'EOF'
{
  "name": "api-breaking-change-detector",
  "version": "1.0.0",
  "description": "Detects breaking changes in OpenAPI specs with shared model impact analysis",
  "type": "module",
  "scripts": {
    "detect": "node src/detect.js",
    "validate-registry": "node src/validate-registry.js"
  },
  "dependencies": {
    "js-yaml": "^4.1.0"
  },
  "engines": {
    "node": ">=20"
  }
}
EOF

success "package.json written"

# ─────────────────────────────────────────────────────────────────
# 12. README
# ─────────────────────────────────────────────────────────────────
info "Writing README.md..."

cat > README.md << 'EOF'
# API Specifications

> Single source of truth for all API contracts.
> API-first: the spec is written before the implementation.

## Quick start

### Prerequisites

```bash
npm install -g @stoplight/spectral-cli @redocly/cli
# oasdiff: https://github.com/Tufin/oasdiff#installation
```

### Add a new spec

```bash
make new-spec NAME=orders
# Edit specs/orders/v1/openapi.yaml — replace all TODO markers
# Add entry to registry.yaml under 'specs:'
# Add entry to redocly.yaml under 'apis:'
make lint-spec NAME=orders
```

### Lint

```bash
make lint                    # all specs
make lint-spec NAME=orders   # single spec
```

### Check breaking changes locally

```bash
make check-breaking NAME=orders
```

### Preview docs

```bash
make docs-serve NAME=orders
```

## Structure

```
api-specs/
├── specs/                  # One folder per service
│   └── <service>/
│       └── v1/openapi.yaml
├── shared/
│   └── models/             # Shared schemas ($ref from specs)
│       ├── error.yaml
│       ├── money.yaml
│       ├── address.yaml
│       └── pagination.yaml
├── templates/
│   └── openapi-stub.yaml   # Stub for new specs
├── registry.yaml           # Impact graph + ownership
├── redocly.yaml            # Redocly CLI config
├── .spectral.yaml          # Linting rules
├── .oasdiff.yaml           # Breaking change rules
├── Makefile                # Developer commands
└── tools/
    └── breaking-change-detector/
```

## Process

### New spec
```bash
make new-spec NAME=<service>        # scaffold
# edit + register in registry.yaml and redocly.yaml
make lint-spec NAME=<service>       # verify locally
make docs-serve NAME=<service>      # visual review
# open PR
```

### Import existing spec
Two PRs — never combine:
1. **Phase 1** — copy spec as-is, set `x-stability: experimental`, add `discovery_status` to registry
2. **Phase 2+** — fix conventions one at a time through normal PR process

### Breaking change
- Preferred: create `v2/openapi.yaml` alongside `v1/`, add deprecation to `v1`
- Emergency: add `breaking-change-approved` label → API Guild approval required

See `CLAUDE.md` for full governance details.
EOF

success "README.md written"

# ─────────────────────────────────────────────────────────────────
# SUMMARY
# ─────────────────────────────────────────────────────────────────
echo ""
echo "  ✅ Repository structure initialised"
echo ""
echo "  Files created:"
echo "    shared/models/          error, money, address, pagination"
echo "    templates/              openapi-stub.yaml"
echo "    registry.yaml"
echo "    redocly.yaml"
echo "    .spectral.yaml"
echo "    .oasdiff-warn-ignore"
echo "    Makefile"
echo "    .gitignore"
echo "    .github/CODEOWNERS"
echo "    .github/pull_request_template.md"
echo "    tools/breaking-change-detector/package.json"
echo "    README.md"
echo ""
echo "  Next steps:"
echo "    1. Install tools:  npm install -g @stoplight/spectral-cli @redocly/cli"
echo "    2. Add first spec: make new-spec NAME=<your-service>"
echo "    3. Edit registry.yaml — update org/team names and Slack channels"
echo "    4. Edit .github/CODEOWNERS — replace @org/ with your GitHub org"
echo "    5. Commit everything: git add . && git commit -m 'chore: init repo structure'"
echo ""
