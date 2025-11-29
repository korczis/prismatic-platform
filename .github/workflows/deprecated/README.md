# Deprecated Workflows

These workflows have been deprecated and moved here for reference.

## Deprecated: 2025-11-29

### scheduled.yml
- **Reason**: Duplicates functionality already in `security.yml`
- **Alternative**: Use `security.yml` for security audits (runs weekly and on push)

### feature-day.yml
- **Reason**: Niche workflow for Feature-a-Day initiative that's no longer active
- **Alternative**: Feature verification is handled by regular CI quality gates
