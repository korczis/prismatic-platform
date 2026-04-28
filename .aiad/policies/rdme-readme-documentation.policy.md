# RDME — Povinná README dokumentace všude (README Documentation Mandatory Everywhere)

**Full Name**: README Documentation Mandatory Everywhere
**Acronym**: RDME
**Authority Level**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: MANDATORY - Pre-commit hook blocking
**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Created**: 2026-03-16
**Author**: Tomas Korcak (korczis)

---

## 🇨🇿 Manažerské shrnutí

Pilíř RDME (README Documentation Mandatory Everywhere) prosazuje pravidlo, že žádný adresář v platformě není dokumentačním ostrovem. Každý sledovaný adresář musí obsahovat README.md s nadpisem, popisem účelu a obousměrnými odkazy: vzhůru na README rodičovského adresáře a dolů na všechny podadresáře, které mají vlastní README. Tím vzniká navigační graf, ve kterém se kdokoli (vývojář, agent, externí kontributor) může pohybovat odshora dolů i odzdola nahoru, aniž by se ztratil ve struktuře 92 umbrella aplikací.

**Proč to platforma vynucuje.** Bez RDME by se znalost organizovala pouze v hlavách jednotlivých kontributorů — což u repository s 15 334 zdrojovými soubory není udržitelné. RDME zajišťuje, že každý adresář má alespoň minimální popis "k čemu slouží a co v něm najdu". To dramaticky zkracuje onboarding čas pro nové vývojáře i AI agenty, kteří strukturu poprvé prozkoumávají. Zároveň RDME poskytuje deterministický mechanizmus, kterým agent (např. /investigate nebo /orchestrate) najde správný kontext pro úkol — projde grafem README od kořene k cíli.

**Co kontroluje pre-commit hook.** Hook `38-rdme-enforcement` při každém commitu sleduje šest typů porušení: chybějící README v adresáři se sledovanými soubory (WARNING), prázdný README (BLOCKING), README bez nadpisu (WARNING), README bez parent linku (WARNING), README bez child linků na existující podadresáře s README (WARNING) a broken linky na neexistující soubory (WARNING). V default módu jsou většinou warningy; nastavením `RDME_BLOCKING=true` se přepne na strict režim a commit padne při jakémkoli porušení.

**Co je vyňato.** Generované adresáře (`_build/`, `deps/`, `node_modules/`, `.elixir_ls/`, `.cache/`, `.venv/`), IDE konfigurace (`.vscode/`, `.idea/`), git interní (`.git/`), dočasné (`tmp/`, `cover/`) a snapshot packs (`.pack/`) jsou automaticky přeskočeny. Konkrétní adresář lze označit markerem `# RDME:EXEMPT` v README nebo souborem `.rdme-exempt`. Pro listové adresáře existuje `# RDME:NO_CHILDREN`, pro datové adresáře `# RDME:DATA` (minimální README stačí).

**Praktický dopad.** Když přidáš nový umbrella app, agent skript nebo modulový adresář, vždy začni vytvořením README s nadpisem, jednou až třemi větami účelu a navigačními odkazy. Šablona je v doktríně — copy-paste a uprav. Validace `just validate-rdme` ti ukáže pokrytí celé platformy a `just rdme-generate-missing` ti vygeneruje šablony pro chybějící adresáře.

## Original English specification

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
