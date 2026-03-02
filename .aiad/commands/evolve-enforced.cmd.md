# /evolve-enforced - QDP-Enforced Evolution Command

**Command**: `/evolve-enforced` **Version**: 1.0.0 (QDP ENFORCEMENT) **Authority**: ABSOLUTE SUPREME
**Created**: 2025-12-04

## Command Specification

```yaml
command-spec:
  name: evolve-enforced
  description: "Evolution with mandatory QDP reduction - QDP must go DOWN"
  authority: supreme
  version: "1.0.0"
  classification: ["enforcement", "quality", "evolution"]

  enforcement:
    qdp_reduction_required: true
    minimum_reduction: 1
    block_on_increase: true
    track_progress: true

  parameters:
    - name: target
      type: string
      required: false
      default: "auto"
      description: "Evolution target (auto-detected or specified)"

    - name: min-reduction
      type: integer
      required: false
      default: 5
      description: "Minimum QDP reduction required"

  workflow:
    pre_evolution:
      - capture_baseline_qdp
      - analyze_high_impact_targets
      - plan_elimination_strategy
    
    evolution:
      - execute_evolution_cycle
      - apply_qdp_eliminations
      - verify_improvements
    
    post_evolution:
      - calculate_qdp_delta
      - enforce_reduction_requirement
      - update_baseline
      - generate_report

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Enforcement Protocol

**MANDATORY QDP REDUCTION**:

1. **Capture Baseline**: Record QDP before evolution
1. **Execute Evolution**: Run intelligent evolution cycle
1. **Calculate Delta**: Compare before/after QDP
1. **Enforce Reduction**: Block if QDP increased
1. **Update Tracking**: Record progress for trend analysis

## Usage

```bash
# Standard enforced evolution (requires QDP reduction)
/evolve-enforced

# With minimum reduction target
/evolve-enforced --min-reduction 10

# Target specific area
/evolve-enforced --target unsafe-map-access
```

## Integration

**Called By**:

- Pre-commit hook (automatic)
- Pre-push hook (automatic)
- End-of-session (automatic)
- Manual invocation

**Reports To**:

- `.claude/quality-state/qdp-history.json`
- `.claude/quality-state/qdp-baseline.txt`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
