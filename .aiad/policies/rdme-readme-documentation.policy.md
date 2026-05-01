# RDME — Povinná README dokumentace všude (README Documentation Mandatory Everywhere)

**Full Name**: README Documentation Mandatory Everywhere
**Acronym**: RDME
**Authority Level**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: MANDATORY - Pre-commit hook blocking
**Verze**: 1.3.0 (L3 promoted to STRICT + supplementary trees 2026-05-01)
**Created**: 2026-03-16
**Author**: Tomas Korcak (korczis)

---

## 🇨🇿 Manažerské shrnutí

Pilíř RDME (README Documentation Mandatory Everywhere) prosazuje pravidlo, že žádný adresář v platformě není dokumentačním ostrovem. Každý sledovaný adresář musí obsahovat README.md s nadpisem, popisem účelu a obousměrnými odkazy: vzhůru na README rodičovského adresáře a dolů na všechny podadresáře, které mají vlastní README. Tím vzniká navigační graf, ve kterém se kdokoli (vývojář, agent, externí kontributor) může pohybovat odshora dolů i odzdola nahoru, aniž by se ztratil ve struktuře 92 umbrella aplikací.

**Proč to platforma vynucuje.** Bez RDME by se znalost organizovala pouze v hlavách jednotlivých kontributorů — což u repository s 15 334 zdrojovými soubory není udržitelné. RDME zajišťuje, že každý adresář má alespoň minimální popis "k čemu slouží a co v něm najdu". To dramaticky zkracuje onboarding čas pro nové vývojáře i AI agenty, kteří strukturu poprvé prozkoumávají. Zároveň RDME poskytuje deterministický mechanizmus, kterým agent (např. /investigate nebo /orchestrate) najde správný kontext pro úkol — projde grafem README od kořene k cíli.

**Co kontroluje pre-commit hook.** Hook `38-rdme-enforcement` při každém commitu sleduje šest typů porušení: chybějící README v adresáři se sledovanými soubory (WARNING), prázdný README (BLOCKING), README bez nadpisu (WARNING), README bez parent linku (WARNING), README bez child linků na existující podadresáře s README (WARNING) a broken linky na neexistující soubory (WARNING). V default módu jsou většinou warningy; nastavením `RDME_BLOCKING=true` se přepne na strict režim a commit padne při jakémkoli porušení.

**Co je vyňato.** Generované adresáře (`_build/`, `deps/`, `node_modules/`, `.elixir_ls/`, `.cache/`, `.venv/`), IDE konfigurace (`.vscode/`, `.idea/`), git interní (`.git/`), dočasné (`tmp/`, `cover/`) a snapshot packs (`.pack/`) jsou automaticky přeskočeny. Konkrétní adresář lze označit markerem `# RDME:EXEMPT` v README nebo souborem `.rdme-exempt`. Pro listové adresáře existuje `# RDME:NO_CHILDREN`, pro datové adresáře `# RDME:DATA` (minimální README stačí).

**Praktický dopad.** Když přidáš nový umbrella app, agent skript nebo modulový adresář, vždy začni vytvořením README s nadpisem, jednou až třemi větami účelu a navigačními odkazy. Šablona je v doktríně — copy-paste a uprav. Validace `just validate-rdme` ti ukáže pokrytí celé platformy a `just rdme-generate-missing` ti vygeneruje šablony pro chybějící adresáře.

### v1.2 rozšíření — vynucování pro vnořené source složky (2026-05-01)

Doposud RDME pilíř vynucoval pouze README na úrovni umbrella aplikace (`apps/<app>/README.md`, L0). Verze 1.2 zavádí level-based vynucování pro celý strom `apps/<app>/lib/**` a `apps/<app>/test/**`:

| Level | Vzor cesty | Pre-commit | CI (`mix check.doctrines`) | Důvod |
|-------|-----------|------------|---------------------------|-------|
| L0 | `apps/<app>/` | BLOCKING | BLOCKING | Stávající chování — žádný app bez README |
| L1 | `apps/<app>/lib/`, `apps/<app>/test/` | WARNING | STRICT (selže) | Library/test root musí být zdokumentovaný |
| L2 | `apps/<app>/lib/<app>/`, `apps/<app>/test/<app>/` | WARNING | STRICT (selže) | Hlavní namespace dir |
| L3 | `apps/<app>/{lib,test}/<app>/<sub>/` | WARNING | STRICT (selže — v1.3 promotion) | Po Phase 3 fill je L3 plně pokryté → ratchet proti regresi |
| L4 | `apps/<app>/{lib,test}/<app>/<sub>/<deeper>/` | WARNING | ADVISORY (info) | Velmi hluboké — info-only |
| L5+ | `apps/<app>/{lib,test}/<...> | WARNING | INFO (silent) | Nepravděpodobně relevantní, neblokuje |
| L1+ supplementary | `apps/<app>/{bench,config,scripts,native}/...` | WARNING | ADVISORY | Pomocné stromy — doplněno v Phase 4 |

**Multi-pass enforcement flow** (4 vrstvy):

1. **Pre-commit hook** `38-rdme-enforcement` — rychlá kontrola staged dirs, blokuje pouze L0
2. **CI doctrine pillar** `mix check.doctrines --pillar rdme` — full nested scan, selže na L1/L2 missing
3. **Audit task** `mix readme.audit` — coverage report po úrovních (read-only, vždy exit 0)
4. **Scaffold task** `mix readme.scaffold` — auto-generuje šablony (default DRY-RUN, `--apply` zapíše)

**Empirický stav před zavedením v1.2** (audit z 2026-05-01): L0=100%, L1=2%, L2=2.5%, L3=5.3%. Cílem v1.2 není okamžité 100% pokrytí na všech úrovních — to by znamenalo masivní commit s 1000+ TODO šablonami. Místo toho: nová doktrína buduje **infrastrukturu pro inkrementální doplnění** (per-app via `mix readme.scaffold --app <name> --apply`) a **zajišťuje, že nový kód nezhoršuje pokrytí** (pre-commit warning + CI gate).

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
# Whole-repo (legacy, bash-based)
just validate-rdme           # Run RDME validation
just validate-rdme-links     # Validate bidirectional link integrity
just rdme-coverage           # Show README coverage report
just rdme-generate-missing   # Generate template READMEs for missing directories

# Source-hierarchy (v1.2, Elixir-native, apps/ scoped)
just rdme-audit-apps         # Coverage report by level (apps/* only)
just rdme-audit-apps-json    # Same, JSON output, persists to .claude/audit/readme/
just rdme-scaffold-apps      # Dry-run of template generation for missing READMEs
just rdme-scaffold-apps-apply  # Actually write template files (idempotent)
just rdme-scaffold-app NAME  # Single-app scaffold (e.g. just rdme-scaffold-app prismatic_core)
```

### Underlying mix tasks

```bash
# Doctrine enforcement (pillar)
mix check.doctrines --pillar rdme              # Full check (includes nested L1/L2)
mix check.doctrines --pillar rdme --changed    # Pre-commit mode (skips nested by default)
mix check.doctrines --pillar rdme --strict     # Force advisory L3+ to be reported

# Coverage / audit
mix readme.audit                               # Text table by level + worst apps
mix readme.audit --json                        # Machine-readable
mix readme.audit --persist                     # Write .claude/audit/readme/latest.json
mix readme.audit --strict --threshold 80       # Fail if coverage < 80%

# Scaffold
mix readme.scaffold                            # DRY-RUN (preview, default)
mix readme.scaffold --apply                    # Actually write files
mix readme.scaffold --app prismatic_core --apply
mix readme.scaffold --strict-only --apply      # Only L1/L2 (strict-tier)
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
| 1.1.0 | 2026-04-28 | CZE bilingual upgrade (Czech management summary) |
| 1.2.0 | 2026-05-01 | Source-hierarchy enforcement (L0..L3+), `mix readme.audit`, `mix readme.scaffold`, multi-pass flow |
| 1.3.0 | 2026-05-01 | L3 promoted from ADVISORY to STRICT (post Phase 3 fill: ~100% L3 coverage); supplementary trees (bench/config/scripts/native) advisory; nested umbrella support |
