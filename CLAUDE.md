# CLAUDE.md — API Specs Repository

This file gives Claude context about this repository so it can assist
effectively with API design, governance, and tooling tasks.

---

## What this repository is

This is the **centralised API specifications repository** for all services in
the organisation. It is the single source of truth for every API contract.

The core principle is **API-first**: the spec is written and merged *before*
(or alongside) the implementation. Never after.

---

## Repository structure

```
api-specs/
├── specs/                          # One folder per service
│   └── <service>/
│       ├── v1/openapi.yaml         # Active version
│       └── v2/openapi.yaml         # New version when breaking change needed
│
├── shared/
│   └── models/                     # Reusable schemas referenced across specs
│       ├── error.yaml              # RFC 7807 error envelope (all 4xx/5xx)
│       ├── money.yaml              # Monetary amounts (integer minor units)
│       ├── address.yaml            # Postal addresses
│       └── pagination.yaml         # Cursor-based pagination envelope
│
├── templates/
│   └── openapi-stub.yaml           # Copied by `make new-spec`
│
├── registry.yaml                   # Central impact graph and ownership map
├── redocly.yaml                    # Redocly CLI config (lint + docs)
├── .spectral.yaml                  # Custom linting rules
├── .oasdiff.yaml                   # Breaking change detection rules
├── Makefile                        # Developer commands
│
└── tools/
    └── breaking-change-detector/   # Custom Node.js impact analysis tool
        └── src/
            ├── detect.js           # Main detector — runs in CI
            └── validate-registry.js
```

---

## Key files explained

### `registry.yaml`

The most important file in the repo. It is the **impact graph** — it maps:

- Every shared model to all the specs that consume it
- Every spec to its owning team, Slack channel, and GitHub team
- Every spec to its downstream consumer services
- Deprecation schedules and sunset dates

The breaking change detector reads this file to compute **blast radius**:
when a shared model changes, it finds every consumer spec and runs a breaking
change check against each one automatically.

### `shared/models/`

These four models must be `$ref`'d from every spec that needs them. Never
copy or redefine them inline.

| Model | Use for |
|---|---|
| `error.yaml` | All `4xx`/`5xx` responses, using `application/problem+json` |
| `money.yaml` | Any monetary value — integer minor units + ISO 4217 currency |
| `address.yaml` | Any postal address |
| `pagination.yaml` | All list endpoints — cursor-based, never offset |

Reference pattern from a spec at `specs/<service>/v1/openapi.yaml`:
```yaml
$ref: "../../../shared/models/money.yaml"
```

### `templates/openapi-stub.yaml`

The scaffold template. Contains all required fields pre-filled with `TODO`
markers. When you run `make new-spec NAME=orders` it copies this file to
`specs/orders/v1/openapi.yaml`. Every `TODO` must be replaced before the
spec is merged.

---

## Governance process

### Adding a new spec

1. `make new-spec NAME=<service>` — scaffolds the folder and stub
2. Edit `specs/<service>/v1/openapi.yaml` — replace all `TODO` markers
3. Update `registry.yaml` — add entry under `specs:` and add yourself as consumer of any shared models used
4. Update `redocly.yaml` — add entry under `apis:`
5. `make lint-spec NAME=<service>` — verify locally
6. `make docs-serve NAME=<service>` — visually review
7. Open PR — CI runs lint + registry validation automatically

### Importing an existing spec

Importing an existing production API is different from creating a new one.
The spec is formalising something already running with real consumers.
**Do it in two separate PRs — never combine them.**

**Phase 1 PR — Faithful transcription**
Document what the API *actually does*, not what it should do.

1. If the existing spec is Swagger 2.0, convert it first: `npx swagger2openapi existing.json -o specs/<service>/v1/openapi.yaml`. Otherwise copy directly: `cp /path/to/existing.yaml specs/<service>/v1/openapi.yaml`
2. Set `x-stability: experimental` — always, regardless of how long the API has been in production. Promote only after the spec is verified accurate and the consumer list is complete
3. Set `x-visibility` appropriately
4. Add `info.contact`
5. Do **not** change pagination style, error shapes, or field names in this PR — import what exists accurately
6. If inline definitions happen to match a shared model exactly, `$ref` them — but if there is any doubt about compatibility, keep the inline definition and defer to Phase 2
7. Discover all consumers before considering the registry entry complete — check API gateway logs, search the codebase for the service URL, talk to the owning team. Mobile apps and partner integrations have the longest update cycles and must not be missed
8. Add `discovery_status` to the registry entry (`unverified` | `partial` | `complete`) to make incompleteness visible and tracked
9. Add entry to `redocly.yaml` under `apis:`
10. Run `make lint-spec NAME=<service>` — fix errors, defer convention warnings to Phase 2
11. Open PR — reviewed by owning team

**Phase 2 PR (and beyond) — Incremental improvement**
Fix conventions one at a time through the normal PR process with full breaking change checks:
- Align shared model `$ref`s (verify exact type/format compatibility first)
- Migrate offset pagination to cursor-based (breaking — requires `v2`)
- Standardise error responses to `application/problem+json` (breaking if consumers parse the current shape)
- Promote `x-stability` from `experimental` to `stable` once the spec is verified accurate and consumer list is complete

**Version numbering**: if the API has had undocumented breaking changes in
production history, import it as `v2` rather than `v1`. A version number with
an unknown history is worse than being explicit about the gap.

**Shared model alignment is the riskiest step**: replacing an inline definition
with a `$ref` to a shared model is only safe if the types, formats, and
constraints are *exactly* compatible. A field documented as `number` and
`money.yaml` which requires `integer` + `currency` are not the same contract.
When in doubt, keep the inline definition and plan the alignment as a separate
versioned change.

---

### Changing an existing spec

**Non-breaking** (new optional field, new endpoint, new enum value, docs):
- Edit the spec, open PR, owning team approves

**Breaking** (remove field, rename field, change type, add required field):
- Preferred: create `v2/openapi.yaml` alongside `v1/`, add deprecation notice to `v1`
- Emergency: add `breaking-change-approved` label to the PR — API Guild (`@org/api-guild`) is auto-requested as reviewer and all consumer teams are notified

### Changing a shared model

Treated as a **potentially breaking change for every consumer spec**.
The CI pipeline automatically expands the blast radius via `registry.yaml`
and runs `oasdiff` on every affected spec.

---

## CI pipeline jobs

Every PR touching `specs/`, `shared/`, or `registry.yaml` runs:

| Job | Tool | Blocks merge? |
|---|---|---|
| Lint | Spectral + Redocly | Yes |
| Breaking change analysis | oasdiff + detect.js | Yes (if breaking) |
| Breaking change gate | Label + Guild approval | Yes |
| Registry validation | validate-registry.js | Yes |
| Docs publish | Redocly build-docs | No (on merge only) |

---

## Toolchain

| Tool | Role |
|---|---|
| **Redocly CLI** | Lint specs, bundle external `$ref`s, generate and preview docs |
| **Spectral** | Custom rule enforcement (x-stability, x-visibility, RFC 7807, operationId) |
| **oasdiff** | Semantic breaking change detection between two spec versions |
| **detect.js** | Custom orchestrator: reads registry, expands shared model impact, runs oasdiff across affected specs, emits PR report |
| **validate-registry.js** | Checks every registered path exists and every disk spec is registered |
| `.oasdiff-warn-ignore` | Plain text list of oasdiff checks to downgrade from error to warning |

### Key distinction
- Redocly and Spectral catch **structural and convention violations** (is the spec well-formed?)
- oasdiff catches **contract violations** (does this change break consumers?)
- detect.js connects them: it knows *which* specs to check based on `registry.yaml`

---

## Spec conventions

All specs must follow these conventions. Spectral enforces them in CI.

### Required metadata
```yaml
info:
  x-stability: stable       # stable | beta | experimental
  x-visibility: internal    # public | internal | partner
  contact:
    name: "Team Name"
    email: "team@example.com"
```

- `experimental` specs are exempt from breaking change gates
- `internal` specs have relaxed consumer notification rules

### Operations
- Every operation must have `operationId` (camelCase) and `summary`
- Every operation must have at least one `tag`

### Error responses
All `4xx`/`5xx` responses must use `application/problem+json` with a `$ref`
to `shared/models/error.yaml`:
```yaml
"400":
  description: Invalid request
  content:
    application/problem+json:
      schema:
        $ref: "../../../shared/models/error.yaml"
```

### Naming
- Path segments: `kebab-case`
- Schema names: `PascalCase`
- Property names: `camelCase`
- `operationId`: `camelCase`

### Pagination
All list endpoints must use cursor-based pagination via `shared/models/pagination.yaml`.
Never use `offset` or `page` query parameters.

### Versioning
When a breaking change is necessary, create a new version folder:
```
specs/orders/
  v1/openapi.yaml   ← add x-deprecation-date, point to v2 in description
  v2/openapi.yaml   ← new version
```
Minimum deprecation notice: 90 days for `stable`, 30 days for `beta`.

---

## Make commands

```bash
make new-spec NAME=orders        # Scaffold a new spec
make lint                        # Lint all specs
make lint-spec NAME=orders       # Lint a single spec
make check-breaking NAME=orders  # Check breaking changes vs origin/main (uses .oasdiff-warn-ignore)
make docs-serve NAME=orders      # Preview docs locally (live reload)
make docs NAME=orders            # Build static docs to dist/
make bundle NAME=orders          # Bundle spec (resolve all $refs)
make validate-registry           # Validate registry.yaml consistency
make help                        # Show all commands
```

---

## Common tasks for Claude

When asked to help with this repository, here is what is expected:

**Importing an existing spec**: Always use the two-phase approach. Phase 1 is
faithful transcription only — import what the API does, set `x-stability:
experimental`, discover all consumers, add `discovery_status` to the registry
entry. Do not fix conventions, pagination, or error shapes in Phase 1. Phase 2
is incremental improvement via separate PRs through the normal breaking change
process. Never combine both phases in one PR.

**Adding a new spec**: Follow the 7-step process above. Always scaffold with
`make new-spec`, never create the folder manually. Always update both
`registry.yaml` and `redocly.yaml`.

**Reviewing a spec**: Check against the conventions above. Key things to
verify: shared models are `$ref`'d (not duplicated), all error responses use
`application/problem+json`, `x-stability` and `x-visibility` are set,
`operationId` is camelCase and present on every operation.

**Assessing a change for breaking**: A change is breaking if it removes or
renames a response field, changes a field type, adds a required request field,
removes an endpoint, or removes an enum value from a response. A change is
non-breaking if it adds an optional response field, adds a new endpoint, or
adds an optional request parameter.

**Updating a shared model**: Always check `registry.yaml` for all consumer
specs first. Assess whether the change is breaking for each consumer. If it
is, the right path is almost always to create a new version of the affected
consumer specs, not to force a breaking change through the override.

**Writing a new shared model**: Only create a new shared model if the schema
appears (or will appear) in more than one spec. Keep it in `shared/models/`,
give it a clear `title`, document every property, and add it to `registry.yaml`
under `shared_models:` with `consumers: []` initially.

---

## What NOT to do

- Do not define `money`, `address`, `pagination`, or `error` inline in a spec — always `$ref` the shared model
- Do not use `offset` or `page` for pagination
- Do not use plain `number` or `float` for monetary values — use `money.yaml`
- Do not add a spec to disk without a corresponding `registry.yaml` entry
- Do not make a breaking change without either versioning the spec or going through the override process
- Do not set `x-stability: stable` on a spec that is still being designed — use `experimental` first
- Do not use `make new-spec` when importing an existing spec — copy the file directly
- Do not fix conventions and import in the same PR — Phase 1 is transcription only, Phase 2 is improvement
- Do not replace an inline schema with a shared model `$ref` without verifying exact type/format/constraint compatibility
- Do not mark `discovery_status: complete` in the registry until API gateway logs and the codebase have been checked for unknown consumers
- Do not assume the existing spec is accurate — verify against actual API responses before importing
