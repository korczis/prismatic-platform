# SEAL (Security Enforcement Absolute Lock) Doctrine Policy

**Version**: 1.0.0
**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: MANDATORY - Pre-commit hook `.githooks/pre-commit.d/26-seal-enforcement`
**Status**: ACTIVE

---

## Purpose

Enforce security best practices by detecting OWASP-class vulnerabilities: SQL injection, hardcoded secrets, code injection, command injection, sensitive data leakage, and open redirects.

## Checks

| # | Check | Pattern Detected | Risk |
|---|-------|-----------------|------|
| 1 | **SQL_INJECTION** | String interpolation in SQL/fragment | SQL injection |
| 2 | **HARDCODED_SECRET** | password/secret/api_key/token = "..." | Credential exposure |
| 3 | **UNSAFE_INPUT** | User params piped to File/System/Code/:os | Input injection |
| 4 | **CODE_INJECTION** | `Code.eval_string/eval_quoted/compile_string` | Arbitrary code execution |
| 5 | **COMMAND_INJECTION** | `System.cmd/:os.cmd` with interpolation | OS command injection |
| 6 | **LOG_SENSITIVE** | password/secret/token in Logger output | Data leakage |
| 7 | **OPEN_REDIRECT** | `redirect` using user-supplied URL | Phishing vector |

## Compliance Markers

```elixir
# SEAL:EXEMPT          - Exempt from all SEAL checks
# SEAL:RAW_SQL_OK      - Allow raw SQL (sanitized manually)
# SEAL:HARDCODED_OK    - Allow hardcoded value (not a real secret)
# SEAL:CODE_EVAL_OK    - Allow Code.eval (sandboxed/trusted input)
# SEAL:SYSTEM_CMD_OK   - Allow System.cmd (input validated)
# SEAL:LOG_SENSITIVE_OK - Allow sensitive data in logs (redacted)
# SEAL:REDIRECT_OK     - Allow redirect from params (validated)
```

## Integration

```bash
just validate-seal    # Run SEAL validation
```
