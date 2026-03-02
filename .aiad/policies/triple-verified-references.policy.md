# Triple-Verified References Policy

**Version**: 1.0.0
**Status**: MANDATORY ENFORCEMENT
**Created**: 2025-12-14
**Authority**: ARCHER SUPREME COSMIC CLEARANCE

## Purpose

This policy mandates that ALL claims, implementations, and assertions in documentation, code, and reports MUST include triple-verified references with exact file paths and line numbers.

## Scope

- All AIAD agents
- All Claude Code sessions
- All documentation updates
- All technical reports
- All code reviews
- All integration verifications

## Requirements

### Level 1: Source Reference (MANDATORY)
Every claim MUST include:
- Exact file path: `/apps/module/lib/file.ex`
- Line number reference: `:123`
- Module/function name when applicable

### Level 2: Verification Reference (MANDATORY)
Every claim MUST include:
- Test file reference if tested
- Verification method (manual/automated)
- Verification timestamp (ISO 8601)

### Level 3: Cross-Reference (MANDATORY)
Every claim MUST include:
- Related documentation links
- Dependency chain verification
- Integration point confirmation

## Format

```markdown
**Claim**: [Description of claim]

**Triple-Verified References**:
1. **Source**: `path/to/file.ex:line_number` - [function/module]
2. **Test**: `path/to/test.exs:line_number` - [test description]
3. **Documentation**: `path/to/doc.md` - [section reference]

**Verification**: [automated|manual] at [ISO timestamp]
**Confidence**: [percentage]
```

## Example

**Claim**: Prolog knowledge base supports backtracking inference.

**Triple-Verified References**:
1. **Source**: `apps/prismatic_logic_prolog/lib/prismatic_logic_prolog.ex:78-92` - `query/3` function
2. **Test**: `apps/prismatic/test/prismatic/formal/prolog_lean4_kuzudb_integration_test.exs:52-78` - "Rule-based inference with backtracking"
3. **Documentation**: `apps/prismatic_logic_prolog/CLAUDE.md:94-107` - "Resolution Engine" section

**Verification**: automated at 2025-12-14T01:50:37Z
**Confidence**: 100%

## Enforcement

### Automatic Enforcement
- Pre-commit hooks validate reference format
- AIAD agents MUST include references in all outputs
- CI/CD pipelines check reference validity

### Manual Enforcement
- Code reviews MUST verify references
- Documentation updates require reference validation
- Technical reports need reference audit

## Penalties

- Missing references: Block commit/merge
- Invalid references: Require correction before proceed
- Unverified claims: Flag as UNVERIFIED

## Agent Instructions

When generating any output containing claims or assertions:

1. **ALWAYS** include file path with line number
2. **ALWAYS** cite test verification if exists
3. **ALWAYS** link to relevant documentation
4. **NEVER** make claims without verification
5. **FLAG** any assertion that cannot be triple-verified

## Integration with AIAD

This policy integrates with:
- `.aiad/agents/` - All agent specifications
- `.aiad/commands/` - All command definitions
- `.claude/protocols/` - All protocols
- `.claude/workflows/` - All workflows

## Compliance

All AIAD-compatible agents MUST:
1. Read this policy on initialization
2. Include triple-verified references in outputs
3. Report unverifiable claims as warnings
4. Maintain reference accuracy above 99%

---

**Enforcement Date**: 2025-12-14
**Reviewed By**: ARCHER SUPREME Authority
**Classification**: COSMIC CLEARANCE - ABSOLUTE ENFORCEMENT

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
