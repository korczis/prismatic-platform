# AIAD Time Tracking — Vynucování záznamu času (AIAD Time Tracking Enforcement Policy)

**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28) — POVINNÉ GitLab time tracking

## 🇨🇿 Manažerské shrnutí

Tato politika vynucuje povinné zaznamenávání času na všech AIAD úkolech. Každý ticket v GitLab issue tracking systému musí mít time-tracking record — kolik času bylo skutečně stráveno, jak dlouho každá fáze trvala, kde byly delays a proč. Bez záznamu času není možné měřit produktivitu, identifikovat bottlenecks, nebo plánovat budoucí sprinty.

V praxi: každý vývojář (lidský i AI agent) zaznamenává čas přes GitLab time tracking commands (`/spend 2h` v issue komentáři, `/estimate 1d`). AIAD agenti automaticky logují svou execution duration přes telemetry events. M5M (Max 5 minutes) doctrine se opírá o tyto záznamy — pokud step trvá déle než 5 minut, time tracking to zachytí a alert spustí task decomposition guidance.

Pre-commit hook kontroluje, že commit referencuje issue s aktivním time tracking. CI pipeline analyzuje commit-to-issue ratios a flaguje commits bez issue link nebo issues bez time tracking. Periodické reporty agregují data do produktivity dashboards na `/hub/quality-reports`.

Politika také pokrývá attribution: time se atribuuje na konkrétní actor (user ID nebo agent ID), takže lze rekonstruovat, kdo co a kdy dělal. Toto je důležité pro REAL pillar (evidence audit linkage) — pokud je incident, time tracking poskytuje audit trail pro investigation.

Cross-pillar: M5M (granular execution), GITL (GitLab integration), REAL (audit linkage), NCLB (every claim evidence-backed including productivity claims).

## Original English specification

**Version**: 1.0.0 (original) - MANDATORY GitLab Time Tracking
**Last Updated**: 2025-12-14
**Enforcement Level**: MANDATORY P0 - No Exceptions

This policy defines **MANDATORY** time tracking standards for ALL AIAD operations and GitLab issue management.

## 1. MANDATORY Issue Time Estimation

**EVERY GitLab issue MUST have time estimate before work begins**

### Estimation Standards

| Effort Label | Time Estimate | GitLab Format |
|--------------|---------------|---------------|
| `effort::small` | 4-8 hours | `1d` |
| `effort::medium` | 2-3 days | `2d` |
| `effort::large` | 4-5 days | `4d` |
| `effort::extra-large` | 8+ days | `8d` |

### Estimation Protocol

1. **Before starting work**: Verify issue has `/estimate` set
2. **If missing**: Add estimate using `glab api -X POST "projects/{id}/issues/{iid}/time_estimate" -f "duration=Xd"`
3. **Complex issues**: Break down into sub-issues with individual estimates

## 2. MANDATORY Time Spent Tracking

**ALL work MUST be logged to corresponding GitLab issue**

### Time Tracking Protocol

```bash
# Log time spent on issue
glab api -X POST "projects/{id}/issues/{iid}/add_spent_time" -f "duration=Xh"

# Example: Log 4 hours to issue #71
glab api -X POST "projects/korczis%2Fprismatic-platform/issues/71/add_spent_time" -f "duration=4h"
```

### When to Log Time

| Action | Timing | Requirement |
|--------|--------|-------------|
| Starting work | Immediately | Mark issue in_progress |
| Completing task | On completion | Log total time |
| Session end | Before closing | Log accumulated time |
| Code review | After review | Log review time |

### Time Formats

- Hours: `1h`, `2h`, `4h`
- Days: `1d` (= 8h), `2d` (= 16h)
- Minutes: `30m`, `45m`
- Combined: `2h30m`, `1d4h`

## 3. Session Integration

**EVERY Claude Code session MUST track time**

### Session Start Protocol

1. Identify active GitLab issue(s)
2. Verify time estimates exist
3. Note session start time
4. Mark issues as in_progress

### Session End Protocol

1. Calculate total session time
2. Allocate time to issues worked
3. Log time spent using API
4. Update issue status if complete

## 4. Enforcement via Pre-Commit Hook

The following checks are MANDATORY before commit:

```bash
# Pre-commit enforcement (integrated into .githooks/pre-commit)
check_time_tracking() {
  # 1. Get changed files
  # 2. Identify related issues
  # 3. Verify time logged
  # 4. Block commit if missing
}
```

## 5. AIAD Agent Compliance

**ALL AIAD agents MUST**:

1. Check for time estimate on assigned issues
2. Log time spent during execution
3. Report time metrics in completion status
4. Alert if estimate exceeded by >50%

### Agent Time Tracking Spec

```yaml
time_tracking:
  required: true
  estimate_required: true
  log_on_complete: true
  alert_threshold: 150%  # Alert if >150% of estimate
```

## 6. Reporting Requirements

### Weekly Time Report

Automatically generated report including:
- Total time spent per milestone
- Estimate vs actual comparison
- Overrun analysis
- Velocity metrics

### Burndown Integration

GitLab milestone burndown charts use time tracking data:
- Milestone time estimate = sum of issue estimates
- Progress = sum of logged time
- Remaining = estimate - logged

## 7. Exceptions

**NO EXCEPTIONS for issues linked to milestones**

For exploratory work without issues:
1. Create issue first
2. Add estimate
3. Log time
4. Close issue when complete

---

## Implementation Commands

```bash
# Add estimate to issue
glab api -X POST "projects/korczis%2Fprismatic-platform/issues/{iid}/time_estimate" -f "duration=2d"

# Log time spent
glab api -X POST "projects/korczis%2Fprismatic-platform/issues/{iid}/add_spent_time" -f "duration=4h"

# Check time stats
glab api "projects/korczis%2Fprismatic-platform/issues/{iid}/time_stats"

# Reset time estimate
glab api -X POST "projects/korczis%2Fprismatic-platform/issues/{iid}/reset_time_estimate"

# Reset spent time
glab api -X POST "projects/korczis%2Fprismatic-platform/issues/{iid}/reset_spent_time"
```

---

*ARCHER SUPREME Time Tracking Enforcement Policy - 2025-12-14*
*Authority: MANDATORY P0 - No Exceptions*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
