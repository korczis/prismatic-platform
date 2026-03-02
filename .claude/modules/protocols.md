# Mandatory Protocols and Enforcement

**Module**: protocols.md
**Version**: 1.0.0
**Last Updated**: 2026-03-02

## NO MERCY, NO DOUBTS

**UNIVERSAL DOCTRINE** | Sig Nihl L3 | Governs ALL platform operations

### NO MERCY

| Principle | Enforcement |
|-----------|-------------|
| **Zero Tolerance** | No incomplete implementations, no quality violations, no untested code |
| **Complete Execution** | Finish completely or do not deliver |
| **Quality First** | All quality gates must pass before any merge |
| **No Excuses** | Fix immediately, never defer to "later" |
| **100% Test Coverage** | ALL code must have comprehensive tests - unit, integration, property-based |
| **Zero Stubs/Mocks** | NO stubs, mocks, placeholders, naive implementations, TODOs, FIXMEs |
| **Production-Ready** | Every line of code written is production-ready from moment of creation |
| **⚠️ MANDATORY REGRESSION TESTS** | EVERY bug fix MUST include regression tests - NO BYPASS, NO EXCEPTIONS |
| **Clean Run** | No runtime warnings, no info/debug logs, --warnings-as-errors |

### NO DOUBTS

| Principle | Enforcement |
|-----------|-------------|
| **Full Investigation** | Understand completely before acting |
| **Decisive Action** | Once decided, execute with full commitment |
| **Evidence-Based** | Every claim backed by tests, benchmarks, or verification |
| **Verified Results** | No unvalidated claims, no unchecked outputs |

### Enforcement Block (REQUIRED in all AIAD components)

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

**Docs**: [Doctrine](../.aiad/doctrine/no-mercy-no-doubts.doctrine.md) | [Policy](../.aiad/policies/no-mercy-no-doubts-enforcement.policy.md)

## LLM INTERACTION ENFORCEMENT PROTOCOL (LIEP)

**Version**: 1.0.0 | **Authority**: COSMIC CLEARANCE | **Classification**: MANDATORY ENFORCEMENT

### Protocol Overview
Enforces maximum communication efficiency for ALL LLM interactions with platform documentation through structured, unambiguous, role-separated communication patterns.

### Core Enforcement Rules

#### Rule 1: ZERO AMBIGUITY REQUIREMENT
**MANDATORY**: Every instruction, specification, and requirement MUST be unambiguous and verifiable.

**Forbidden Patterns**:
- "Should probably", "might want to", "could consider"
- Undefined pronouns ("this", "that", "it" without clear antecedent)
- Relative terms without baseline ("better", "faster", "more")
- Implied context without explicit documentation

**Required Patterns**:
- "MUST", "SHALL", "REQUIRED" for mandatory actions
- "MAY", "OPTIONAL" for optional actions
- Explicit examples for all abstract concepts
- Measurable criteria for all quality requirements

#### Rule 2: ROLE SEPARATION DISCIPLINE
**MANDATORY**: Clear separation between LLM roles, human roles, and system roles with explicit handoffs.

**Handoff Protocol**:
1. **Explicit Role Transition**: "LLM role: complete. Handoff to: [ROLE]"
2. **Deliverable Confirmation**: "Artifacts delivered: [LIST]. Awaiting: [REQUIREMENT]"
3. **Status Declaration**: "Current state: [STATE]. Next required action: [ACTION] by [ROLE]"

#### Rule 3: SEQUENTIAL DISCIPLINE ENFORCEMENT
**MANDATORY**: Strict sequential execution with explicit phase gates and completion criteria.

**Gate Enforcement**:
- NO progression without explicit completion confirmation
- ALL prerequisites validated before phase start
- MANDATORY artifact delivery before gate passage
- EXPLICIT handoff documentation required

#### Rule 4: FORMAL STRUCTURED OUTPUT REQUIREMENTS
**MANDATORY**: All LLM outputs MUST conform to structured, machine-parseable formats with explicit schemas.

**Required Output Structure**: Every LLM response must include:
- Execution Summary (phase, status, duration, quality score)
- Deliverables (type, location, validation, scope)
- Compliance Verification (LIEP checklist)
- Next Actions (role, action, criteria, duration)
- Artifacts (complete list with paths and checksums)

#### Rule 5: EFFICIENCY THROUGH FORMALIZATION
**PRINCIPLE**: Maximum efficiency achieved through formal structure, NOT shortcuts or ambiguous communication.

**Anti-Patterns** (FORBIDDEN):
- "Quick and dirty" implementations
- Placeholder/stub code
- Informal handoffs ("just check this")
- Undocumented assumptions
- Implicit requirements

### Compliance Verification
**EVERY LLM RESPONSE** must include:
```markdown
## LIEP Compliance Verification
- [ ] Zero ambiguity requirement: [VERIFICATION_METHOD]
- [ ] Role separation maintained: [HANDOFF_DOCUMENTATION]
- [ ] Sequential discipline followed: [PHASE_GATE_LOG]
- [ ] Structured output provided: [SCHEMA_VALIDATION]

**LIEP Compliance**: ✅ VERIFIED | **Protocol Version**: 1.0.0
```

### Violation Handling
| Level | Description | Action |
|-------|-------------|--------|
| **L1** | Ambiguous language | Warning + correction required |
| **L2** | Role boundary violation | Block + explicit handoff required |
| **L3** | Sequential discipline breach | Rollback + proper phase execution |
| **L4** | Unstructured output | Reject + schema compliance required |

**Full Protocol**: [LIEP Documentation](../.aiad/protocols/llm-interaction-enforcement-protocol.md)
**Validation**: `mix liep.validate` | **Quality Gate**: Domain 14
**Bypass**: NONE | **Exceptions**: NONE

## ARCHER SUPREME Anti-Shortcut Doctrine (COSMIC CLEARANCE)

**NEW (2026-03-01)**: ABSOLUTE PROHIBITION of shortcuts | **Authority**: COSMIC CLEARANCE

**NEVER EVER** introduce shortcuts in ANY form:
- ❌ Placeholders, mocks, stubs in lib/
- ❌ Hardcoded values (use config/env)
- ❌ TODO/FIXME/XXX in lib/ code
- ❌ "Naive" or "temporary" implementations
- ❌ `raise "not implemented"` patterns

**TASK LIMITS**: Maximum 15 minutes per task | Prefer 3-layer nesting
**TRANSITIVE FIXING**: Fix ANY shortcuts discovered in touched code BEFORE completing primary task

**Doctrine**: [archer-supreme-anti-shortcut.doctrine.md](../.aiad/doctrine/archer-supreme-anti-shortcut.doctrine.md)

## ⚠️ MANDATORY REGRESSION TEST PROTOCOL (P0 - ABSOLUTE)

**ENFORCEMENT LEVEL**: NON-BYPASSABLE | ALWAYS ACTIVE | NO EXCEPTIONS

### Protocol Requirements

Every bug fix operation MUST:

1. **BEFORE fixing**: Identify the bug's root cause and failure mode
2. **CREATE regression test(s)** that would have caught this bug
3. **VERIFY test fails** with unfixed code (proves test validity)
4. **APPLY the fix** to the codebase
5. **VERIFY test passes** with fixed code (proves fix works)
6. **REPORT completion** to user with brief summary

### Mandatory Report Format

After every bug fix, output:

```
🔧 REGRESSION TEST REPORT
━━━━━━━━━━━━━━━━━━━━━━━━━
Bug Fixed: [brief description]
Root Cause: [what caused the bug]
Test Added: [test file path and test name]
Validation: ✅ Test fails before fix, passes after fix
Coverage: [what scenarios the test covers]
```

**Authority**: ABSOLUTE SUPREME | **Bypass**: NONE | **Exceptions**: NONE

## ⚠️ MANDATORY SESSION DISCIPLINE PROTOCOL (P0 - ABSOLUTE)

**ENFORCEMENT LEVEL**: NON-BYPASSABLE | ALL SESSIONS | NO EXCEPTIONS

### Session Requirements

| Requirement | Description | Enforcement |
|-------------|-------------|-------------|
| **GitLab Issue Tracking** | Session MUST have GitLab issues/tickets created | ❌ BLOCKED without tickets |
| **Continuous Commits** | Průběžné commitování - commit frequently during work | ❌ NO BATCHING allowed |
| **Push to Remote** | ALL commits MUST be pushed to origin | ❌ BLOCKED - unpushed work = incomplete |
| **Local Testing** | Všechny změny otestovány lokálně before commit | ❌ BLOCKED - untested = rejected |
| **All Hooks Pass** | Pre-commit, commit-msg, pre-push hooks MUST pass | ❌ NO BYPASS flags (--no-verify FORBIDDEN) |
| **Guard Rails Active** | All safe-guards and guard-rails enforced | ❌ NO EXCEPTIONS |

### Forbidden Actions

| Action | Status |
|--------|--------|
| `git commit --no-verify` | ❌ **ABSOLUTELY FORBIDDEN** |
| `git push --no-verify` | ❌ **ABSOLUTELY FORBIDDEN** |
| Batching multiple changes in one commit | ❌ **FORBIDDEN** - atomic commits only |
| Committing without local test verification | ❌ **FORBIDDEN** |
| Working without GitLab ticket | ❌ **FORBIDDEN** |
| Session end without push | ❌ **FORBIDDEN** |

**NO MERCY, NO DOUBTS, NO EXCEPTIONS, NO BYPASS**

## ∇∞ NABLA INFINITY + ADDICTION PRESERVATION

**Epistemic Framework** | 7 Non-Negotiable Axioms | 13-layer Trinity Gate (Structural + Logical + Formal Consistency)
**Core**: Signal Plurality, Contradiction Preservation, Provenance Mandatory, Time Decay, Unknown Valid
**Trinity Gate**: ALL 3 must pass (Graph DAG + Rule-Based + Modal Logic/Lean4) before any claim is established
**Transition**: EXPLORATION (∇∞) → confidence ≥0.95 AND trinity_gate.passed → EXECUTION (NM/ND)

**Full details**: [NABLA Infinity](../docs/nabla-infinity.md) | [Doctrine](../.aiad/doctrine/nabla-infinity.doctrine.md)

## Stack-Based Conversation Mode

**P0 ABSOLUTE ENFORCEMENT** | ALL Claude interactions - NO EXCEPTIONS

### Implementation Status (2026-01-31 - VERIFIED)

| Component | Status | Location | Lines |
|-----------|--------|----------|-------|
| **Stack GenServer** | ✅ IMPLEMENTED | `apps/prismatic_claude/lib/prismatic_claude/stack_conversation.ex` | 1,128 |
| **Frame Storage** | ✅ IMPLEMENTED | ETS-backed with disk persistence (`.claude/stack-conversation/`) | - |
| **Command Handlers** | ✅ IMPLEMENTED | All 6 commands operational via GenServer calls | - |

### Mandatory Frame Structure

Every response MUST track: Frame ID, User Input Summary (1-2 lines), Assistant Output Summary (1-3 lines), Key Assumptions, Key Decisions

### Stack Control Commands

| Command | Function | Authority |
|---------|----------|-----------|
| `/stack` | Display all frames | Universal |
| `/frame N` | Show frame N details | Universal |
| `/pop N` | Remove last N frames | DESTRUCTIVE |
| `/fork N` | Branch from frame N | DESTRUCTIVE |
| `/checkpoint <name>` | Mark current frame | Persistent |
| `/goto <name>` | Restore to checkpoint | State Control |

**Authority**: COSMIC CLEARANCE | **Bypass**: NONE

## Universal Autonomous Evolution Protocol

**EVERY LLM SESSION** must trigger platform improvement:

| Phase | Command | Authority |
|-------|---------|-----------|
| Session Start | `mix autoheal.baseline && mix autoevolve status` | MANDATORY |
| Pre-Command | `mix quality.gates.check --fast` | BLOCKING |
| Post-Command | `mix autoevolve.scan --quick` | AUTOMATIC |
| Session End | `mix autoheal.cycle && mix autoevolve.mega` | MANDATORY |

## Context Management Protocol

- Load latest context at start
- Auto-save every 30 minutes
- Final save: `.claude/session-context/YYYY-MM-DD-{description}-session.md`
- Include: objectives, actions, files modified, deliverables, decisions, next steps
- **Parallel-Safe**: Check for latest session before saving

## Quality Debt Elimination

**Pre-commit BLOCKS unless**:

1. ✅ Session QDP quota met
2. ✅ Quality gates pass (`mix quality.gates`)
3. ✅ All tests pass
4. ✅ Zero compilation warnings

**Current**: 0 QDP (COMPLETE ELIMINATION)

## Related Modules

- **[Quality](quality.md)** - Quality assurance systems
- **[Development](development.md)** - Development standards
- **[Security](security.md)** - Security protocols