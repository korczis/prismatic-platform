# Perimeter Product Separation - Quick Start Guide

**Status**: ACTIVE
**Type**: Monorepo Boundary Enforcement
**Milestones**: 6240099, 6240100, 6240101, 6250432

---

## Quick Start

### 1. Install Git Hooks (One-time Setup)

```bash
./scripts/install-hooks.sh
```

This installs commit scope enforcement locally. After installation, all commits will require proper scopes.

### 2. Check Current Status

```bash
./scripts/separation-status.sh
```

Shows the current state of separation enforcement and any missing components.

### 3. Determine Required Scope

Before committing, check what scope your files need:

```bash
./scripts/verify_commit_scope.sh --check-scope path/to/file.ex
```

---

## Commit Format

All commits MUST use one of these scopes:

```bash
# Perimeter product changes
git commit -m "perimeter: Add risk scoring algorithm"

# Platform infrastructure changes
git commit -m "platform: Update authentication system"

# Cross-boundary changes (requires justification)
git commit -m "shared: Update configuration for both products

JUSTIFICATION: Both products need this config change for feature X"

# AIAD tooling updates
git commit -m "aiad: Update agent registry"

# CI/CD changes
git commit -m "ci: Fix GitLab pipeline configuration"
```

---

## File Organization

```
lib/
├── sparkline/
│   ├── perimeter/          # ← Perimeter product (MVP)
│   │   ├── compliance/     # Milestone 6240101
│   │   ├── evidence/       # Milestone 6240100
│   │   ├── monitoring/     # Milestone 6250432
│   │   └── risk_*.ex       # Milestone 6240099
│   │
│   └── [other modules]     # ← Platform infrastructure
│
└── sparkline_web/
    └── live/perimeter_live/ # ← Perimeter UI components
```

---

## Enforcement Mechanisms

| Mechanism | Status | Purpose | How to Check |
|-----------|--------|---------|--------------|
| **Git Hooks** | Local | Enforce commit scopes | `ls -la .git/hooks/commit-msg` |
| **CODEOWNERS** | GitLab | Require team approvals | View in GitLab MR |
| **CI Pipeline** | Automated | Validate boundaries | Check pipeline status |
| **Scripts** | Manual | Verify compliance | `./scripts/check_boundaries.sh` |

---

## Common Tasks

### Check if your changes violate boundaries

```bash
./scripts/check_boundaries.sh check
```

### Emergency commit (logged and audited)

```bash
git commit -m "shared: EMERGENCY: Fix critical production issue

JUSTIFICATION: Memory leak affecting all users
TICKET: INCIDENT-123" --no-verify
```

### View boundary report

```bash
./scripts/check_boundaries.sh report
```

### Verify CI will pass

```bash
# Check commit scope
echo "your commit message" > /tmp/msg
./scripts/verify_commit_scope.sh /tmp/msg

# Check boundaries
./scripts/check_boundaries.sh check json
```

---

## Team Responsibilities

| Team | Owns | Reviews Required | Contact |
|------|------|------------------|---------|
| **@perimeter-team** | `/lib/sparkline/perimeter/**` | 1 approval | perimeter-lead@ |
| **@platform-team** | Platform infrastructure | 1 approval | platform-lead@ |
| **Both teams** | Shared components | 1 from each | architecture@ |

---

## Troubleshooting

### "Commit scope validation failed"

Your commit message is missing a scope or using an invalid scope.

**Solution**: Use one of: `perimeter:`, `platform:`, `shared:`, `aiad:`, `ci:`

### "Boundary violations detected"

Your code imports modules from the wrong product domain.

**Solution**:
1. Use facade modules for cross-boundary access
2. Move code to the correct domain
3. Request a shared component if legitimately needed

### "CODEOWNERS approval required"

GitLab is enforcing team ownership rules.

**Solution**: Request review from the appropriate team based on file paths.

---

## CI/CD Integration

The GitLab pipeline automatically checks:

1. **Commit scope** - All commits in MR have valid scopes
2. **Module boundaries** - No illegal cross-product imports
3. **Ownership compliance** - Correct approvals obtained

Pipeline stages:
```yaml
stages:
  - validation   # ← Boundary and scope checks
  - build
  - test
  - deploy
```

---

## Migration Plan

### Current Phase: Immediate Discipline (Week 1)
- ✅ Commit hooks deployed
- ✅ CODEOWNERS active
- ✅ CI validation enabled
- ✅ Documentation complete

### Next Phase: Safe Reorganization (Weeks 2-3)
- [ ] Identify ambiguous modules
- [ ] Create facade modules
- [ ] Update import paths
- [ ] Team training sessions

### Future: Optional Extraction
- [ ] Package as library (if needed)
- [ ] Separate CI pipelines
- [ ] Independent deployment

---

## Resources

- **[Full Documentation](./OWNERSHIP.md)** - Complete ownership matrix
- **[Implementation Report](./perimeter-separation-implementation-report.md)** - Detailed implementation
- **[CODEOWNERS](../CODEOWNERS)** - GitLab ownership configuration
- **[AIAD Facade](../lib/sparkline/aiad/facade.ex)** - AIAD access patterns

---

## Quick Reference Card

```bash
# Install hooks (one time)
./scripts/install-hooks.sh

# Check status
./scripts/separation-status.sh

# Find required scope
./scripts/verify_commit_scope.sh --check-scope file.ex

# Commit with scope
git commit -m "perimeter: Your message here"

# Check boundaries
./scripts/check_boundaries.sh check

# Emergency override (logged)
git commit --no-verify
```

---

**Questions?** Contact architecture@company.com

**Last Updated**: 2026-01-24

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
