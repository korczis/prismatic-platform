# SEAL — Absolutní zámek bezpečnostní vymahatelnosti (Security Enforcement Absolute Lock)

**Verze**: 2.1.0 (CZE bilingual upgrade 2026-04-28)
**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: MANDATORY — Pre-commit hook + CI pipeline
**Status**: ACTIVE (AKTIVNÍ)
**OWASP Coverage**: A01, A02, A03, A05, A08

---

## 🇨🇿 Manažerské shrnutí

SEAL je bezpečnostní pilíř, který platforma vynucuje s nulovou tolerancí. Jeho úkolem je zachytit OWASP Top 10 zranitelnosti v okamžiku commitu — tedy dříve, než se zranitelný kód dostane do CI, do code review, do staging prostředí, nebo do produkce. Tato třívrstvá obrana kombinuje rychlý pre-commit hook (bash, grep-based), Mix task pro CI integraci (regex-based, JSON výstup) a hluboký AST checker (Macro.prewalk, sémantická analýza). Každá vrstva je samostatná a všechny tři musí projít.

SEAL pokrývá dvanáct konkrétních kontrol napříč pěti kategoriemi z OWASP. **Injection (A03)** zahrnuje SQL injection přes interpolaci v `fragment(...)`, code injection přes `Code.eval_string/eval_quoted` a command injection přes `System.cmd` s `#{}` interpolací. **Broken Access Control (A01)** detekuje open redirect z neověřených parametrů, path traversal s uživatelem řízenou cestou a mass assignment přes raw `conn.params` předané do changesetu. **Sensitive Data Exposure (A02)** chytá hardcoded hesla, API klíče, tokeny a credentials přímo v kódu, plus citlivá data v logovacích zprávách. **Insecure Deserialization (A08)** blokuje `:erlang.binary_to_term/1` bez `[:safe]` opce a uživatelský vstup pipovaný do `File/System/Code/:os` operací. **Security Misconfiguration (A05)** detekuje použití nešifrovaného `:rand` pro security tokens a SSRF přes HTTP klienty s uživatelem řízeným URL.

Každá kontrola má jasné severity (CRITICAL, HIGH, MEDIUM) a jasnou cestu k bezpečnému patternu. Místo string interpolace v SQL se používají parameterized queries: `fragment("column = ?", ^value)` nebo `Repo.query("SELECT * FROM t WHERE id = $1", [user_id])`. Místo hardcoded hesla `System.get_env("API_KEY")` nebo `Application.get_env(:my_app, :secret_key)`. Místo `System.cmd("ls #{user_input}")` explicitní seznam argumentů `System.cmd("ls", ["-la", validated_dir])`. Místo `:rand.uniform/1` pro tokeny `:crypto.strong_rand_bytes(32) |> Base.url_encode64()`.

Když je výjimka opodstatněná — například raw SQL pro pokročilý postgres dotaz manuálně sanitovaný, nebo `:rand` pro jitter mimo bezpečnostní kontext — používají se `# SEAL:*` markery se zdůvodněním. Tato exemption je vědomé přijetí rizika a vytváří auditovatelnou stopu pro pozdější bezpečnostní review. Soubory v `test/`, `config/`, migracích a v samotné SEAL infrastruktuře jsou automaticky vyňaty, protože tam jsou nebezpečné vzory očekávané a kontrolované. Porušení SEAL je commit-blocking a v CI selže pipeline — bezpečnostní pilíř netoleruje žádný "fix later" přístup.

## Original English specification

## Purpose

Enforce security best practices across the Prismatic Platform by detecting OWASP Top 10 vulnerabilities at commit time. SEAL provides a three-layer defense:

1. **Pre-commit hook** (bash, grep-based) — fast, blocks commits
2. **Mix task** (Elixir, regex-based) — CI integration, JSON output
3. **AST checker** (Elixir, Macro.prewalk) — deep semantic analysis

---

## 12 Security Checks

### Injection (OWASP A03:2021)

| # | Check | Pattern | Risk | Severity |
|---|-------|---------|------|----------|
| 1 | **SQL_INJECTION** | String interpolation in `Repo.query`/`fragment`/`SQL.query` | SQL injection | CRITICAL |
| 2 | **CODE_INJECTION** | `Code.eval_string/eval_quoted/eval_file/compile_string` | Arbitrary code execution | CRITICAL |
| 3 | **COMMAND_INJECTION** | `System.cmd/:os.cmd` with `#{}` interpolation | OS command injection | CRITICAL |

### Broken Access Control (OWASP A01:2021)

| # | Check | Pattern | Risk | Severity |
|---|-------|---------|------|----------|
| 4 | **OPEN_REDIRECT** | `redirect()` using `conn.params[]/params[""]` | Phishing vector | HIGH |
| 5 | **PATH_TRAVERSAL** | `File.*` with user-controlled interpolated path | Directory traversal | CRITICAL |
| 6 | **MASS_ASSIGNMENT** | Raw `conn.params` passed to `changeset()/cast()` | Privilege escalation | HIGH |

### Sensitive Data Exposure (OWASP A02:2021)

| # | Check | Pattern | Risk | Severity |
|---|-------|---------|------|----------|
| 7 | **HARDCODED_SECRET** | `password/secret/api_key/token/credential/private_key/signing_key = "..."` (8+ chars) | Credential exposure | CRITICAL |
| 8 | **LOG_SENSITIVE** | `Logger.*` with `password/secret/token/api_key/private_key/credential` | Data leakage to logs | HIGH |

### Insecure Deserialization (OWASP A08:2021)

| # | Check | Pattern | Risk | Severity |
|---|-------|---------|------|----------|
| 9 | **UNSAFE_DESERIALIZATION** | `:erlang.binary_to_term/1` without `[:safe]` option | Atom table exhaustion, RCE | CRITICAL |
| 10 | **UNSAFE_INPUT** | `params[""]` piped to `File/System/Code/:os` | Input injection | CRITICAL |

### Security Misconfiguration (OWASP A05:2021)

| # | Check | Pattern | Risk | Severity |
|---|-------|---------|------|----------|
| 11 | **INSECURE_RANDOM** | `:rand.uniform/bytes` or `:crypto.rand_bytes` | Predictable tokens/secrets | MEDIUM |
| 12 | **SSRF** | `HTTPoison/Finch/Req/Tesla` with user-controlled URL (`#{}...params`) | Server-side request forgery | HIGH |

---

## Compliance Markers

Each check can be bypassed with a marker comment in the file. Markers serve as
explicit acknowledgment of risk and create an auditable trail.

```elixir
# File-level exemption
# SEAL:EXEMPT            - Exempt from ALL SEAL checks

# Per-check markers
# SEAL:RAW_SQL_OK        - Allow raw SQL (manually parameterized/sanitized)
# SEAL:CODE_EVAL_OK      - Allow Code.eval (sandboxed/trusted input only)
# SEAL:SYSTEM_CMD_OK     - Allow System.cmd (input validated against allowlist)
# SEAL:UNSAFE_INPUT_OK   - Allow user input to system ops (validated/sanitized)
# SEAL:REDIRECT_OK       - Allow redirect from params (validated against allowed paths)
# SEAL:PATH_TRAVERSAL_OK - Allow file ops with user path (sandboxed to safe directory)
# SEAL:HARDCODED_OK      - Allow hardcoded value (test fixture, not a real secret)
# SEAL:LOG_SENSITIVE_OK  - Allow sensitive data in logs (redacted before logging)
# SEAL:DESERIALIZE_OK    - Allow binary_to_term (trusted source, internal-only)
# SEAL:MASS_ASSIGN_OK    - Allow raw params to changeset (filtered downstream)
# SEAL:INSECURE_RANDOM_OK - Allow :rand (non-security context, e.g. jitter/sampling)
# SEAL:SSRF_OK           - Allow user-controlled URL (validated against URL allowlist)
```

---

## Automatic Exemptions

Files automatically exempt from SEAL scanning:

| Pattern | Reason |
|---------|--------|
| `*_test.exs` | Test files may need unsafe patterns for testing |
| `test/**` | Test directories |
| `config/**` | Configuration files (secrets use env vars) |
| `*/migrations/**` | Database migrations (raw SQL expected) |
| `mix.exs` | Project definition files |
| `*seal*`, `*enforcement*`, `*security*` | SEAL infrastructure itself |
| Comment-only changes (Layer 1 Bash hook only) | Pure documentation improvements. Layer 2 (`mix check.doctrines`) has no such skip since #2055: it checks every staged change, including binary and mode-only ones |

---

## Enforcement Layers

### Layer 1: Pre-Commit Hook (Bash)

**File**: `.githooks/pre-commit.d/26-seal-enforcement`
**Speed**: <2s for typical commits
**Scope**: Staged `lib/*.ex` files only, new lines only (git diff)

### Layer 2: Mix Task (Elixir)

```bash
mix check.doctrines --pillar seal              # Full scan
mix check.doctrines --pillar seal --changed    # Changed files only
mix check.doctrines --pillar seal --format json # CI-friendly output
just validate-seal                              # Justfile wrapper
```

### Layer 3: AST Checker (Elixir)

**File**: `apps/prismatic/lib/mix/tasks/check/doctrines/ast/seal_checker.ex`
**Checks**: SQL injection (fragment AST), Code.eval (non-literal args),
hardcoded secrets (variable patterns), unsafe deserialization (binary_to_term AST),
path traversal (File.* with interpolation)

---

## Correct Patterns

```elixir
# SQL — parameterized queries
fragment("column = ?", ^value)
Repo.query("SELECT * FROM t WHERE id = $1", [user_id])

# Secrets — environment/config
api_key = System.get_env("API_KEY")
secret = Application.get_env(:my_app, :secret_key)

# Commands — explicit arg lists
System.cmd("ls", ["-la", validated_dir])

# Deserialization — safe mode
:erlang.binary_to_term(data, [:safe])

# File ops — sandboxed paths
safe_path = Path.join(upload_dir, Path.basename(filename))
File.read(safe_path)

# HTTP — allowlisted URLs
if url in @allowed_hosts, do: Finch.build(:get, url) |> Finch.request(MyApp.Finch)

# Redirects — verified paths
redirect(conn, to: verified_redirect_path(params["next"]))

# Changesets — filtered params
attrs = Map.take(conn.params, ["name", "email"])
changeset(struct, attrs)

# Random — cryptographic
token = :crypto.strong_rand_bytes(32) |> Base.url_encode64()
```

---

## Exit Codes

| Code | Meaning |
|------|---------|
| `0` | All SEAL checks passed |
| `1` | Violations detected — commit blocked |
