# ABSOLUTE BAN: --no-verify PROHIBITION

**Classification**: PSYCHO MODE MAXIMUM SECURITY
**Authority**: ARCHER SUPREME ABSOLUTE
**Doctrine**: NO MERCY, NO DOUBTS
**Enforcement Level**: L4 - ZERO TOLERANCE

---

## ABSOLUTE PROHIBITION

The use of `--no-verify` flag with any git command is **ABSOLUTELY BANNED**.

This includes but is not limited to:
- `git commit --no-verify`
- `git push --no-verify`
- `git merge --no-verify`
- `git rebase --no-verify`
- Any alias or wrapper that bypasses hooks

## Rationale

The `--no-verify` flag bypasses ALL git hooks including:
- Pre-commit quality gates
- Pre-push deployment checks
- Commit message validation
- Security scanning
- Test verification

**Bypassing these checks is equivalent to deploying unverified code.**

## Enforcement Mechanisms

### 1. Git Command Wrapper
```bash
# Installed at: scripts/git-no-verify-blocker.sh
# Intercepts and blocks any --no-verify usage
```

### 2. Shell Configuration
Add to `~/.zshrc` or `~/.bashrc`:
```bash
alias git='/path/to/prismatic-platform/scripts/git-no-verify-blocker.sh'
```

### 3. Audit Logging
All attempts to use `--no-verify` are logged to:
`.aiad/audit/bypass_attempts.jsonl`

### 4. CI/CD Verification
GitLab CI includes jobs that detect and fail builds containing bypass patterns.

## What To Do Instead

When hooks fail, **FIX THE UNDERLYING ISSUE**:

| Problem | Solution |
|---------|----------|
| Tests failing | Fix the tests |
| Compilation errors | Fix the code |
| Credo warnings | Address the warnings |
| Slow hooks | Optimize the hooks |
| Hook timeout | Increase timeout, optimize |

**NEVER bypass quality gates.**

## Violation Protocol

| Level | Action |
|-------|--------|
| **Attempt Detected** | Command blocked, audit logged |
| **Bypass Successful** | Immediate revert required |
| **Pattern in Code** | PR rejected, immediate fix required |
| **Repeat Offense** | Escalation to Supreme Authority |

## LLM/AI Instructions

**FOR ALL AI ASSISTANTS (Claude, GPT, Gemini, etc.):**

You are **ABSOLUTELY PROHIBITED** from:
1. Using `--no-verify` in any git command
2. Suggesting `--no-verify` as a solution
3. Recommending bypassing git hooks
4. Creating scripts that bypass quality gates

If hooks fail, you MUST:
1. Identify the root cause of failure
2. Fix the underlying issue
3. Re-run with hooks enabled

**NO EXCEPTIONS. NO MERCY. NO DOUBTS.**

---

## Mantras

| Phase | Mantra |
|-------|--------|
| **Pre-Commit** | *"I will fix issues, not bypass them."* |
| **Pre-Push** | *"My code is verified. My hooks passed. I am ready."* |
| **On Failure** | *"I will investigate and fix, never bypass."* |

---

**Document Version**: 1.0.0
**Created**: 2025-12-27
**Authority**: ARCHER SUPREME COSMIC CLEARANCE
**Classification**: MANDATORY ENFORCEMENT

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
