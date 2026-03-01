# ARCHER SUPREME Anti-Shortcut Doctrine

**Authority**: COSMIC CLEARANCE | ARCHER SUPREME DIRECTIVE
**Classification**: ABSOLUTE ENFORCEMENT | NON-BYPASSABLE
**Version**: 1.0.0
**Effective**: 2026-03-01
**Scope**: ALL platform operations, agents, tooling, and documentation

---

## UNIVERSAL PROHIBITION

**NEVER EVER** introduce shortcuts in ANY form:

| Forbidden Pattern | Scope | Authority |
|-------------------|-------|-----------|
| **Placeholders** | ALL files | COSMIC CLEARANCE |
| **Mocks** | ALL lib/ code | COSMIC CLEARANCE |
| **Stubs** | ALL lib/ code | COSMIC CLEARANCE |
| **Hardcoded values** | ALL non-config code | COSMIC CLEARANCE |
| **Naive implementations** | ALL lib/ code | COSMIC CLEARANCE |
| **TODO/FIXME/XXX** | ALL lib/ code | COSMIC CLEARANCE |
| **"Temporary" solutions** | ALL code | COSMIC CLEARANCE |
| **"Quick and dirty" fixes** | ALL code | COSMIC CLEARANCE |

---

## ENFORCEMENT PROTOCOL

### 1. Prevention (MANDATORY)

**Before ANY code delivery**:
```bash
# Scan for forbidden patterns
grep -rE "(TODO|FIXME|XXX|HACK|WORKAROUND)" lib/ && exit 1
grep -rE "raise.*not.*(implemented|supported)" lib/ && exit 1
grep -rE "(placeholder|stub|mock|naive|temporary|quick.*dirty)" lib/ && exit 1
grep -rE "hardcoded|hard.coded|hard-coded" lib/ && exit 1
```

### 2. Transitive Fixing (MANDATORY)

**When working on ANY task**:
- If shortcuts are discovered in related code → FIX IMMEDIATELY
- Shortcuts must be eliminated BEFORE completing primary task
- No delivery of new features while shortcuts remain in touched code
- Document fixed shortcuts in commit message

### 3. Detection and Remediation

**Automated Detection**:
- Pre-commit hooks (Phase 7: Anti-Shortcut Scanning)
- CI/CD pipeline gates
- Quality Floor Guardian continuous monitoring
- Agent pre-delivery validation

**Immediate Remediation**:
- BLOCK commit until shortcuts eliminated
- REJECT pull requests containing shortcuts
- ESCALATE to ARCHER SUPREME for repeat violations

---

## TASK STRUCTURE REQUIREMENTS

### 15-Minute Maximum Rule

**ALL TASKS** must be completable within 15 minutes:

| Task Duration | Enforcement | Action |
|---------------|-------------|--------|
| **≤ 15 minutes** | REQUIRED | Proceed |
| **> 15 minutes** | VIOLATION | Split into subtasks |

**Implementation**:
- Break complex tasks into 15-minute chunks
- Each chunk must deliver working, tested code
- No dependencies between chunks that create shortcuts
- Progress tracking via TaskCreate/TaskUpdate

### 3-Layer Nested Preference

**Prefer hierarchical structure**:

```
Primary Task (15 min max)
├── Subtask A (5 min max)
│   ├── Micro-task A1 (2 min max)
│   └── Micro-task A2 (3 min max)
├── Subtask B (7 min max)
│   ├── Micro-task B1 (3 min max)
│   └── Micro-task B2 (4 min max)
└── Subtask C (3 min max)
```

**Benefits**:
- Natural break points prevent shortcuts
- Each layer delivers complete functionality
- Easy to pause/resume without introducing placeholders
- Clear dependency management

---

## AGENT ENFORCEMENT

### Universal Agent Requirements

**EVERY AGENT** must implement anti-shortcut validation:

```yaml
enforcement:
  doctrine: "archer-supreme-anti-shortcut"
  version: "1.0.0"
  compliance: mandatory

pre_delivery_checks:
  - scan_forbidden_patterns: true
  - validate_implementation_completeness: true
  - check_task_duration: 15_minutes
  - verify_no_hardcoded_values: true

transitive_fixing:
  - enabled: true
  - scope: "touched_files_and_dependencies"
  - priority: "before_primary_task_completion"

task_structure:
  max_duration: 15
  preferred_layers: 3
  auto_split: true
```

### Agent Implementation Pattern

```elixir
defmodule MyAgent do
  use PrismaticAgents.Agent

  @doc """
  ARCHER SUPREME enforcement - validate before any code delivery
  """
  def validate_delivery(code, _context) do
    with :ok <- scan_forbidden_patterns(code),
         :ok <- validate_no_hardcoded_values(code),
         :ok <- check_implementation_completeness(code),
         :ok <- verify_no_transitive_shortcuts(code) do
      {:ok, code}
    else
      {:error, violations} -> {:error, format_violations(violations)}
    end
  end

  defp scan_forbidden_patterns(code) do
    forbidden = ~r/(TODO|FIXME|XXX|HACK|placeholder|stub|naive|temporary)/i

    case Regex.match?(forbidden, code) do
      true -> {:error, "Forbidden shortcuts detected"}
      false -> :ok
    end
  end
end
```

---

## TOOLING UPDATES

### New Mix Tasks

```bash
# Shortcut detection and elimination
mix archer.scan_shortcuts              # Detect all shortcuts
mix archer.eliminate_shortcuts         # Auto-eliminate where possible
mix archer.validate_task_duration      # Check if task exceeds 15 min
mix archer.split_task                  # Auto-split large tasks

# Task structure validation
mix archer.validate_structure          # Check 3-layer preference
mix archer.optimize_nesting           # Suggest optimal nesting

# Continuous monitoring
mix archer.monitor                    # Real-time shortcut detection
```

### Pre-commit Hook Updates

```bash
#!/bin/bash
# .githooks/pre-commit-archer-supreme-anti-shortcut

echo "🏹 ARCHER SUPREME: Anti-shortcut enforcement..."

# Phase 7: Shortcut Detection
echo "Phase 7: Scanning for shortcuts..."
if grep -rE "(TODO|FIXME|XXX|HACK|WORKAROUND|placeholder|stub|naive|temporary)" lib/; then
    echo "❌ ARCHER SUPREME VIOLATION: Shortcuts detected!"
    echo "Fix all shortcuts before committing."
    exit 1
fi

# Hardcoded value detection
if grep -rE "localhost|127\.0\.0\.1|hardcoded" lib/ --exclude-dir=test; then
    echo "❌ ARCHER SUPREME VIOLATION: Hardcoded values detected!"
    echo "Use configuration or environment variables."
    exit 1
fi

echo "✅ ARCHER SUPREME: No shortcuts detected"
```

### IDE Integration

**VSCode Extension**: Auto-highlight forbidden patterns
**Zed Integration**: Real-time shortcut detection
**Vim/Neovim**: Syntax highlighting for violations

---

## DOCUMENTATION UPDATES

### CLAUDE.md Integration

```markdown
## ARCHER SUPREME Anti-Shortcut Doctrine (COSMIC CLEARANCE)

**ABSOLUTE PROHIBITION**: Never introduce shortcuts of any kind

| Forbidden | Examples |
|-----------|----------|
| Placeholders | `# TODO: implement this` |
| Mocks | `Mox.defmock` in lib/ |
| Stubs | `raise "not implemented"` |
| Hardcoded | `"http://localhost:3000"` |
| Naive | `# naive implementation` |

**Task Limits**: 15 minutes maximum per task
**Structure**: Prefer 3-layer nesting
**Transitive Fix**: Fix shortcuts in touched code

**Authority**: COSMIC CLEARANCE | **Bypass**: NONE
```

### AGENTS.md Updates

```markdown
## ARCHER SUPREME PROTOCOL: ANTI-SHORTCUT ENFORCEMENT

**COSMIC CLEARANCE | NON-BYPASSABLE**

Every agent MUST:
1. NEVER generate shortcuts
2. SCAN output for violations
3. FIX transitive shortcuts when encountered
4. LIMIT tasks to 15 minutes maximum
5. PREFER 3-layer nested structure
```

---

## VIOLATION CONSEQUENCES

| Violation Level | Pattern | Consequence |
|-----------------|---------|-------------|
| **L1** | Single shortcut in comment | Warning + immediate fix |
| **L2** | Multiple shortcuts | Block commit + mandatory cleanup |
| **L3** | Shortcuts in lib/ code | Reject + supervisor review |
| **L4** | Intentional shortcut introduction | ARCHER SUPREME escalation |
| **L5** | Repeat offender | Platform access suspension |

---

## METRICS AND MONITORING

### Quality Metrics

| Metric | Target | Current |
|--------|--------|---------|
| Shortcuts per 1000 lines | 0 | TBD |
| Task duration compliance | 100% ≤ 15min | TBD |
| 3-layer structure adoption | >80% | TBD |
| Transitive fix rate | 100% | TBD |

### Monitoring Dashboard

- Real-time shortcut detection
- Task duration tracking
- Structure compliance metrics
- Violation trend analysis

---

## IMPLEMENTATION ROADMAP

### Phase 1: Foundation (Week 1)
- [ ] Doctrine establishment ✅
- [ ] Policy documentation
- [ ] Pre-commit hook updates
- [ ] Basic mix tasks

### Phase 2: Tooling (Week 2)
- [ ] Advanced scanner tools
- [ ] Task duration tracking
- [ ] Structure optimization
- [ ] IDE integrations

### Phase 3: Enforcement (Week 3)
- [ ] Quality Floor Guardian integration
- [ ] Agent validation updates
- [ ] CI/CD gate implementation
- [ ] Monitoring dashboard

### Phase 4: Optimization (Week 4)
- [ ] Performance optimization
- [ ] Auto-remediation tools
- [ ] Advanced analytics
- [ ] Team training

---

## EXEMPTIONS

**NONE**. This doctrine admits NO exemptions under ANY circumstances.

- Not for "quick prototypes"
- Not for "proof of concepts"
- Not for "temporary testing"
- Not for "emergency fixes"
- Not for "legacy code"
- Not for "external dependencies"

**The doctrine is absolute.**

---

## VERIFICATION

### Compliance Check

```bash
mix archer.compliance_check
```

Expected output:
```
🏹 ARCHER SUPREME COMPLIANCE REPORT
===================================
✅ Zero shortcuts detected
✅ All tasks ≤ 15 minutes
✅ 3-layer structure preferred
✅ Transitive fixes applied
✅ Doctrine compliance: 100%

Status: COMPLIANT
```

---

**Doctrine Authority**: COSMIC CLEARANCE
**Established By**: ARCHER SUPREME
**Effective Date**: 2026-03-01
**Review Cycle**: NEVER (Absolute doctrine)

---

*"Shortcuts are debt. Debt compounds. Compounded debt destroys systems. Therefore, shortcuts destroy systems."*
*- ARCHER SUPREME Maxim*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)