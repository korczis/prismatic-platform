# ADR-0007: Strict Compilation and CI Consistency

**Status**: Accepted
**Date**: 2024-12-19
**Deciders**: Engineering Team
**Tags**: compilation, ci-cd, quality-assurance, development-workflow
**Impact Level**: High
**Affects**: All development workflows, CI/CD pipeline, local development

## Summary

This ADR establishes mandatory strict compilation standards and enforces consistency between local development (`mix precommit`) and the CI/CD pipeline. All compilation MUST use `--strict --all --force` flags, and the precommit task MUST mirror the GitLab CI pipeline exactly.

## Context

### Current Challenges

1. **Inconsistent Compilation**: Different compilation flags used across development, testing, and CI environments
2. **Pipeline/Local Drift**: Local `mix precommit` differs from CI validation, causing surprises in pipeline
3. **Quality Gate Bypassing**: Developers could commit code that fails CI by not running proper local validation
4. **Single Source of Truth Missing**: CI pipeline and local tooling implementing duplicate logic

### Requirements

- **Zero Tolerance Policy**: MUST NOT commit anything when `mix precommit` is not passing
- **Strict Compilation**: All compilation MUST use `--strict --all --force --warnings-as-errors`
- **Pipeline Consistency**: CI jobs MUST call standardized mix tasks (single source of truth)
- **Developer Experience**: Local tooling MUST exactly mirror CI validation

## Decision

### 1. Mandatory Strict Compilation

**All compilation commands MUST use:**
```bash
mix compile --strict --all --force --warnings-as-errors
```

**Rationale:**
- `--strict`: Enable all compiler warnings and strictness checks
- `--all`: Compile all applications and dependencies
- `--force`: Force recompilation to catch all issues
- `--warnings-as-errors`: Treat warnings as compilation failures

### 2. Precommit Pipeline Mirroring

The `mix precommit` task MUST exactly mirror the GitLab CI validation pipeline:

```elixir
precommit: [
  "compile --strict --all --force --warnings-as-errors",
  "deps.unlock --unused",
  "deps.audit",
  "format --check-formatted",
  "credo --strict",
  "sobelow --config .sobelow-conf",
  "docs.validate --strict",
  "adr.validate --strict",
  "adr.cross_ref",
  "adr.completeness",
  "prompts.validate",
  "test --cover",
  "env.check"
]
```

### 3. CI Pipeline Standardization

**GitLab CI jobs MUST:**
- Call standardized mix tasks instead of implementing duplicate logic
- Use `mix precommit` as the comprehensive validation command
- Maintain single source of truth in mix.exs aliases

**Example:**
```yaml
validate:comprehensive:
  script:
    - mix precommit  # Single source of truth
```

### 4. Zero Tolerance Commitment Policy

**ABSOLUTE REQUIREMENT:**
```
MUST NOT commit anything when mix precommit is not passing
```

**Enforcement:**
- Pre-commit hooks MUST run `mix precommit`
- CI pipeline MUST fail if precommit validation fails
- Code review MUST verify precommit compliance
- No exceptions or bypasses allowed

## Consequences

### Positive

1. **Consistent Quality**: Identical validation between local and CI environments
2. **Early Detection**: Compilation and quality issues caught before commit
3. **Single Source of Truth**: Mix tasks eliminate duplicate validation logic
4. **Developer Confidence**: Local success guarantees CI success
5. **Maintainability**: Changes to validation logic only need mix.exs updates

### Negative

1. **Slower Local Development**: Strict compilation takes longer
2. **Learning Curve**: Developers must adapt to stricter requirements
3. **Blocked Commits**: More commits will be prevented by failing precommit

### Neutral

1. **Tool Consistency**: All environments use identical validation
2. **Documentation Updates**: All guides must reflect new requirements

## Implementation

### Phase 1: Core Infrastructure (Immediate)

```bash
# Update mix.exs aliases
mix precommit: [
  "compile --strict --all --force --warnings-as-errors",
  # ... complete pipeline mirror
]

# Update GitLab CI to use mix tasks
validate:comprehensive:
  script:
    - mix precommit
```

### Phase 2: Documentation Updates (Immediate)

Update all documentation to mandate:
- `mix compile --strict --all --force` in all examples
- `mix precommit` before every commit
- Zero tolerance policy for bypassing validation

### Phase 3: Enforcement (Immediate)

- Install pre-commit hooks: `./scripts/install-precommit-hooks.sh`
- Update CI pipeline to fail on precommit failures
- Add code review checklist item for precommit compliance

## Compliance Requirements

### For All Developers

**MUST:**
- Run `mix precommit` before every commit
- Never bypass precommit validation
- Use `--strict --all --force` for all manual compilation
- Report any precommit failures immediately

**MUST NOT:**
- Commit when precommit fails
- Use partial compilation flags in development
- Skip validation steps
- Create workarounds for failed checks

### For All Documentation

**MUST:**
- Include `--strict --all --force` in all compilation examples
- Reference `mix precommit` as the standard validation command
- Emphasize zero tolerance policy
- Provide troubleshooting for common precommit failures

### For CI/CD Pipeline

**MUST:**
- Use mix tasks as single source of truth
- Mirror `mix precommit` exactly in comprehensive validation
- Fail pipeline on any precommit failure
- Generate artifacts from standardized tasks

## Monitoring and Verification

### Metrics to Track

1. **Precommit Compliance Rate**: Percentage of commits passing precommit
2. **CI Success Rate**: Pipeline success after precommit adoption
3. **Developer Friction**: Time spent on validation issues
4. **Quality Improvements**: Reduction in post-commit issues

### Success Criteria

- 100% precommit compliance on main branch
- CI pipeline mirrors local validation exactly
- Zero compilation surprises in CI
- Documentation consistently references strict compilation

## References

- [GitLab CI Pipeline Configuration](.gitlab-ci.yml)
- [Mix Project Configuration](../../mix.exs)
- [Pre-commit Hooks Installation Script](../../scripts/install-precommit-hooks.sh)
- [ADR-0001: Core System Instructions](adr-0001-core-system-instructions.md)
- [ADR-0002: Project Instructions & Workflow](adr-0002-project-instructions-and-workflow.md)

## Commands Reference

### Mandatory Compilation Command
```bash
mix compile --strict --all --force --warnings-as-errors
```

### Standard Validation Command
```bash
mix precommit
```

### CI Pipeline Validation
```bash
# In GitLab CI jobs
mix precommit  # Single source of truth
```

### Pre-commit Hook Installation
```bash
./scripts/install-precommit-hooks.sh
```

---

**Implementation Status**: ✅ **ACTIVE**
**Compliance Level**: **MANDATORY**
**Last Updated**: 2024-12-19
**Next Review**: 2025-03-19

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
