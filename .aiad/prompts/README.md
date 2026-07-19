# `.aiad/prompts/` — AIAD Prompt Artifacts

> 🇨🇿 **Účel adresáře**: kanonický root souborových AIAD prompt-artefaktů (šablony pro route-align
> rodinu, mission prompty a experimentální garden šablony). Kontrakt definuje
> [ADR-025](../../docs/architecture/adr/ADR-025-aiad-prompt-artifact-contract.md); statusy a verze drží
> manifest v [PROMPT_REGISTRY.md](PROMPT_REGISTRY.md). Tento adresář **není** domovem legacy knihovny
> `.claude/prompts/` — ta je samostatná a mimo tento kontrakt (dispozice odložena, viz Phase 02A report).

## What belongs here

- **Artifacts**: files matching `*.prompt.md` directly in this directory (flat — subdirectories are
  invisible to the tooling). Each artifact needs a manifest row in `PROMPT_REGISTRY.md`.
- **Registry docs**: `PROMPT_REGISTRY.md` (manifest) and this `README.md`.
- Nothing else. ADRs go to `docs/architecture/adr/`, reports to `docs/reports/`.

## Artifact contract (ADR-025, short form)

- **Identity**: `id` = filename without `.prompt.md` (`route-align.prompt.md` → `route-align`).
- **Mandatory metadata**: first non-empty line is a `# Title`; at least one `> **Key**: value` or
  `**Key**: value` line within the first 15 lines.
- **Status** (in the manifest): `active` | `experimental` | `historical` | `deprecated`.
- **Variables**: `{{identifier}}` (snake_case), optional `{{identifier | default: "value"}}`,
  Handlebars control tokens (`{{#if …}}`…) pass through. **Single braces are literal** — JSON and
  Elixir map examples in prompt bodies are safe.

## Tooling

```bash
# List artifacts (table or JSON)
scripts/aiad-prompt-list.sh
scripts/aiad-prompt-list.sh --format=json --filter=garden

# Render an artifact (stdout by default; deterministic; read-only unless --output)
scripts/aiad-prompt-render.sh route-align --route="/admin/users/:id/edit" --goal="align with CRUD pattern"
scripts/aiad-prompt-render.sh full-repo-doctrine-enforcement-mission          # no variables required
scripts/aiad-prompt-render.sh bug-fix --route="/api/v1/reports" --goal="fix 500" \
    --bug-description="500 on large datasets" --strict

# Validate the corpus (read-only; exit 0 = pass, 1 = validation errors, 2 = usage error)
scripts/aiad-prompt-validate.sh
scripts/aiad-prompt-validate.sh route-align --verbose

# Full registry/corpus/reference integration check
scripts/validate-prompt-registry-integration.sh
just validate-prompt-registry
```

Renderer safety: template resolution is confined to this directory — absolute paths, `../` traversal,
nested paths and symlinks are rejected; `--help`/`--version`/error paths create no files or
directories; `--output` refuses to overwrite without `--force` and writes atomically.

## How to add a prompt

1. Create `<id>.prompt.md` here (flat), starting with `# Title` + a metadata line
   (e.g. `> **Template**: what it is`).
2. Add a manifest row to `PROMPT_REGISTRY.md` (id, file, status, version, title). New prompts start
   as `experimental` unless a command/workflow/skill consumes them.
3. Run `scripts/aiad-prompt-validate.sh <id>` and `just validate-prompt-registry` — both must pass.
4. If a command/skill/workflow dispatches the prompt, reference the artifact path
   (`.aiad/prompts/<id>.prompt.md`) in that file; the integration validator checks the reference.

## How to deprecate a prompt

1. Change its manifest `status` to `deprecated` (or `historical` if kept for record).
2. Remove or update references in `.aiad/commands/`, `.aiad/workflows/`, `.claude/skills/`.
3. Run `just validate-prompt-registry`. Delete the file (and its manifest row) in a later change once
   nothing references it.

## Troubleshooting

| Symptom | Cause / fix |
|---------|-------------|
| `not registered in PROMPT_REGISTRY.md manifest` | add the manifest row (step 2 above) |
| `registry row without file` (integration validator) | manifest row points to a deleted/renamed file — fix the row |
| `malformed variable '{{…}}'` | identifier must match `[a-z][a-z0-9_]*`; only `\| default: "…"` may follow it |
| `Invalid artifact identifier` from render/validate | you passed a path — use the bare id or filename; traversal is rejected by design |
| `Output file exists` from render | pass `--force` to overwrite |
| empty corpus | validator warns and exits 0 (documented behavior); list prints an empty table |

## Non-artifact files currently present

`ecosystem-improvement.md` and `public-demo-master-prompt.md` are historical notes outside the
artifact contract (documented in the registry). They are not listed, rendered, or validated.
