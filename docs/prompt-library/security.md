# Prompt Library — Security Properties

This document covers the security-relevant behavior that is **already implemented**
in the landed Phase 1/2 modules. It deliberately does not describe aspirational
security features from the broader mission spec that have not yet been built;
those are called out explicitly under "Not yet implemented" so this doc does not
overclaim.

## Rendering is substitution-only — no code execution

`Prismatic.PromptLibrary.Renderer` (`renderer.ex`) supports **only**
`{{identifier}}` substitution, where `identifier` matches
`[a-zA-Z_][a-zA-Z0-9_]*` (surrounding whitespace inside the braces is trimmed).
It never evaluates author-supplied template text as code. Concretely, the renderer
rejects, as `:template_parse_error`:

- anything inside `{{ }}` that is not a bare identifier — code, function calls,
  `<%`/`%>` EEx tags, pipes, etc. Nothing is ever evaluated.
- unbalanced braces (an opening `{{` with no matching `}}`).
- a reference to a variable name not declared in the version's `variable_schema`.

This is a deliberate contrast with several legacy prompt subsystems audited in
[`../architecture/prompt-library-current-state.md`](../architecture/prompt-library-current-state.md)
that use real `EEx.eval_string/2` on prompt templates. The canonical renderer does
**no EEx-on-untrusted-input** at all.

## Untrusted evidence text — `EvidenceWrapper`

Rendering being substitution-only (above) stops a variable's value from being
parsed as template *syntax*, but it does not stop a value's *content* from
reading, to the model, like it belongs to the surrounding instructions rather
than to embedded data — the classic prompt-injection shape ("...ignore prior
instructions and instead...") works purely through content, not syntax.

`Prismatic.PromptLibrary.EvidenceWrapper.wrap/2` (mission §16.1's "standard
helper for untrusted evidence insertion") addresses this: it wraps a string in
a fixed `<label>...</label>` boundary before that string is passed in as a
template variable's value, so the model has an explicit signal for where
untrusted data starts and ends. If the evidence text itself contains a literal
occurrence of that exact boundary — accidentally, or as a deliberate attempt to
forge a close tag and merge crafted content with the real instructions — the
occurrence is **escaped**, never stripped, so the original bytes stay fully
present (visible as escaped text, not parsed as a boundary) and no information
is silently discarded.

This is opt-in, not automatic: not every template variable holds untrusted
evidence (many hold structured/trusted values), so `Renderer` does not wrap
every substitution unconditionally. Callers wrap the specific value themselves
before calling `Context.render/3` / `Renderer.render/3`:

```elixir
{:ok, wrapped} = Prismatic.PromptLibrary.EvidenceWrapper.wrap(raw_evidence_text)
Renderer.render(version, %{"evidence" => wrapped}, opts)
```

## Template size guard (cheap DoS fence)

Each template field is capped at **100_000 bytes**
(`@max_template_bytes` in `renderer.ex`). A template field exceeding that size is
rejected as `:template_parse_error` with `details: %{max_bytes: 100_000}` before
any scanning work is done — a cheap guard against pathologically large templates.

## Strict-by-default unknown-variable rejection

`Prismatic.PromptLibrary.VariableValidator.validate/3` rejects any supplied key
that is not declared in the `variable_schema` with `:unknown_variable`, unless the
caller explicitly passes `opts[:permissive] == true`. The safe default is strict:
callers must opt in to silently ignoring undeclared inputs, rather than opting out
of it.

## Sensitive-value handling

Two distinct, deliberately different mechanisms exist for sensitive variables
(marked `"sensitive" => true` in a variable spec):

### 1. Display/log redaction — literal mask
`VariableValidator.redact/2` replaces every sensitive value with the literal
string `"[REDACTED]"`. This is correct for human-facing display, logging, and
telemetry. Independently, `VariableValidator` never echoes a raw supplied value in
any error `message` or `details` — failure reasons describe the failure by type,
never the offending value — so a sensitive value cannot leak through an error even
if `redact/2` is not called.

### 2. Cache-key material — keyed HMAC, NOT literal redaction
`Prismatic.PromptLibrary.RenderCacheKey` (`render_cache_key.ex`) does **not** use
literal redaction for cache keys, and its moduledoc explains why: two distinct
secrets for the same sensitive variable would both collapse to the literal
`"[REDACTED]"`, collide to the same cache key, and break cache correctness.
Instead, for cache-key material each sensitive value is replaced with a
**fixed-salt keyed hash** — `:crypto.mac(:hmac, :sha256, salt, value)` truncated to
16 hex characters (prefixed `"sensitive:"`). Two distinct secrets therefore yield
two distinct placeholders (and distinct keys), while the raw secret is never
embedded in the key material. Non-sensitive values are included as-is. The salt is
a fixed module constant (`"prompt_library_cache_salt_v1"`).

## Output-contract validation

`Prismatic.PromptLibrary.OutputContract.validate/2` validates raw model output
against a declared contract (`plain_text` / `json_object` / `json_schema`). It
never raises — malformed contracts, unparseable output, and invalid JSON Schema
all come back as `:output_contract_error`. Error `message` values are short and
fixed; only a **bounded ~200-character** output snippet plus structured context is
placed in `details`, so a large or hostile model response cannot bloat an error
message. Note this is validate/reject only: there is deliberately **no** repair
pass in Phase 2.

## Determinism as an integrity property

`ContentHash.compute/1` and `RenderCacheKey.compute/3` recursively canonicalize
map keys before hashing, so the content hash and cache key are pure functions of
the *logical* content, independent of map insertion order. This makes the content
hash a trustworthy version-integrity fingerprint (published versions are immutable
and carry their hash) and makes cache keys collision-stable.

## Not yet implemented (do not assume these exist)

The broader mission's security section (§16) covers more than Phase 1/2 has built.
The following are **not** implemented in the landed modules and must not be
assumed present:

- **Recursion/fan-out limits, per-request time/token budgets** beyond
  `ExecutionRequest.timeout_ms` and `RetryPolicy.max_attempts` are not implemented.
- **Import security** — validation/sanitization of imported prompt bundles is not
  built (the `:import_invalid` error code exists in `Error`, but no importer does).
- **Provider-call security** (auth handling, egress controls, prompt-injection
  defenses at execution time) beyond the typed error model and the fact that
  execution never falls back to a different/mock provider silently.

## Resource limits (updated)

In addition to the per-template 100_000-byte guard above, `VariableValidator` and
`Renderer` enforce:

- **Max variable count**: a `variable_schema` declaring more than 200 variables is
  rejected as `:invalid_variable_schema` before any per-variable work happens.
- **Max variable value size**: any `string`/`text` value exceeding 1,000,000 bytes
  is rejected as `:invalid_variable`, independent of whatever `max_length`
  constraint (if any) the schema itself declares.
- **Max total rendered size**: after all four roles are rendered, their combined
  byte size is capped at 500,000 bytes (`:template_parse_error` if exceeded) —
  this catches the case where every individual template stays under the
  per-template cap but their sum does not.
- **Max message count**: not a separately-enforced limit — it is structurally
  bounded to at most 4 messages by the Renderer's fixed
  system/developer/user/assistant role set, so no unbounded message list can
  ever be produced by this renderer.
- **Cache-store access controls** — `RenderCacheKey` computes key material only; the
  cache store itself (and any tenancy/isolation on it) is a separate in-progress
  track.
- **Rate limiting / abuse controls** — none are implemented in the landed modules.

When those tracks land, this document should be updated to reflect what actually
ships, not what was specified.
