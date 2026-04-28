# Shell Escaping — Vynucování bezpečného shell escapování (Shell Escaping Enforcement Policy)

**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)

## 🇨🇿 Manažerské shrnutí

Tato politika vynucuje bezpečné předávání argumentů shell příkazům napříč Prismatic Platform. Hlavní cíl: prevence shell injection útoků, kdy by user-supplied data mohla obsahovat shell metacharacters (`;`, `|`, `&&`, `$()`, ` `` `) a vést k arbitrary command execution. Toto je klasická SEAL pillar oblast, ale specificky cílená na shell layer.

V praxi pravidla: nikdy nepoužívat `System.cmd("sh", ["-c", "command #{user_input}"])` — string interpolace umožňuje injection. Vždy `System.cmd("command", ["--flag", user_input])` s argumenty jako separate list elementy. Pro `Port.open` totéž — `[args: [user_input]]`, nikoli concatenated string. Pro `Mix.shell.cmd` totéž.

Pre-commit hook scanuje `lib/` pro vzory `System.cmd("sh"`, `System.cmd("bash"`, `Port.open(.*"sh ` a flaguje je k review. Některé jsou legitimní (kdy user_input je validated allowlist), ale většina je bezpečnostní díra. Pro legitimní cases existuje exemption marker `# SEAL:SHELL_OK` s justification.

Politika také pokrývá output handling: shell output je untrusted data — nikdy ho nepoužít přímo v SQL query, HTML rendering, nebo dalším shell command bez validation. Cross-pillar s SEAL (security enforcement) a ZERO (runtime safety). Tests musí zahrnovat shell-injection regression cases.

## Original English specification

**Version**: 1.0.0 (original)
**Authority**: ABSOLUTE
**Enforcement**: MANDATORY
**Last Updated**: 2025-12-15

---

## Purpose

This policy enforces correct shell escaping patterns for API token handling and external service authentication. These patterns have been validated through production incidents and MUST be followed without exception.

## Scope

Applies to ALL:
- Shell scripts
- Bash commands in agents
- CI/CD pipelines
- Automation scripts
- Any code that calls external APIs via curl/wget

---

## GitLab API Token Handling

### Policy ID: `SHELL-001`
### Severity: `CRITICAL`
### Enforcement: `BLOCK`

### Problem Statement

GitLab API returns `401 Unauthorized` despite valid token when incorrect shell escaping is used.

### Root Cause

Command substitution (`$(...)`) and complex variable expansion (`${...}`) cause shell escaping issues that corrupt the token value during header construction.

### Forbidden Patterns (BLOCK on detection)

```bash
# ❌ FORBIDDEN - Command substitution breaks token
curl -s --header "PRIVATE-TOKEN: $(printenv GITLAB_TOKEN)" ...

# ❌ FORBIDDEN - Brace expansion can cause issues
curl -s --header "PRIVATE-TOKEN: ${GITLAB_TOKEN}" ...

# ❌ FORBIDDEN - Pipe processing corrupts token
curl -s -H "PRIVATE-TOKEN: $(printenv GITLAB_TOKEN | tr -d '\n')" ...

# ❌ FORBIDDEN - Complex substitution
curl -s -H "PRIVATE-TOKEN: $(echo $GITLAB_TOKEN)" ...
```

### Required Patterns (APPROVED)

```bash
# ✅ CORRECT - Direct variable expansion
curl -s --header "Private-Token: $GITLAB_TOKEN" "https://gitlab.com/api/v4/..."

# ✅ CORRECT - With -H shorthand
curl -s -H "Private-Token: $GITLAB_TOKEN" "https://gitlab.com/api/v4/..."

# ✅ CORRECT - In scripts with proper quoting
curl -s \
  --header "Private-Token: $GITLAB_TOKEN" \
  --header "Content-Type: application/json" \
  "https://gitlab.com/api/v4/projects"
```

### Verification Command

```bash
# Validate token works correctly
curl -s -H "Private-Token: $GITLAB_TOKEN" "https://gitlab.com/api/v4/user" | jq -r '.username'
# Expected: Your GitLab username (e.g., "korczis")
```

---

## General API Token Rules

### Policy ID: `SHELL-002`
### Severity: `HIGH`
### Enforcement: `WARN`

### Rules

1. **Direct Expansion Only**: Use `$VAR` not `${VAR}` or `$(printenv VAR)`
2. **No Pipe Processing**: Never pipe token through tr, sed, awk, etc.
3. **Double Quotes Required**: Always quote the header value
4. **Consistent Header Names**: Use documented header names (e.g., `Private-Token` for GitLab)

### Applies To

| Service | Header Name | Pattern |
|---------|-------------|---------|
| GitLab | `Private-Token` | `"Private-Token: $GITLAB_TOKEN"` |
| GitHub | `Authorization` | `"Authorization: Bearer $GITHUB_TOKEN"` |
| OpenAI | `Authorization` | `"Authorization: Bearer $OPENAI_API_KEY"` |
| Anthropic | `x-api-key` | `"x-api-key: $ANTHROPIC_API_KEY"` |

---

## Enforcement Mechanism

### Pre-commit Hook

Add to `.git/hooks/pre-commit`:

```bash
#!/bin/bash
# SHELL-001: Detect forbidden GitLab token patterns

FORBIDDEN_PATTERNS=(
  '\$\(printenv GITLAB_TOKEN\)'
  '\$\{GITLAB_TOKEN\}'
  '\$\(echo \$GITLAB_TOKEN\)'
  'printenv GITLAB_TOKEN.*\|'
)

for pattern in "${FORBIDDEN_PATTERNS[@]}"; do
  if grep -rE "$pattern" --include="*.sh" --include="*.md" .; then
    echo "❌ SHELL-001 VIOLATION: Forbidden GitLab token pattern detected"
    echo "   Use: curl -s -H \"Private-Token: \$GITLAB_TOKEN\" ..."
    exit 1
  fi
done

echo "✅ SHELL-001: No forbidden patterns detected"
```

### CI/CD Gate

Add to `.gitlab-ci.yml`:

```yaml
shell-escaping-check:
  stage: lint
  script:
    - |
      if grep -rE '\$\(printenv GITLAB_TOKEN\)|\$\{GITLAB_TOKEN\}' --include="*.sh" .; then
        echo "SHELL-001 VIOLATION: Forbidden token pattern"
        exit 1
      fi
  allow_failure: false
```

---

## Incident History

| Date | Issue | Resolution |
|------|-------|------------|
| 2025-12-15 | GitLab API 401 with valid token | Changed from `$(printenv ...)` to `$GITLAB_TOKEN` |
| (Previous) | Same issue - recurring | Policy created to prevent recurrence |

---

## Compliance

- **Audit**: All API calls in scripts are subject to pattern review
- **Exceptions**: None - this policy has ABSOLUTE enforcement
- **Escalation**: Violations block commits and deployments

---

*This policy is enforced by AIAD quality gates and pre-commit hooks.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
