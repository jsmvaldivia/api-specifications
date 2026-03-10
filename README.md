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
