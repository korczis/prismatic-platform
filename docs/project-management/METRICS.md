# Metrics & Analytics Specification

**Version**: 1.0.0  
**Classification**: DELIVERY METRICS & OBSERVABILITY  
**Doctrine**: GITL v1.4.0 · NMND · ZERO · PERF · SCTX

---

## 1. Metrics Taxonomy

Metrics in Prismatic Platform are strictly categorized into 4 operational domains:

```text
┌─────────────────────────┐      ┌─────────────────────────┐
│      FLOW METRICS       │      │    DELIVERY METRICS     │
│ WIP · Lead · Cycle · V  │      │ Scope Churn · Burn Rate │
└────────────┬────────────┘      └────────────┬────────────┘
             │                                │
             ▼                                ▼
┌─────────────────────────┐      ┌─────────────────────────┐
│  TRACEABILITY METRICS   │      │      CI / CD & DORA     │
│ Linkage · Metadata Cov  │      │ Pipeline · TTMerge · CFR│
└─────────────────────────┘      └─────────────────────────┘
```

---

## 2. Flow Metrics Catalog

### 2.1 Work In Progress (WIP)
- **Definition**: Active open issues currently under execution across in-progress, review, and verification stages.
- **Formula**: $\text{WIP} = \sum (\text{issues} \in \{\text{status/in-progress}, \text{status/review}, \text{status/ready-for-verification}\})$
- **Target SLO**: $\le 15$ concurrent issues across the umbrella.
- **Action Trigger**: If $\text{WIP} > 15$, halt new ticket starts until existing PRs are reviewed and merged.

### 2.2 Issue Lead Time
- **Definition**: Total calendar duration from issue creation to verified closure.
- **Formula**: $\text{Lead Time} = t_{\text{closed}} - t_{\text{created}}$
- **Aggregation**: Median & 90th percentile ($P_{90}$) over a rolling 30-day window.
- **Target SLO**: $\text{Median} \le 48\text{h}$, $P_{90} \le 120\text{h}$.
- **Action Trigger**: If $P_{90} > 120\text{h}$, trigger backlog decomposition review.

### 2.3 Execution Cycle Time
- **Definition**: Active development duration from starting implementation to completion.
- **Formula**: $\text{Cycle Time} = t_{\text{closed}} - t_{\text{in-progress}}$
- **Target SLO**: $\text{Median} \le 24\text{h}$, $P_{90} \le 72\text{h}$.
- **Action Trigger**: If $\text{Cycle Time} > 72\text{h}$, split issue into smaller atomic deliverables.

### 2.4 Throughput Velocity
- **Definition**: Number of verified issues completed per rolling 7-day period.
- **Formula**: $\text{Throughput} = \text{Count}(\text{closed issues in last 7 days with evidence})$.
- **Target SLO**: $\ge 20\text{ issues / week}$.
- **Action Trigger**: If throughput drops $> 30\%$ week-over-week, investigate CI/CD test flakes or review bottlenecks.

---

## 3. Delivery & Milestone Metrics

### 3.1 Milestone Completion Rate
- **Definition**: Percentage of milestone deliverables completed relative to total committed scope.
- **Formula**: $\text{Completion \%} = \frac{\text{Closed Milestone Issues}}{\text{Total Milestone Issues}} \times 100$
- **Target SLO**: $100\%$ on or before milestone due date.

### 3.2 Scope Churn
- **Definition**: Ratio of emergent/unplanned work injected into a milestone after sprint kickoff.
- **Formula**: $\text{Scope Churn \%} = \frac{\text{Issues Added Post-Kickoff}}{\text{Initial Committed Scope}} \times 100$
- **Target SLO**: $\le 15\%$.
- **Action Trigger**: If churn $> 20\%$, enforce stricter intake gate and defer non-critical scope to next milestone.

---

## 4. Traceability & Governance Metrics

### 4.1 GITL Commit Linkage Rate
- **Definition**: Percentage of commits in the repository history carrying valid issue references (`Refs: #NNN` or `Closes: #NNN`).
- **Target SLO**: **100.0%** (Strict NMND invariant enforced by `.githooks/commit-msg.d/10-gitl-issue-linkage`).
- **Command**: `just gitl-audit 50`

### 4.2 Issue Metadata Completeness
- **Definition**: Percentage of open issues with full 5-way metadata (Milestone + Priority + Type + Scope + Assignee).
- **Target SLO**: **100.0%**.
- **Current Measurement**: **100.0%** across all 2,063 issues in `korczis/prismatic-platform`.

---

## 5. DORA & CI/CD Metrics (Capability-Gated)

| Metric | Source | Formula | Target | Degradation Strategy |
|---|---|---|---|---|
| **Deployment Frequency** | GitLab Releases / Fly.io API | Releases per week | $\ge 2 / \text{week}$ | Derived from Git tags & release logs |
| **Lead Time for Changes** | Merge Requests API | $t_{\text{merged}} - t_{\text{first\_commit}}$ | $\le 12\text{h}$ | Calculated via GitLab REST API |
| **Change Failure Rate** | CI Pipelines API | $\frac{\text{Failed Post-Merge Pipelines}}{\text{Total Pipelines}}$ | $< 5\%$ | Automated CI pipeline health probe |
| **Time to Restore (MTTR)** | Incident Issues API | $t_{\text{incident\_closed}} - t_{\text{incident\_opened}}$ | $< 1\text{h}$ | Measured from `priority/P0` turnaround |
