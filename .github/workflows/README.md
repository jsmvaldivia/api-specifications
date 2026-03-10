# CI/CD Workflows

Automated validation and documentation pipeline for API specifications.

---

## Workflows

### 1. `validate-registry.yml`

**When**: Every PR + push to main
**Paths**: `registry.yaml`, `specs/**`, `shared/**`

**What it does:**
- Validates `registry.yaml` structure and consistency
- Checks all registered paths exist on disk
- Finds unregistered specs
- Verifies required fields (owners, stability, etc.)

**Blocks merge**: ✅ Yes (on failure)

---

### 2. `lint.yml`

**When**: PRs touching specs or shared models
**Paths**: `specs/**`, `shared/**`, `redocly.yaml`, `.spectral.yaml`

**What it does:**
- Runs **Redocly CLI** (structural validation, best practices)
- Runs **Spectral** (custom rules: x-stability, x-visibility, RFC 7807)
- Lints both specs and shared models

**Blocks merge**: ✅ Yes (on errors)

---

### 3. `breaking-changes.yml`

**When**: PRs touching specs, shared models, or registry
**Paths**: `specs/**`, `shared/**`, `registry.yaml`

**What it does:**
- Installs `oasdiff` (breaking change detector)
- Runs `tools/breaking-change-detector/src/detect.js`
- Expands shared model changes to consumer specs
- Checks stability exemptions (`experimental` bypasses)
- Comments on PR with results
- Checks for `breaking-change-approved` label override

**Blocks merge**: ✅ Yes (if breaking + no override)

**Override process:**
1. Add `breaking-change-approved` label to PR
2. Request review from API Guild (`@org/api-guild`)
3. Notify consumer teams

---

### 4. `publish-docs.yml`

**When**: Push to `main` (after merge) or manual trigger
**Paths**: `specs/**`, `shared/**`, `redocly.yaml`

**What it does:**
- Builds HTML documentation with Redocly
- Uploads docs as workflow artifact
- Deploys to GitHub Pages (if enabled)

**Blocks merge**: ❌ No (runs post-merge)

**Output**:
- Artifact: `api-docs` (retained 30 days)
- GitHub Pages: `https://<org>.github.io/<repo>/` (if configured)

---

## Required Secrets

None required for basic operation.

**Optional:**
- `DOCS_CNAME` - Custom domain for GitHub Pages (e.g., `api-docs.example.com`)

---

## First-time Setup

### Enable GitHub Pages (optional)

1. Go to repo **Settings** → **Pages**
2. Source: **Deploy from a branch**
3. Branch: **gh-pages** / **root**
4. Save

Docs will be available at `https://<org>.github.io/<repo>/`

### Add API Guild Team (for breaking changes)

1. Create GitHub team: `@org/api-guild`
2. Add reviewers to team
3. Update `registry.yaml` with correct team name

---

## Workflow Dependencies

```
validate-registry.yml
  ├─ Node.js 20
  └─ tools/breaking-change-detector (npm ci)

lint.yml
  ├─ Node.js 20
  ├─ @redocly/cli (npm global)
  └─ @stoplight/spectral-cli (npm global)

breaking-changes.yml
  ├─ Go 1.22
  ├─ oasdiff (go install)
  ├─ Node.js 20
  └─ tools/breaking-change-detector (npm ci)

publish-docs.yml
  ├─ Node.js 20
  └─ @redocly/cli (npm global)
```

---

## Testing Workflows Locally

```bash
# Validate registry
cd tools/breaking-change-detector
npm install
npm run validate-registry

# Lint specs
npm install -g @redocly/cli @stoplight/spectral-cli
redocly lint --config redocly.yaml
spectral lint specs/<service>/v1/openapi.yaml --ruleset .spectral.yaml

# Breaking changes (requires oasdiff)
go install github.com/tufin/oasdiff@latest
cd tools/breaking-change-detector
npm run detect

# Build docs
redocly build-docs specs/<service>/v1/openapi.yaml -o dist/index.html
```
