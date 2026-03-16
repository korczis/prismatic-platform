# RDME README Documentation Policy

**Full Name**: README Documentation Mandatory Everywhere
**Acronym**: RDME
**Authority Level**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: MANDATORY - Pre-commit hook blocking
**Version**: 1.0.0
**Created**: 2026-03-16
**Author**: Tomas Korcak (korczis)

---

## Doctrine Statement

**Every tracked directory in the Prismatic Platform MUST contain a README.md file with bidirectional links to its parent and children. No directory exists as a documentation island - every directory is connected to the navigation graph.**

RDME is the 16th doctrine pillar: **3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+RDME**

---

## Core Principles

### 1. README PRESENCE (MANDATORY)

Every directory tracked by git that contains at least one tracked file MUST have a README.md file.

**Requirements**:
- Every directory with tracked files MUST contain a README.md
- README.md MUST have a title (# heading)
- README.md MUST have a purpose description (at least one paragraph)
- README.md MUST NOT be empty or contain only whitespace

### 2. BIDIRECTIONAL LINKING (MANDATORY)

Every README.md MUST link to its parent directory's README.md AND list links to all immediate child directories that have README.md files.

**Parent Link Requirements**:
- Every non-root README.md MUST contain a link to `../README.md` (or equivalent parent)
- The parent link MUST be clearly labeled (e.g., "Parent", "Up", "Back to")
- Root README.md is exempt from parent link requirement

**Child Link Requirements**:
- Every README.md MUST list links to all immediate subdirectories that contain README.md
- Child links MUST use relative paths (e.g., `./subdir/README.md`)
- Directories without README.md MUST be noted as undocumented (or have RDME:EXEMPT)

### 3. MINIMUM CONTENT STANDARD

Every README.md MUST contain:
- **Title**: `# Directory Name` as first line
- **Purpose**: Brief description of the directory's purpose (1-3 sentences)
- **Navigation**: Parent and child links section
- **Contents Overview**: List of key files or subdirectories (optional for leaf directories)

**Minimum Template**:
```markdown
# Directory Name

Brief description of what this directory contains and its purpose.

## Navigation

- **Parent**: [Parent Directory](../README.md)
- **Children**:
  - [child-a/](./child-a/README.md) - Description
  - [child-b/](./child-b/README.md) - Description

## Contents

- `file1.ex` - Description
- `file2.ex` - Description
```

---

## Checks

| # | Check | Pattern Detected | Risk | Severity |
|---|-------|-----------------|------|----------|
| 1 | Missing README | Directory with tracked files but no README.md | Documentation gap | WARNING |
| 2 | Empty README | README.md with no content or only whitespace | Useless documentation | BLOCKING |
| 3 | No Title | README.md without `# ` heading | Unidentifiable directory | WARNING |
| 4 | No Parent Link | Non-root README.md without parent link | Broken navigation graph | WARNING |
| 5 | Missing Child Links | README.md that doesn't reference existing child READMEs | Incomplete navigation | WARNING |
| 6 | Broken Links | README.md with links to non-existent files | Dead navigation | WARNING |

---

## Compliance Markers

```elixir
# RDME:EXEMPT              - Directory exempt from README requirement
# RDME:NO_CHILDREN         - No child directory listing needed (leaf dir)
# RDME:GENERATED           - Generated directory, README not required
# RDME:DATA                - Data directory, minimal README acceptable
```

**File-level exemption**: Place a `.rdme-exempt` file in a directory to exempt it and all subdirectories.

---

## Excluded Directories

The following directories are automatically excluded from RDME enforcement:

- `_build/` - Elixir build output (generated)
- `deps/` - Elixir dependencies (generated)
- `node_modules/` - Node.js dependencies (generated)
- `.elixir_ls/` - ElixirLS cache (generated)
- `.git/` - Git internal directory
- `.cache/` - Build cache (generated)
- `.venv/` - Python virtual environment (generated)
- `.idea/` - JetBrains IDE config
- `.vscode/` - VS Code config
- `tmp/` - Temporary files
- `cover/` - Coverage output
- `.pack/` - Snapshot packs (generated)

---

## Integration

```bash
just validate-rdme           # Run RDME validation
just validate-rdme-links     # Validate bidirectional link integrity
just rdme-coverage           # Show README coverage report
just rdme-generate-missing   # Generate template READMEs for missing directories
```

---

## Exemptions

- Generated/build directories (see exclusion list above)
- Directories containing only a single file that IS README.md
- IDE configuration directories (`.vscode/`, `.idea/`)
- Directories with `.rdme-exempt` marker file
- Files/directories matching patterns in `.gitignore`

---

## Enforcement Flow

```
git commit (staged files)
  ↓
.githooks/pre-commit.d/38-rdme-enforcement
  ↓
For each staged file:
  1. Check if parent directory has README.md
  2. If new README.md: validate content (title, parent link)
  3. If new directory created: check for README.md
  ↓
Report violations (WARNING mode by default)
Set RDME_BLOCKING=true for strict enforcement
```

---

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-03-16 | Initial RDME doctrine creation |
