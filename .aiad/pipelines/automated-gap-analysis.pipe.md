# AIAD Pipeline: automated-gap-analysis

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

## Pipeline Classification
- **Type**: AUTOMATED WORKFLOW
- **Authority**: ARCHER SUPREME
- **Trigger**: Scheduled/Event-driven
- **Duration**: 25 minutes (full cycle)

## Description
Fully automated gap analysis pipeline that scans the platform for gaps and automatically creates GitLab issues using atomic decomposition methodology.

## Pipeline Specification

```yaml
pipeline-spec:
  id: "automated-gap-analysis"
  name: "Automated Gap Analysis & Issue Creation"
  version: "1.0.0"
  classification: "P0-CRITICAL"

  trigger:
    type: "scheduled"
    schedule: "0 9 * * 1"  # Every Monday at 9 AM
    manual: true
    events:
      - "git_push_to_main"
      - "quality_gate_failure"
      - "manual_trigger"

  variables:
    DRY_RUN: "false"
    PRIORITY_FILTER: ""
    SCOPE: "all"
    AUTO_CREATE_ISSUES: "true"

  phases:
    - id: "gap-discovery"
      name: "Gap Detection & Analysis"
      timeout: "5m"
      agent: "automated-gap-analysis-controller"

    - id: "atomic-decomposition"
      name: "Issue Atomization"
      timeout: "10m"
      depends_on: ["gap-discovery"]
      agent: "automated-gap-analysis-controller"

    - id: "gitlab-integration"
      name: "GitLab Issue Creation"
      timeout: "5m"
      depends_on: ["atomic-decomposition"]
      agent: "automated-gap-analysis-controller"

    - id: "intelligence-reporting"
      name: "Gap Analytics & Reporting"
      timeout: "5m"
      depends_on: ["gitlab-integration"]
      agent: "automated-gap-analysis-controller"
```

## Execution Phases

### Phase 1: Gap Discovery (5 minutes)
```bash
# Documentation gap detection
find apps/ -name "*.ex" -path "*/lib/*" | while read app; do
  app_dir=$(echo $app | cut -d/ -f1-2)
  [ ! -f "$app_dir/CLAUDE.md" ] && echo "Missing CLAUDE.md: $app_dir"
done

# Test coverage gap analysis
mix test.coverage.check --threshold 90 --format gaps

# AIAD registry drift detection
./.aiad/bin/aiad validate --check-drift

# Quality gate analysis
mix quality.gates --export-gaps gaps-$(date +%Y%m%d).json
```

### Phase 2: Atomic Decomposition (10 minutes)
```bash
# Generate atomic issues for each gap
node scripts/atomize-gaps.js gaps-$(date +%Y%m%d).json tmp/

# Validate atomic structure
for file in tmp/atomic_issue_*.json; do
  jq -e '.title and .description and .labels' "$file" >/dev/null || echo "Invalid: $file"
done

# Estimate effort and assign priorities
elixir scripts/enrich-atomic-issues.exs tmp/
```

### Phase 3: GitLab Integration (5 minutes)
```bash
# Create real GitLab issues from atomic JSON via the unified entry point
# (GITL v1.2.0 — single point of implementation, rich 6-section body)
for f in tmp/atomic_issue_*.json; do
  scripts/gitl-create-issue.sh --from-json "$f"
done

# Verify issue creation
mix issues sync gitlab --verify-created

# Update local issue tracking
mix issues sync gitlab --import-created
```

### Phase 4: Intelligence & Reporting (5 minutes)
```bash
# Generate gap analysis report
elixir scripts/generate-gap-report.exs --output .claude/reports/

# Update platform health metrics
mix platform.health --update-gap-metrics

# Schedule next analysis cycle
mix tasks.schedule automated_gap_analysis --interval weekly
```

## Integration Points

### AIAD Commands
- **Primary**: `/analyze-gaps-auto` - Execute full automated pipeline
- **Targeted**: `/analyze-gaps-auto --type documentation`
- **Scheduled**: `/analyze-gaps-auto --schedule weekly`

### GitLab Integration
- **Environment**: Uses `GITLAB_TOKEN` and `GITLAB_PROJECT_ID`
- **Labels**: Applies consistent labeling (`type::`, `priority::`, `scope::`)
- **Milestones**: Automatically assigns based on effort estimation

### Quality Gates Integration
- **Triggers**: Integrates with `mix quality.gates` for gap detection
- **Metrics**: Updates platform health metrics with gap analysis results
- **Notifications**: Sends alerts for critical gaps requiring immediate attention

## Safety & Quality

### Dry Run Mode
```bash
# Test pipeline without creating real issues
/analyze-gaps-auto --dry-run

# Validate atomic decomposition only
/analyze-gaps-auto --validate-only
```

### Error Recovery
- Automatic rollback of partial issue creation on failure
- Duplicate detection prevents creating redundant issues
- Rate limiting respects GitLab API limits
- Circuit breaker pattern for API failures

### Quality Gates
- All atomic issues must pass validation before creation
- Priority assignment must be justified with impact analysis
- Effort estimation validated against historical data
- GitLab API responses verified for successful creation

## Monitoring & Analytics

### Success Metrics
- Gap detection accuracy (real gaps vs false positives)
- Issue resolution velocity (creation to completion time)
- Platform health improvement (gap reduction over time)
- GitLab integration reliability (API success rate)

### Reporting
- Weekly gap analysis summary reports
- Trend analysis of platform health gaps
- Automated recommendations for priority improvements
- Executive dashboard with gap metrics

## Usage Examples

### Full Automated Execution
```bash
# Complete automated gap analysis and issue creation
/analyze-gaps-auto

# Result: Detects gaps → Creates atomic issues → Creates GitLab issues → Generates report
```

### Targeted Analysis
```bash
# Focus on documentation gaps only
/analyze-gaps-auto --type documentation --priority p0-only

# Focus on specific apps
/analyze-gaps-auto --apps "presales,mcp,storage_core"
```

### Scheduled Execution
```bash
# Set up weekly automated analysis
/analyze-gaps-auto --schedule weekly --auto-create true

# Manual trigger of scheduled analysis
/analyze-gaps-auto --trigger manual
```

---

**Pipeline Authority**: ARCHER SUPREME - Automated Gap Analysis
**Integration Status**: Production Ready - Full GitLab Integration
**Execution Mode**: Autonomous with Manual Override Capability

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
