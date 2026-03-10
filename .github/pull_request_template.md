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
