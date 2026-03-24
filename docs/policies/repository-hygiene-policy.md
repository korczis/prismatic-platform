# Repository Hygiene Policy

**Authority**: ARCHER SUPREME COSMIC CLEARANCE
**Doctrine**: NMND + NWB (NO MERCY, NO DOUBTS + NO WAY BACK)
**Version**: 1.0.0
**Created**: 2026-03-24

---

## Scope

This policy defines **forbidden repository artifacts** — files that MUST NEVER exist in the repository working tree, git index, or git history. Violations are **zero-tolerance doctrine failures** that block commits, CI pipelines, and quality gates.

---

## Forbidden Artifacts

### Apple/macOS Metadata (19 patterns)

| Pattern | Description |
|---------|-------------|
| `._*` | AppleDouble resource fork files |
| `.DS_Store` / `.DS_Store?` | Finder directory metadata |
| `.AppleDouble` | AppleDouble directory |
| `.LSOverride` | Launch Services override |
| `Icon` / `Icon?` | Custom folder icon metadata |
| `.VolumeIcon.icns` | Volume icon |
| `.Spotlight-V100` / `.Spotlight-*` | Spotlight search index |
| `.fseventsd` | File system events daemon |
| `.Trashes` | Trash metadata |
| `.apdisk` | Network disk image |
| `.com.apple.timemachine.donotpresent` | Time Machine marker |
| `.DocumentRevisions-V100` | Document version tracking |
| `.FBCIndex` / `.FBCLockFolder` | Folder attribute indexes |
| `.localized` | Localization marker |

### Windows Metadata (4 patterns)

| Pattern | Description |
|---------|-------------|
| `Thumbs.db` / `ehthumbs.db` | Thumbnail cache |
| `desktop.ini` / `Desktop.ini` | Folder display settings |

### Editor/IDE Swap Files (5 patterns)

| Pattern | Description |
|---------|-------------|
| `*~` | Backup files |
| `*.swp` / `*.swo` / `.*.sw?` | Vim swap files |
| `*.tmp` | Temporary files |

---

## Enforcement Chain (4 layers, convergent)

All layers use the **same canonical detection logic**:

```
Layer 1: .gitignore             → prevents git add
Layer 2: pre-commit hook        → blocks git commit  (.githooks/pre-commit.d/50-apple-metadata-prevention)
Layer 3: justfile targets       → manual validation   (just hygiene-scan / just hygiene-check)
Layer 4: CI/CD pipeline         → blocks merge        (.gitlab-ci/repo-hygiene.yml)
```

### Canonical Scripts

| Script | Purpose |
|--------|---------|
| `scripts/ci/validate_hygiene.sh` | CI/CD hard-fail validator (reused by justfile + CI) |
| `scripts/hygiene/emergency_cleanup.sh` | One-time eradication + scanning |
| `.githooks/pre-commit.d/50-apple-metadata-prevention` | Pre-commit blocking hook |

---

## Developer Responsibilities

### macOS Users

Prevent metadata generation at the OS level:

```bash
# Disable AppleDouble on network volumes
export COPYFILE_DISABLE=1
export COPY_EXTENDED_ATTRIBUTES_DISABLE=1

# Disable .DS_Store on network drives
defaults write com.apple.desktopservices DSDontWriteNetworkStores true
```

### All Contributors

1. Run `just setup` after cloning — hooks are installed automatically
2. Never force-bypass hooks (`--no-verify` is banned by doctrine)
3. If contamination is detected, run `just hygiene-clean`

---

## Violation Classification

| Severity | Trigger | Response |
|----------|---------|----------|
| **BLOCKING** | Any forbidden artifact in staged files | Commit rejected |
| **BLOCKING** | Any forbidden artifact in CI build | Pipeline fails |
| **WARNING** | Any forbidden artifact in working tree (unstaged) | Scan reports it |

---

## Compliance Verification

```bash
just hygiene-scan    # Quick scan for contamination
just hygiene-check   # Full CI-equivalent validation
just hygiene-clean   # Emergency removal
```

---

*NO MERCY, NO DOUBTS — repository hygiene is non-negotiable.*
