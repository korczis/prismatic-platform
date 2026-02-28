# AIAD SIX SIGMA PSYCHO MODE - Tamper Guard

**Version**: 1.0.0
**Status**: Active
**Classification**: L3 - Maximum Protection

## Overview

Tamper Guard provides comprehensive protection for critical AIAD infrastructure files. It enforces file integrity through contract digest verification, evidence logging, and CI/CD integration.

## Protected Paths (L3 - PSYCHO MODE)

| Path | Description | Protection Level |
|------|-------------|------------------|
| `.aiad/` | AIAD standard, agents, policies | L3 - Critical |
| `.gitlab-ci.yml` | CI/CD pipeline configuration | L3 - Critical |
| `scripts/hooks/` | Git hook enforcement scripts | L3 - Critical |
| `lib/mix/tasks/aiad.*` | Quality enforcement mix tasks | L3 - Critical |
| `apps/prismatic/lib/prismatic/aiad/` | Quality guards implementation | L3 - Critical |
| `.github/CODEOWNERS` | Code ownership definitions | L3 - Critical |
| `apps/prismatic_safety/` | Safety and guardrail modules | L3 - Critical |

## Files in This Directory

| File | Purpose |
|------|---------|
| `contract_digest.json` | SHA-256 hashes of all protected files |
| `evidence.json` | Audit trail of modification attempts |
| `evidence.jsonl` | Append-only audit log (JSONL format) |
| `README.md` | This documentation |

## Commands

```bash
# Verify all protected files
mix aiad.tamper_guard --verify

# Generate new contract digest (after authorized changes)
mix aiad.tamper_guard --generate

# Force regenerate digest
mix aiad.tamper_guard --generate --force

# Check specific file
mix aiad.tamper_guard --check .github/CODEOWNERS

# Pre-commit verification
mix aiad.tamper_guard --pre-commit

# List protected paths
mix aiad.tamper_guard --list

# View evidence log
mix aiad.tamper_guard --evidence

# Verbose output
mix aiad.tamper_guard --verify --verbose

# JSON output
mix aiad.tamper_guard --verify --output json
```

## Exit Codes

| Code | Meaning |
|------|---------|
| 0 | All protected files verified |
| 1 | Tampering detected in non-critical files |
| 2 | Tampering detected in critical files |
| 3 | Contract digest mismatch or missing |
| 4 | Evidence integrity violation |

## Contract Digest

The contract digest (`contract_digest.json`) contains SHA-256 hashes of all protected files. It serves as the baseline for tamper detection.

**Structure**:
```json
{
  "version": "1.0.0",
  "generated_at": "2025-12-26T12:00:00Z",
  "digest": "abc123...",
  "file_count": 150,
  "files": {
    ".github/CODEOWNERS": "sha256hash...",
    ".gitlab-ci.yml": "sha256hash..."
  },
  "metadata": {
    "generator": "Prismatic.AIAD.TamperGuard",
    "protected_paths": [...],
    "critical_files": [...]
  }
}
```

## Evidence Log

The evidence log (`evidence.json`) records all modification attempts to protected files.

**Entry Structure**:
```json
{
  "timestamp": "2025-12-26T12:00:00Z",
  "event": {
    "type": "tampering_detected",
    "files": [".github/CODEOWNERS"],
    "critical": true
  },
  "user": "korczis",
  "git_branch": "feature/xyz",
  "ci_job": "123456"
}
```

## CI/CD Integration

Tamper Guard is integrated into GitLab CI/CD:

1. **tamper_guard:verify** - Runs on every pipeline
2. **tamper_guard:critical_check** - Detects critical file changes in MRs
3. **tamper_guard:audit** - Generates audit reports (main branch)
4. **tamper_guard:scheduled** - Daily verification

## CODEOWNERS Integration

CODEOWNERS file enforces approval requirements:

- **L1**: Standard review (any file)
- **L2**: Security-critical (CI/CD, config, core code)
- **L3**: PSYCHO MODE (cannot be bypassed, requires owner + audit)

## Workflow

### Normal Development

1. Modify non-protected files
2. Pre-commit hook runs tamper guard check
3. Commit proceeds normally

### Protected File Modification

1. Modify protected file
2. Pre-commit hook detects change
3. Warning logged, evidence recorded
4. Commit proceeds (requires MR approval)
5. MR blocks without CODEOWNERS approval

### Critical File Modification

1. Modify critical file (e.g., CODEOWNERS)
2. Pre-commit hook BLOCKS commit
3. Evidence recorded
4. Must create MR and get explicit approval
5. Only mergeable via approved MR

## Security Considerations

- Contract digest is self-protected
- Evidence log has integrity hash
- Evidence cannot be deleted (append-only audit)
- CI/CD verification runs independently
- Pre-commit hooks prevent direct commits

## Regenerating Contract Digest

After **authorized** changes to protected files:

```bash
# Verify current state
mix aiad.tamper_guard --verify

# Regenerate digest
mix aiad.tamper_guard --generate --force

# Verify new digest
mix aiad.tamper_guard --verify

# Commit new digest
git add .aiad/tamper_guard/contract_digest.json
git commit -m "chore(aiad): update tamper guard contract digest"
```

## Troubleshooting

### "Contract digest not found"

```bash
mix aiad.tamper_guard --generate
```

### "Tampering detected" (false positive)

```bash
# Check if authorized change
mix aiad.tamper_guard --verify --verbose

# If authorized, regenerate digest
mix aiad.tamper_guard --generate --force
```

### "Evidence integrity violation"

The evidence log has been modified externally. This is a security incident.

1. Review evidence log manually
2. Check git history for unauthorized changes
3. Contact security team
4. Restore from backup if needed

---

**NO MERCY, NO DOUBTS** - Tamper protection enforced without compromise.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
