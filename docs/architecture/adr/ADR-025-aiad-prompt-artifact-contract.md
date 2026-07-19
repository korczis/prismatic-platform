# ADR-025: AIAD Prompt Artifact Contract

> 🇨🇿 **Shrnutí**: Micro-ADR definující kontrakt souborových AIAD prompt-artefaktů: co je artefakt,
> kanonický root, identita, povinná metadata, gramatika proměnných, statusová sémantika, model registru
> (explicitní manifest) a kontrola křížových referencí. Rozsah je záměrně omezen na file-prompt toolchain
> (Phase 02A) — runtime prompt systémy a perzistence jsou mimo rozsah.

- **Status**: Accepted
- **Date**: 2026-07-19
- **Phase**: prompt-system Phase 02A (`docs/reports/prompt-system/phase-02a/`)
- **Evidence base**: Phase 01 archaeology (`docs/reports/prompt-system/09-evidence-ledger.md`,
  findings PROMPT-004/005/006/010/011/019) + Phase 02A baseline reverification

## Context

The committed AIAD prompt corpus (`.aiad/prompts/`), its shell tooling
(`scripts/aiad-prompt-{list,render,validate}.sh`), its registry (`PROMPT_REGISTRY.md`) and its
documentation do not agree: the registry documents 6 of 14 artifacts and advertises 6 nonexistent CLI
verbs plus fabricated analytics; the validator crashes on its own corpus; the renderer permits path
traversal; three metadata dialects coexist. Four tools each carry an independent discovery glob.

## Decisions

### 1. What qualifies as an AIAD prompt artifact

A file matching `*.prompt.md` located **directly** in the canonical root (flat, no recursion, symlinks
excluded). Everything else in the root (`README.md`, `PROMPT_REGISTRY.md`, loose `.md` notes,
subdirectories) is **not** an artifact and is invisible to discovery.

### 2. Canonical root

`.aiad/prompts/` — anchored at the git repository root (`git rev-parse --show-toplevel`), overridable
via `AIAD_PROMPT_ROOT` for tests only. This decides the root **for this file toolchain only**; it does
not crown a platform-wide prompt canon (runtime systems out of scope).

### 3. Identity

`id` = filename without the `.prompt.md` suffix (e.g. `route-align`). Because the root is flat, the id
is unique by construction; the validator still fails on case-insensitive collisions (macOS/APFS) and on
duplicate ids in the registry. Duplicate diagnostics print both conflicting paths.

### 4. Mandatory file metadata

Kept deliberately compatible with the existing corpus (no mass rewrite):

1. first non-empty line is a `# Title` heading;
2. within the first 15 lines, at least one metadata line: either blockquote (`> **Key**: value`) or
   bold-inline (`**Key**: value`).

Status, version, and title-of-record live in the **registry manifest**, not in each file (three
existing metadata dialects would otherwise need harmonizing — deferred).

### 5. Supported variable syntax

- Variable: `{{identifier}}` where `identifier` matches `[a-z][a-z0-9_]*` (snake_case, no dots).
- Optional default: `{{identifier | default: "value"}}`.
- Handlebars/Mustache control tokens pass through untouched: block open `{{#name …}}` (e.g. `{{#if …}}`,
  `{{#each …}}`, `{{#lookup_table}}`), block close `{{/name}}`, `{{else}}`, and comparison forms inside
  `#if` blocks.
- **Single braces are literal** (`{json}`, `%{elixir: "map"}`, `{"json": true}` are never variables).
- Malformed (validation errors): `{{}}`, `{{bad name}}` (spaces outside default/control forms),
  `{{a.b}}` (dots unsupported), unclosed `{{…` at end of line.

### 6. Status semantics

Registry-declared, one of:

| Status | Meaning | Validator | Renderer |
|--------|---------|-----------|----------|
| `active` | supported, contract-guaranteed | must pass fully | renders; smoke-tested |
| `experimental` | present, not yet guaranteed | grammar must pass; metadata gaps are warnings | renders with a stderr notice |
| `historical` | kept for record | grammar checked; excluded from support guarantees | renders with a stderr notice |
| `deprecated` | scheduled for removal | as historical | renders with a stderr notice |

Classification of the current corpus: 9 × active (route-align family ×6,
full-repo-doctrine-enforcement-mission, scripts-consolidation-mission, pattern-reuse),
5 × experimental (garden-* — exist, currently unreferenced by any command/skill/workflow).

### 7. Registry model — Model B, explicit manifest

`PROMPT_REGISTRY.md` is a hand-maintained manifest containing a machine-parsable table
(`| id | file | status | version | title |`). The integration validator checks **both directions**
(every manifest row resolves to a file; every discovered artifact has a row) and rejects fabricated
analytics markers. A glob-generated registry was rejected because the corpus contains experimental
artifacts that must not be auto-promoted to supported status.

### 8. Cross-reference checking

`scripts/validate-prompt-registry-integration.sh` scans `.aiad/commands/**`, `.aiad/workflows/**`,
`.claude/skills/**`, and `CLAUDE.md` for `.aiad/prompts/<name>` references and fails on any reference
to a missing file. It also verifies that documented CLI verbs correspond to existing scripts and that
the route-align functional-layer paths in `CLAUDE.md` exist.

### 9. `.claude/prompts/` in this phase

Declared a **separate legacy prompt library, out of this contract's corpus**. `.aiad/prompts/README.md`
stops describing its contents (Phase 01 finding PROMPT-010). Migration/disposition is deferred to a
later phase and requires an owner decision, not tooling.

### 10. Explicitly out of scope

Runtime prompt systems (S1–S5 of the Phase 01 topology), Ecto schemas, migrations, queues, LiveViews,
controllers, provider adapters, supervision trees, `apps/prismatic/priv/prompts/**` corpus and its sync,
`docs/prompts/**` skeletons, `.claude/prompts/**` content, `docs/development/route-alignment-dx-*` docs
(outside Phase 02A path allowlist — deferred).

## Consequences

- One shared discovery library (`scripts/lib/aiad-prompt-lib.sh`) feeds all four tools — no more four
  independent globs.
- The validator becomes read-only (the mutating `--fix` mode is removed).
- The renderer refuses traversal/absolute/symlink/ambiguous inputs and is side-effect-free for
  `--help`/`--version`/error paths.
- The registry loses its fabricated analytics and nonexistent CLI verbs; drift becomes a CI-checkable
  failure via `just validate-prompt-registry`.
- The misfiled ADR (`.aiad/prompts/exdoc-docs-portal/ADR-2026-07-12-exdoc-docs-portal.md`) is
  classified MISFILED but its relocation is **deferred**: `config/runtime.exs:1006` and
  `apps/prismatic/lib/prismatic/docs_portal.ex:36` (forbidden paths for Phase 02A) reference its
  current location. It sits in a subdirectory, so it is invisible to the flat discovery contract
  either way.
