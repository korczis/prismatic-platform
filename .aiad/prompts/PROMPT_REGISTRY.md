# AIAD Prompt Artifact Registry

> 🇨🇿 **Registr AIAD prompt-artefaktů**: ručně udržovaný manifest (Model B dle
> [ADR-025](../../docs/architecture/adr/ADR-025-aiad-prompt-artifact-contract.md)). Tabulka níže je
> strojově čtená nástroji toolchainu — každý artefakt v `.aiad/prompts/*.prompt.md` zde MUSÍ mít řádek
> a každý řádek MUSÍ odpovídat existujícímu souboru. Konzistenci vynucuje
> `scripts/validate-prompt-registry-integration.sh` (`just validate-prompt-registry`).

> **Registry model**: explicit manifest (ADR-025 §7)
> **Artifact contract**: `*.prompt.md` directly in `.aiad/prompts/` (flat; ADR-025 §1-§3)
> **Artifact count**: 14
> **Last updated**: 2026-07-19

## Manifest

Statuses (ADR-025 §6): `active` = supported, contract-guaranteed · `experimental` = present, not yet
guaranteed · `historical` = kept for record · `deprecated` = scheduled for removal.

<!-- aiad-prompt-manifest:begin -->

| id | file | status | version | title |
|----|------|--------|---------|-------|
| architecture-refactor | architecture-refactor.prompt.md | active | 1.0.0 | Architecture Refactor Template |
| bug-fix | bug-fix.prompt.md | active | 1.0.0 | Bug Fix Route Analysis Template |
| component-extract | component-extract.prompt.md | active | 1.0.0 | Component Extraction Template |
| consistency | consistency.prompt.md | active | 1.0.0 | Consistency Alignment Template |
| contract-unify | contract-unify.prompt.md | active | 1.0.0 | Route Contract Unification Template |
| full-repo-doctrine-enforcement-mission | full-repo-doctrine-enforcement-mission.prompt.md | active | 1.0.0 | Full-Repository Doctrine Enforcement Mission |
| garden-compare | garden-compare.prompt.md | experimental | 1.0.0 | Garden Compare Prompt Template |
| garden-extract-preview | garden-extract-preview.prompt.md | experimental | 1.0.0 | Garden Extract Preview Prompt |
| garden-inspire | garden-inspire.prompt.md | experimental | 1.0.0 | Garden Inspire Prompt Template |
| garden-pattern-adopt | garden-pattern-adopt.prompt.md | experimental | 1.0.0 | Garden Pattern Adoption Prompt |
| garden-quick-lookup | garden-quick-lookup.prompt.md | experimental | 1.0.0 | Garden Quick Lookup Prompt |
| pattern-reuse | pattern-reuse.prompt.md | active | 1.0.0 | Pattern Reuse Prompt |
| route-align | route-align.prompt.md | active | 1.0.0 | Route Alignment Prompt Template |
| scripts-consolidation-mission | scripts-consolidation-mission.prompt.md | active | 1.0.0 | Scripts Consolidation Mission |

<!-- aiad-prompt-manifest:end -->

Non-artifact files in this directory (visible to humans, invisible to tooling by contract):
`README.md`, `PROMPT_REGISTRY.md`, `ecosystem-improvement.md` (historical notes),
`public-demo-master-prompt.md` (historical demo prompt).

## Artifact families

### Route-alignment family (active)

`route-align` is the base template; the five specialized variants inherit its structure:

| id | Focus | Key variables |
|----|-------|---------------|
| route-align | core route analysis with topology resolution | `route`, `goal`, `mode`, `quality_level` |
| bug-fix | error diagnosis and remediation | `bug_description`, `error_symptoms`, `severity` |
| consistency | pattern standardization alignment | `primary_pattern`, `style_guide`, `consistency_scope` |
| component-extract | code duplication elimination | `duplication_threshold`, `extraction_scope`, `reuse_pressure` |
| contract-unify | API contract standardization | `api_version`, `contract_format`, `validation_level` |
| architecture-refactor | large-scale architectural changes | `target_architecture`, `migration_strategy`, `risk_tolerance` |

### Mission prompts (active)

| id | Dispatched by |
|----|---------------|
| full-repo-doctrine-enforcement-mission | `/doctrine-mission` (`.aiad/commands/doctrine-mission.md`, `.aiad/workflows/doctrine-mission.workflow.md`, `.claude/skills/doctrine-mission/`) |
| scripts-consolidation-mission | `/scripts-mission` (`.aiad/commands/scripts-mission.md`, `.aiad/workflows/scripts-mission.workflow.md`, `.claude/skills/scripts-mission/`) |
| pattern-reuse | `/pattern` (`.aiad/commands/pattern.md`; mirrored at `apps/prismatic/priv/prompts/garden-aiad/pattern-reuse.md`) |

### Garden family (experimental)

`garden-compare`, `garden-extract-preview`, `garden-inspire`, `garden-pattern-adopt`,
`garden-quick-lookup` — prompt-spec style templates for garden repository research. Currently not
referenced by any command, workflow, or skill; promote to `active` only when a consumer exists.

## Variable syntax (ADR-025 §5)

- `{{identifier}}` — identifier matches `[a-z][a-z0-9_]*`
- `{{identifier | default: "value"}}` — optional variable with documented default
- Handlebars control tokens pass through: `{{#if …}}`, `{{#unless …}}`, `{{#each …}}`, `{{/if}}`, `{{else}}`
- Single braces are always literal (`{json}`, `%{elixir: "map"}` are not variables)

## CLI

The toolchain consists of exactly these entry points (nothing else is implemented):

```bash
scripts/aiad-prompt-list.sh [--format=table|json] [--filter=PATTERN]
scripts/aiad-prompt-render.sh <id> [--route=… --goal=… --vars=… --strict --output=FILE …]
scripts/aiad-prompt-validate.sh [artifact] [--strict] [--format=report|json|summary]
scripts/validate-prompt-registry-integration.sh [--report]   # also: just validate-prompt-registry
```

See [README.md](README.md) for the full workflow (adding a prompt, deprecating, troubleshooting).
