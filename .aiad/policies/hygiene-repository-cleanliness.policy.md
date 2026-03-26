# HYGIENE: Repository Cleanliness Policy

**Version**: 1.0.0
**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: Pre-commit BLOCKING (Tier 1)
**Pillar**: HYGIENE (18th pillar)

## Purpose

Prevent OS metadata files, build artifacts, and temporary files from being committed to the repository. These files pollute the repo, cause merge conflicts, and leak environment information.

## Banned File Patterns

### OS Metadata (BLOCKING)

| Pattern | Source | Risk |
|---------|--------|------|
| `.DS_Store` | macOS Finder | Directory metadata leak |
| `Thumbs.db` | Windows Explorer | Thumbnail cache |
| `Desktop.ini` | Windows Shell | Folder configuration |
| `__MACOSX/` | macOS ZIP archives | Archive metadata |
| `.Spotlight-V100/` | macOS Spotlight | Search index |
| `.Trashes/` | macOS Trash | Deleted file references |
| `.fseventsd/` | macOS FSEvents | File system events |
| `ehthumbs.db` | Windows Explorer | Extended thumbnails |

### Build Artifacts (BLOCKING)

| Pattern | Source | Risk |
|---------|--------|------|
| `*.pyc` | Python bytecode | Compiled artifacts |
| `__pycache__/` | Python cache | Bytecode cache directory |
| `*.beam` (outside `_build/`) | Erlang compiled | Compiled modules |
| `*.o` | C/C++ object files | Compiled objects |
| `*.so` | Shared libraries | Binary artifacts |

### Temporary Files (BLOCKING)

| Pattern | Source | Risk |
|---------|--------|------|
| `*.swp` | Vim swap | Editor state |
| `*.swo` | Vim swap | Editor state |
| `*~` | Backup files | Editor backups |
| `.nfs*` | NFS lock files | Network filesystem |

## Enforcement

The HYGIENE pillar is enforced at two levels:

1. **Pre-commit hook (Tier 1 BLOCKING)**: `mix check.doctrines --changed --pillar hygiene` scans staged files for banned patterns and blocks the commit if any are found.

2. **.gitignore**: The repository `.gitignore` should list all banned patterns as a first line of defense. The pre-commit hook catches anything that slips through.

## Validation

```bash
mix check.doctrines --changed --pillar hygiene   # Check staged files
just validate-hygiene                              # Full repository scan
```

## Rationale

- `.DS_Store` files cause unnecessary merge conflicts and leak directory structure
- `Thumbs.db` files are Windows-specific and irrelevant to the project
- `__MACOSX/` directories leak macOS metadata from ZIP extractions
- Build artifacts belong in `.gitignore`, not in the repository
- Temporary files from editors should never be committed
