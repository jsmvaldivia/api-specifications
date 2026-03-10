# Breaking Change Detector

Detects breaking changes in OpenAPI specs with impact analysis for shared models.

## Installation

```bash
cd tools/breaking-change-detector
npm install
```

## Prerequisites

The breaking change detector requires `oasdiff` to be installed:

```bash
# Install oasdiff (requires Go)
go install github.com/tufin/oasdiff@latest

# Verify installation
oasdiff --version
```

## Tools

### `validate-registry.js`

Validates the consistency of `registry.yaml`:

- Checks all registered paths exist on disk
- Checks all specs on disk are registered
- Validates required fields and structure
- Verifies governance configuration

**Usage:**

```bash
npm run validate-registry
```

**Exit codes:**
- `0` - validation passed
- `1` - validation failed

---

### `detect.js`

Detects breaking changes in API specs with impact analysis:

1. Detects which files changed in PR
2. Expands shared model changes to all consumer specs
3. Runs `oasdiff` for each affected spec
4. Checks exemptions (stability level)
5. Reports breaking changes and required approvals

**Usage:**

```bash
npm run detect

# Or specify a custom base branch
BASE_BRANCH=origin/develop npm run detect
```

**Environment variables:**
- `BASE_BRANCH` - base branch to compare against (default: `origin/main`)

**Exit codes:**
- `0` - no breaking changes
- `1` - breaking changes detected (requires approval)

---

## How it works

### Impact Analysis

When a shared model changes (e.g., `shared/models/money.yaml`):

1. Reads `registry.yaml` to find all consumer specs
2. Runs breaking change detection on **each consumer**
3. Reports impact across all affected services

### Breaking Change Exemptions

Specs with `x-stability: experimental` are **exempt** from breaking change gates.

To override for other stability levels, add the `breaking-change-approved` label to the PR.

### Warn Ignore

Some `oasdiff` checks are downgraded from errors to warnings via `.oasdiff-warn-ignore`:

```
# New enum values are additive but may break strict clients
response-property-enum-value-added
request-parameter-enum-value-added
```

---

## CI Integration

These tools run automatically in CI on every PR:

- `validate-registry.js` - runs on all PRs
- `detect.js` - runs when `specs/`, `shared/`, or `registry.yaml` change

See `.github/workflows/` for pipeline configuration.
