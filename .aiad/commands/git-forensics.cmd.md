# /git-forensics - Git Forensics Analysis Command

**Classification**: TACTICAL INTELLIGENCE
**Authority Level**: UNIVERSAL
**Doctrine**: NO MERCY, NO DOUBTS

---

## Purpose

Transform raw git history into brutal, honest reports about what actually happened in a repository. No PR marketing. No managerial newspeak. Just truth that makes authors either nod or get angry.

## Philosophy

> "Člověk dlouho věří, že svět funguje na základě dobrých úmyslů. Pak začne stavět systémy. A zjistí, že realita má jednu nepříjemnou vlastnost: nereaguje na omluvy."

This command embodies the NO MERCY, NO DOUBTS doctrine applied to git history analysis.

---

## Command Specification

```yaml
command-spec:
  name: "git-forensics"
  version: "1.0.0"
  category: "intelligence"
  authority: "universal"
  doctrine: "no-mercy-no-doubts"

  description: |
    Cynical git history analysis that distinguishes signal from noise,
    progress from activity, discipline from chaos.

  usage:
    primary: "/git-forensics [--days N] [--style STYLE]"
    aliases:
      - "/forensics"
      - "/git-review"

  arguments:
    - name: "days"
      type: "integer"
      default: 14
      description: "Number of days to analyze"
      range: [1, 365]

    - name: "style"
      type: "enum"
      default: "cynical"
      options:
        - value: "cynical"
          description: "Dry, ironic, technically precise"
        - value: "brutal"
          description: "No mercy, maximum honesty"
        - value: "neutral"
          description: "Factual without editorial"

    - name: "output"
      type: "enum"
      default: "text"
      options:
        - value: "text"
          description: "Terminal-friendly colored output"
        - value: "markdown"
          description: "Markdown format for documentation"
        - value: "json"
          description: "Structured JSON for integration"

    - name: "save"
      type: "boolean"
      default: false
      description: "Save report to .claude/reports/forensics/"

  outputs:
    success:
      - type: "report"
        format: "forensics-report-v1"
        sections:
          - "high_level_overview"
          - "thematic_clusters"
          - "implicit_motivations"
          - "quality_signals"
          - "final_verdict"

    failure:
      - type: "error"
        codes:
          - "GIT_ERROR": "Git repository access failed"
          - "PARSE_ERROR": "Failed to parse commit history"
          - "NO_COMMITS": "No commits found in specified period"

  implementation:
    mix_task: "mix git_forensics"
    elixir_module: "PrismaticCore.GitForensics"

  integrations:
    - tool: "claude-code"
      trigger: "on-demand"
    - tool: "gitlab-ci"
      trigger: "scheduled"
    - tool: "github-actions"
      trigger: "scheduled"

  quality_gates:
    pre_execution:
      - check: "git_repository_exists"
        required: true
      - check: "sufficient_history"
        required: false

    post_execution:
      - check: "report_generated"
        required: true
      - check: "all_sections_populated"
        required: true

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Report Structure

### 1. High-Level Overview
What actually moved in the system (architecture, behavior, capabilities, stability).

### 2. Thematic Clusters
Grouped changes by category:
- **Infrastructure / Stability**: CI/CD, deployment, configuration
- **Domain Logic**: Features, business rules, core functionality
- **Experiments / Dead Ends**: Temporary changes, WIP, abandoned approaches
- **Cleanup vs. Real Progress**: Refactoring with impact vs. cosmetic changes

### 3. Implicit Motivations
Inferred *why* changes were made:
- Reality-driven (bugs, production issues, external pressure)
- Mental exercises (refactoring without clear benefit)

### 4. Quality Signals
Detected patterns indicating:
- **Discipline**: Scoped commits, tests, production focus
- **Fatigue**: WIP commits, temporary hacks, forgotten items
- **Chaos**: Reverts, hotfixes, merge conflicts
- **Pressure**: Urgency markers, deployment pressure, bug density

### 5. Final Verdict
1-3 sentences. Hard truth. No comfort.

---

## Output Styles

### Cynical (Default)
```
Dry, ironic, technically precise. Prefers meaning over activity.
Makes author nod or get angry, but know it's true.
```

### Brutal
```
Maximum honesty. No diplomatic language. Direct accusations.
For those who can handle unfiltered feedback.
```

### Neutral
```
Factual reporting without editorial commentary.
Numbers and patterns, no interpretation.
```

---

## Usage Examples

### Basic Analysis
```bash
/git-forensics
```

### Extended Period with Brutal Style
```bash
/git-forensics --days 30 --style brutal
```

### Export for Documentation
```bash
/git-forensics --days 14 --output markdown --save
```

### JSON for CI Integration
```bash
/git-forensics --days 7 --output json
```

---

## Integration with Platform

### Mix Task
```bash
mix git_forensics report --days 14 --style cynical
mix git_forensics commits --days 7
mix git_forensics clusters --days 14
mix git_forensics quality --days 14
mix git_forensics verdict --days 14 --style brutal
```

### Elixir API
```elixir
# Full report
{:ok, report} = PrismaticCore.GitForensics.generate_report(days: 14, style: :cynical)

# Individual components
{:ok, commits} = PrismaticCore.GitForensics.extract_commits(days: 14)
{:ok, clusters} = PrismaticCore.GitForensics.cluster_commits(commits)
{:ok, signals} = PrismaticCore.GitForensics.detect_quality_signals(commits)
verdict = PrismaticCore.GitForensics.generate_verdict(commits, clusters, signals, :cynical)
```

---

## Scheduled Analysis

### GitLab CI Integration
```yaml
git-forensics-weekly:
  stage: analysis
  script:
    - mix git_forensics --days 7 --output markdown --save
  artifacts:
    paths:
      - .claude/reports/forensics/
  only:
    - schedules
```

### GitHub Actions Integration
```yaml
name: Weekly Git Forensics
on:
  schedule:
    - cron: '0 9 * * MON'  # Every Monday 9 AM

jobs:
  forensics:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      - name: Run Git Forensics
        run: mix git_forensics --days 7 --output markdown --save
```

---

## Related Commands

- `/evolve` - Platform evolution (uses forensics for context)
- `/quality-enforce` - Quality gate enforcement
- `/commit` - Atomic commit coordination
- `/review` - Code review with forensics context

---

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory

  violations:
    - level: "L1"
      trigger: "Empty report section"
      action: "Warning + Investigation"

    - level: "L2"
      trigger: "Neutral verdict for chaotic history"
      action: "Style override to brutal"

    - level: "L3"
      trigger: "PR marketing language detected"
      action: "Report rejection + Rewrite"
```

---

*NO MERCY. NO DOUBTS.*

*Generated for AIAD Standard v2.0*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
