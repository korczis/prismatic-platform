# Git Forensics Pattern

**Pattern ID**: `git-forensics-pattern`
**Version**: 1.0.0
**Category**: Intelligence Analysis
**Mycelial Propagation**: ENABLED

---

## Pattern Overview

A standardized approach to analyzing git repository history with cynical intelligence, transforming raw commits into actionable insights about project health, team dynamics, and development patterns.

---

## Pattern Specification

```yaml
pattern-spec:
  id: "git-forensics-pattern"
  version: "1.0.0"
  category: "intelligence-analysis"

  classification:
    type: "analytical"
    domain: "version-control"
    complexity: "medium"

  mycelial:
    propagation: enabled
    priority: high
    cross_domain: true

  components:
    - type: "mix-task"
      path: "lib/mix/tasks/git_forensics.ex"

    - type: "elixir-module"
      path: "apps/prismatic_core/lib/prismatic_core/git_forensics.ex"

    - type: "aiad-command"
      path: ".aiad/commands/git-forensics.cmd.md"

    - type: "aiad-agent"
      path: ".aiad/agents/git-forensics-specialist.agent.md"

    - type: "prompt-fragment"
      path: ".aiad/fragments/cynical-forensics-prompt.frag.md"
```

---

## Pattern Structure

### 1. Data Extraction Layer
```
Git Repository
    ↓
git log --since="N days ago" --format=... --numstat
    ↓
Raw Commit Data (hash, message, author, date, stats)
```

### 2. Parsing Layer
```
Raw Data
    ↓
Conventional Commit Parser (type, scope, subject)
    ↓
Numstat Parser (insertions, deletions, files)
    ↓
Structured Commits [%{hash, type, scope, ...}]
```

### 3. Analysis Layer
```
Structured Commits
    ↓
┌─────────────────────────────────────┐
│ Thematic Clustering                 │
│ - Infrastructure                    │
│ - Domain Logic                      │
│ - Experiments                       │
│ - Cleanup                           │
│ - Documentation                     │
│ - Quality                           │
│ - Mycelial                          │
└─────────────────────────────────────┘
    ↓
┌─────────────────────────────────────┐
│ Quality Signal Detection            │
│ + Discipline (scoped, tested)       │
│ - Fatigue (WIP, hacks)              │
│ ! Chaos (reverts, hotfixes)         │
│ * Pressure (urgency, bugs)          │
└─────────────────────────────────────┘
    ↓
┌─────────────────────────────────────┐
│ Motivation Inference                │
│ - Reality-driven (bugs, prod)       │
│ - Mental exercises (refactors)      │
└─────────────────────────────────────┘
```

### 4. Synthesis Layer
```
Analysis Results
    ↓
Report Generator (style: cynical/brutal/neutral)
    ↓
Structured Report
    ↓
Output Formatter (text/markdown/json)
```

---

## Implementation Checklist

### Core Engine
- [x] Commit extraction with metadata
- [x] Conventional commit parsing
- [x] Thematic clustering algorithm
- [x] Quality signal detection
- [x] Motivation inference
- [x] Verdict generation
- [x] Markdown export

### CLI Interface
- [x] Mix task with subcommands
- [x] Options parsing (days, style, output, save)
- [x] Colored terminal output
- [x] JSON export
- [x] File save to reports directory

### AIAD Integration
- [x] Command specification
- [x] Agent specification
- [x] Prompt fragment
- [x] Pattern documentation

### Platform Integration
- [ ] CLAUDE.md documentation update
- [ ] Command Registry update
- [ ] Agent Registry update
- [ ] Quality gates integration

---

## Usage Patterns

### Pattern 1: Weekly Review
```bash
# Every Monday morning
mix git_forensics --days 7 --style cynical --save
```

### Pattern 2: Sprint Retrospective
```bash
# At end of sprint
mix git_forensics --days 14 --output markdown --save
```

### Pattern 3: CI/CD Integration
```yaml
# .gitlab-ci.yml or .github/workflows
forensics:
  script: mix git_forensics --days 7 --output json
  artifacts:
    reports:
      forensics: .claude/reports/forensics/*.json
```

### Pattern 4: Pre-Release Audit
```bash
# Before major release
mix git_forensics --days 30 --style brutal
```

---

## Cluster Keywords

### Infrastructure
```
ci, cd, deploy, config, docker, fly.io, ollama, mcp, webhook,
environment, staging, production, kubernetes, terraform
```

### Domain Logic
```
feat, feature, implement, add, new, engine, analysis, decision,
jwt, billing, payment, counterfactual, stratified, business
```

### Experiments
```
temp, try, attempt, experiment, test, wip, draft, spike, poc
```

### Cleanup
```
fix, refactor, cleanup, remove, delete, credo, lint, warning,
compilation, deprecation, unused
```

### Documentation
```
doc, docs, readme, session, context, report, changelog, guide
```

### Quality
```
quality, gate, security, validation, safety, dialyzer, typespec,
test, coverage, spec, benchmark
```

### Mycelial
```
mycelial, mycelialize, propagate, evolve, evolution, genetic,
generation, agent, aiad, pattern, consciousness
```

---

## Quality Indicators

### Discipline (+)
- Scoped commits: `/\bfix\(.+\):/`
- Feature commits: `/\bfeat\(.+\):/`
- Test commits: `/\btest\(.+\):/`
- Production markers: `/PRODUCTION|production-ready/`
- Low file churn: < 10 files/commit average

### Fatigue (-)
- WIP markers: `/WIP|wip|TODO|FIXME/`
- Temporary code: `/temp|temporary|hack/`
- Forgotten items: `/oops|forgot|missed/`
- High frequency: > 10 commits/day

### Chaos (!)
- Reverts: `/revert|Revert/`
- Hotfixes: `/hotfix|HOTFIX|CRITICAL/`
- Merge conflicts: `/merge conflict/`
- Scope jumping: > 70% unique scopes

### Pressure (*)
- Urgency: `/urgent|URGENT|asap|ASAP/`
- Deployment: `/deploy|release|ship/`
- Bug density: `/bug|Bug|BUG/`

---

## Mycelial Propagation

### Cross-Domain Applications

This pattern can propagate to:

1. **Code Review**: Forensics-informed review comments
2. **Sprint Planning**: Historical pattern analysis
3. **Architecture Decisions**: Trend-based recommendations
4. **Team Health**: Development rhythm analysis
5. **Technical Debt**: Chaos signal accumulation

### Propagation Triggers

```yaml
mycelial-propagation:
  triggers:
    - event: "weekly_schedule"
      action: "generate_weekly_report"

    - event: "high_chaos_detected"
      action: "alert_team_lead"

    - event: "discipline_improvement"
      action: "celebrate_in_standup"

    - event: "fatigue_pattern_emerging"
      action: "suggest_break"
```

---

## Related Patterns

- `quality-gate-pattern` - Quality enforcement
- `evolution-pattern` - Platform evolution
- `commit-pattern` - Atomic commit coordination
- `review-pattern` - Code review process

---

*NO MERCY. NO DOUBTS.*

*Pattern Library v2.0 - Mycelial Propagation Enabled*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
