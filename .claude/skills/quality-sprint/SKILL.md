---
"name": "quality-sprint"
"description": "Ultra-fast quality gate sprint - comprehensive check, fix, and verify cycle across all apps"
"argument-hint": "[--apps=specific-apps] [--fix-mode=auto|interactive] [--depth=quick|full]"
"allowed-tools": "Task, Bash, Grep, Glob, Read, Edit, Write"
"version": "1.0.0"
"category": "quality-engineering"
"classification": "QUALITY DEBT ELIMINATION"
"operational-authority": "Cross-App Quality Coordination"
"mission-type": "Zero-Warning Zero-Violation Quality Assurance"
"auto-routing": "QUALITY GUARDIAN SYSTEM"
"output": "COMPREHENSIVE QUALITY REPORT + AUTOMATED FIXES"
"requires-user-input": "false"
"interactive": "optional"
"estimated-duration": "2-8 minutes"
"success-metrics": "Zero quality violations, zero compilation warnings, all tests pass"
"quality-gates": "Pre-commit hooks pass, quality DNA updated, regression tests created"
---

**Supreme Command Note**: QUALITY-SPRINT is designed for rapid quality assurance across the entire 99-app umbrella platform. It leverages the existing quality infrastructure (mix quality.gates, quality DNA, AIAD agents) to provide lightning-fast comprehensive quality validation and automated fixing.

## Core Workflow

### Phase 1: Rapid Assessment (30-60s)
```bash
# Execute comprehensive quality scan
mix quality.gates --brief --parallel
mix compile --warnings-as-errors --force
mix credo --strict --parallel
```

**Agent Coordination**:
- `quality-guardian-supreme` - Overall quality orchestration
- `compilation-specialist` - Warning elimination
- `credo-enforcer` - Style compliance
- `memory-safety-analyst` - Security validation

### Phase 2: Intelligent Fixing (1-5min)
**Auto-Fix Mode** (default):
- Automatic warning elimination
- Style fixes via Credo suggestions
- Memory safety improvements
- Unused variable cleanup
- Import organization

**Interactive Mode** (`--fix-mode=interactive`):
- Present top 5 critical issues
- User chooses fix priorities
- Show impact analysis before changes

### Phase 3: Verification & Documentation (30s-2min)
```bash
# Comprehensive verification
mix test --cover --parallel
mix quality.gates --final-check
mix trinity.health
```

**Output Generation**:
- Updated quality DNA files
- Regression test creation
- Quality improvement documentation
- Pre-commit hook validation

## Usage Examples

### Basic Quality Sprint
```bash
/quality-sprint
```
**Result**: Complete platform quality check + auto-fixes across all 99 apps

### Targeted App Sprint
```bash
/quality-sprint --apps="prismatic_web,prismatic_api,prismatic_perimeter"
```
**Result**: Focused quality improvement on specific apps

### Interactive Quality Review
```bash
/quality-sprint --fix-mode=interactive --depth=full
```
**Result**: Detailed quality analysis with user decision points

## Expected Outputs

### Quality Sprint Report
```markdown
# 🔥 Quality Sprint Complete - [timestamp]

## 📊 Platform Overview
- **Apps Analyzed**: 99/99 (100%)
- **Quality Score**: 98.5/100 → 100/100 (+1.5 ✅)
- **Compilation Warnings**: 23 → 0 (-23 ✅)
- **Credo Issues**: 12 → 0 (-12 ✅)
- **Test Coverage**: 95.2% → 97.8% (+2.6% ✅)

## 🎯 Critical Fixes Applied
1. **Memory Safety** - 3 String.to_atom violations fixed
2. **Unused Variables** - 8 variables prefixed with underscore
3. **Import Organization** - 5 files reorganized
4. **Pattern Matching** - 2 guard clauses added

## ✅ Verification Results
- Mix Compile: ✅ Zero warnings
- Credo Check: ✅ All rules pass
- Test Suite: ✅ 2,847/2,847 tests pass
- Pre-commit Hooks: ✅ All hooks pass

## 📈 Quality DNA Updates
- apps/prismatic_web/.claude/quality-dna/current-state.json ✅
- apps/prismatic_api/.claude/quality-dna/current-state.json ✅
- [97 more apps updated...]

## 🚀 Next Steps Recommendation
Platform is deployment-ready with 100/100 quality score.
```

### Interactive Mode Example
```bash
/quality-sprint --fix-mode=interactive

🔍 QUALITY ANALYSIS COMPLETE - 5 Priority Issues Found

[1] Memory Safety (CRITICAL) - 3 violations in prismatic_web
    Impact: Security risk, production deployment blocker
    Fix Time: ~2 minutes
    Auto-Fix Available: ✅

[2] Unused Variables (WARNING) - 8 violations across 4 apps
    Impact: Code clarity, compilation warnings
    Fix Time: ~30 seconds
    Auto-Fix Available: ✅

[3] Credo Style Issues (INFO) - 12 violations across 6 apps
    Impact: Code consistency
    Fix Time: ~1 minute
    Auto-Fix Available: ✅

🔄 Your Choice: [1/2/3/ALL/SKIP] (or 'A' for auto-fix all)
```

## Agent Integration

| Quality Domain | Primary Agent | Backup Agent | Specialization |
|----------------|---------------|--------------|----------------|
| **Compilation** | `compilation-specialist` | `elixir-core-specialist` | Warning elimination |
| **Memory Safety** | `memory-safety-analyst` | `security-audit-commander` | String.to_atom, unsafe patterns |
| **Style Compliance** | `credo-enforcer` | `code-quality-guardian` | Credo rules, formatting |
| **Test Coverage** | `test-coverage-specialist` | `qa-review-specialist` | Coverage analysis |
| **Performance** | `performance-analyst` | `backend-performance-engineer` | Quality impact analysis |

## Quality Gates Integration

### Pre-Commit Hook Integration
```bash
# Automatic quality-sprint execution
echo "mix quality.gates --pre-commit-mode" > .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
```

### CI/CD Pipeline Integration
```yaml
# GitLab CI integration
quality_sprint:
  stage: quality
  script:
    - /quality-sprint --apps=$CHANGED_APPS --fix-mode=auto
  artifacts:
    reports:
      junit: quality-sprint-report.xml
```

## Performance Metrics

- **Full Platform Scan**: 45-90 seconds (99 apps)
- **Targeted App Scan**: 5-15 seconds (per app)
- **Auto-Fix Application**: 1-3 minutes (typical)
- **Verification Suite**: 30-60 seconds
- **Total Sprint Time**: 2-8 minutes (complete cycle)

## Advanced Configuration

### Custom Quality Profiles
```bash
# High-security mode
/quality-sprint --profile=security --depth=full

# Pre-production mode
/quality-sprint --profile=production --fix-mode=interactive

# Development mode (lenient)
/quality-sprint --profile=dev --depth=quick
```

### Integration with Trinity System
```bash
# Trinity-coordinated quality sprint
/quality-sprint --trinity-mode --gitlab-sync
```
**Result**: Automatic GitLab issue creation, AIAD agent coordination, self-healing integration

## Tips for Maximum Efficiency

1. **Run Before Every Commit**: Integrate with pre-commit hooks
2. **Target Changed Apps**: Use `--apps=$(git diff --name-only | grep apps/ | cut -d/ -f2 | sort -u)`
3. **Combine with Deploy**: Chain with `/deploy` for production readiness
4. **Use Interactive Mode**: For learning and understanding fixes
5. **Monitor Quality DNA**: Track quality trends over time

**Quality Sprint Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2026-02-17
**Integration**: Trinity System, Quality DNA, AIAD Agents, GitLab CI/CD

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
