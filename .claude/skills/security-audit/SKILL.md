---
name: security-audit
description: Security review against the SEAL doctrine (17 OWASP-mapped static checks) plus dependency vulnerability and supply-chain audits. Load before touching auth, user input handling, secrets, or third-party deps.
argument-hint: [static | deps | supply-chain] [SCOPE]
allowed-tools: Agent, Read, Grep, Glob, Bash, WebFetch
version: 2.0.0
category: security
---

<command-name>security-audit</command-name>

# /security-audit — Security Review

Three real, independent layers — run the ones relevant to the change:

---

## Layer 1: STATIC — SEAL doctrine (source-level, OWASP-mapped)

```bash
mix check.doctrines --pillar seal --changed     # staged files only
mix check.doctrines --pillar seal                # full repo
```

`Mix.Tasks.Check.Doctrines.Seal` runs 17 checks mapped to OWASP Top 10 for Elixir/Phoenix, matched
against actual code patterns in this codebase — not a generic checklist:

| Check | Catches |
|---|---|
| `SQL_INJECTION` | string-interpolated `Repo.query`/`fragment`/raw SQL |
| `CODE_INJECTION` | `Code.eval_string/eval_quoted/eval_file/compile_string` |
| `COMMAND_INJECTION` | `System.cmd`/`:os.cmd` with interpolated input |
| `OPEN_REDIRECT` | `redirect(...)` built from `conn.params`/`params["..."]` |
| Path traversal | `File.*` calls built from `conn`/`params` |
| `UNSAFE_DESERIALIZATION` | `:erlang.binary_to_term/1` without `[:safe]` |
| `MASS_ASSIGNMENT` | `changeset`/`cast` fed raw `conn.params` |
| `INSECURE_RANDOM` | `:rand.uniform`/`:rand.bytes`/`:crypto.rand_bytes` for security-sensitive values |
| SSRF | HTTP client calls (`HTTPoison`/`Finch`/`Req`/`Tesla`) built from request params |
| `IO_INSPECT_PROD` | `IO.inspect`/`dbg` left in |
| `JSON_ATOM_KEYS` | `Jason.decode` with `keys: :atoms` on untrusted input (atom exhaustion) |
| Wildcard CORS | `access-control-allow-origin: *` |
| Weak crypto | MD5/SHA1 on passwords, low bcrypt rounds |
| Hardcoded secrets | `password/secret/api_key/token/... = "literal-8+chars"` |
| Sensitive data in logs | `Logger.*` calls containing password/secret/token/credential |

Exemption: `# SEAL:EXEMPT` on the file (whole-pillar skip) — use narrowly and only with a comment
explaining why the pattern is a false positive, never to silence a real finding.

---

## Layer 2: DEPS — dependency vulnerabilities

```bash
mix deps.health --security     # mix_audit-backed CVE scan, part of the broader deps.health task
mix deps.health --outdated     # available updates (some are security-relevant)
```

---

## Layer 3: SUPPLY-CHAIN

```bash
mix supply_chain.audit --threshold 7.0    # or: just supply-chain-audit [threshold]
mix supply_chain.sbom                     # generate SBOM
mix supply_chain.monitor                  # ongoing monitoring
mix supply_chain.update                   # update workflow
just supply-chain-ci                      # CI-optimized run
just supply-chain-full                    # full workflow (audit + SBOM + ...)
```

---

## Workflow for a security-sensitive change

1. `mix check.doctrines --pillar seal --changed` on the diff before anything else — it's fast and
   catches the highest-signal issues (injection, hardcoded secrets, mass assignment).
2. If the change touches `mix.exs`/`mix.lock`, run Layer 2 (`mix deps.health --security`).
3. For anything touching auth, user-controlled input reaching `File`/`Repo`/`System.cmd`/HTTP
   clients, or deserialization — read the actual code path, don't trust the grep alone; SEAL's
   regexes catch the common shapes, not every variant.
4. Report findings by severity with the exact file:line and the concrete fix (typed rescue,
   parameterized query, allowlist validation) — not a generic "sanitize input" note.

## Rules

- SEAL findings are pattern matches, not proof of exploitability — verify before reporting a
  finding as confirmed, and verify before dismissing one as a false positive.
- Never suggest `# SEAL:EXEMPT` as the fix for a real vulnerability — the fix is closing the hole.
- Dependency and supply-chain layers are separate from the static SEAL scan; a clean SEAL run says
  nothing about a vulnerable third-party package.
