# Business Dashboard Implementation Plan - REVISED

**Senior Product Architect Review & Revision**
**Date**: 2026-01-18
**Reviewer**: Claude Code (Product Architecture + Backend Review)
**Status**: PRODUCTION-READY REVISION

---

## 1. HIGH-LEVEL DASHBOARD STRUCTURE

### Recommended Section Order & Rationale

```
┌─────────────────────────────────────────────────────────────┐
│  🎯 Business Dashboard - Revenue & Growth Health             │
├─────────────────────────────────────────────────────────────┤
│  📊 SECTION 1: USER ACQUISITION                             │
│      Why: Leading indicator, shows growth trajectory         │
│                                                              │
│  💰 SECTION 2: REVENUE & PACKAGES                           │
│      Why: Business sustainability, package performance      │
│                                                              │
│  🏢 SECTION 3: WORKSPACE ENGAGEMENT                         │
│      Why: Usage health, churn risk, upsell signals         │
│                                                              │
│  ⚡ SECTION 4: ACTIVATION & RETENTION                       │
│      Why: Product-market fit, user success patterns        │
│                                                              │
│  📈 SECTION 5: TRENDS & INSIGHTS                           │
│      Why: Directional awareness, anomaly detection         │
└─────────────────────────────────────────────────────────────┘
```

**Section Priority Reasoning**:
- **User Acquisition** first: Shows if pipeline is healthy
- **Revenue** second: Shows if business is sustainable
- **Workspace Engagement** third: Shows if customers get value (retention/churn predictor)
- **Activation** fourth: Shows if onboarding works
- **Trends** last: Context for everything above

---

## 2. REVISED METRICS SET

### A) USER ACQUISITION (unchanged but refined)
```
Registration Metrics:
├── Today: [count] registrations
├── Yesterday: [count] registrations
├── 7-day average: [count] registrations/day
├── Total active users: [count]
└── Growth rate: [%] week-over-week
```

**Rationale**: Registrations remain critical. "Active users" replaces "total registrations" because dormant accounts aren't valuable.

### B) REVENUE & PACKAGES (replaces generic purchases)
```
Package Distribution:
├── Free/Trial: [count] workspaces | $0 MRR
├── Starter: [count] workspaces | $[amount] MRR
├── Pro: [count] workspaces | $[amount] MRR
├── Team: [count] workspaces | $[amount] MRR
└── Enterprise: [count] workspaces | $[amount] MRR

Revenue Metrics:
├── Today's new subscriptions: [count] | $[amount]
├── This week's new subscriptions: [count] | $[amount]
├── Monthly Recurring Revenue: $[amount]
├── Average Revenue Per Workspace: $[amount]
└── Package upgrade rate: [%] (last 30 days)
```

**Critical**: Shows which packages drive revenue and upgrade patterns.

### C) WORKSPACE ENGAGEMENT (new - core business insight)
```
Usage Distribution:
├── Daily active: [count] workspaces (analyzed in last 24h)
├── Weekly active: [count] workspaces (analyzed in last 7d)
├── Monthly active: [count] workspaces (analyzed in last 30d)
├── Dormant: [count] workspaces (no analysis in 30+ days)

At-Risk Indicators:
├── Paid workspaces with zero usage (7d): [count]
├── Paid workspaces with low usage (7d): [count] (<3 analyses)
├── Trial workspaces approaching expiry: [count]

High-Value Signals:
├── Heavy users (>20 analyses/week): [count] workspaces
├── Consistent users (analysis 5+ days/week): [count] workspaces
└── Growing usage trend: [count] workspaces (+50% week-over-week)
```

**Critical**: Identifies churn risk and expansion opportunities.

### D) ACTIVATION & RETENTION (lightweight, actionable)
```
Activation Health:
├── New users who ran first analysis (7d): [%]
├── New users who upgraded to paid (30d): [%]
├── Time to first analysis (median): [days]

Retention Snapshot:
├── Workspace retention (7-day): [%]
├── Workspace retention (30-day): [%]
├── Paid workspace churn (monthly): [%]
└── Net Revenue Retention: [%] (last 30d)
```

**Note**: Lightweight cohorts, not full retention analysis.

---

## 3. DEFINITIONS (Production-Safe)

### Derived Metrics - Explicit Definitions

#### **Active Workspace**
- **Definition**: Workspace that executed at least 1 analysis in the specified period
- **Limitation**: Does not measure analysis quality or user satisfaction
- **Assumption**: Any analysis indicates workspace engagement

#### **Daily/Weekly/Monthly Active**
- **Definition**: Workspaces with 1+ analyses in 24h/7d/30d respectively
- **Limitation**: Clock-based, not session-based
- **Assumption**: Analysis frequency correlates with value received

#### **Dormant Workspace**
- **Definition**: Workspace with zero analyses in 30+ days AND still has active subscription
- **Limitation**: Excludes intentionally paused accounts
- **Assumption**: 30-day threshold indicates abandonment risk

#### **Low Usage (At-Risk)**
- **Definition**: Paid workspace with <3 analyses in 7 days
- **Limitation**: Arbitrary threshold, may vary by package tier
- **Assumption**: <3 weekly analyses indicates poor adoption

#### **Heavy User**
- **Definition**: Workspace with >20 analyses in 7-day rolling window
- **Limitation**: Raw volume, not complexity or value
- **Assumption**: High volume indicates strong product-market fit

#### **Package Upgrade Rate**
- **Definition**: (Workspaces upgraded in 30d) / (Total workspaces 30d ago) * 100
- **Limitation**: Does not account for downgrades or churns
- **Assumption**: Upgrades indicate value realization

#### **Net Revenue Retention**
- **Definition**: (MRR today) / (MRR 30 days ago) * 100, same workspace cohort
- **Limitation**: Simple 30-day snapshot, not true cohort analysis
- **Assumption**: Revenue growth from existing customers indicates expansion

#### **Time to First Analysis**
- **Definition**: Hours between user registration and first analysis execution
- **Limitation**: May be skewed by timezone, weekends
- **Assumption**: Faster activation predicts retention

### Risk Callouts
- **Seasonal Effects**: Registration patterns may vary by month/quarter
- **Weekend Skew**: B2B usage typically drops weekends
- **Package Mixing**: Upgrade rate affected by package introduction timing
- **Analysis Complexity**: Heavy users might be inefficient, not engaged

---

## 4. DATA DEPENDENCIES

### Required Tables/Events (Conceptual)
```sql
-- Existing (assumed)
users (id, email, inserted_at, last_sign_in_at)
workspaces (id, user_id, subscription_tier, subscription_status)
credit_transactions (workspace_id, amount, inserted_at)

-- Required for workspace usage
analyses (id, workspace_id, executed_at, status)
-- OR events table that tracks analysis execution

-- Required for package revenue
subscriptions (id, workspace_id, package_tier, mrr_cents, started_at, status)
-- OR enhanced workspace table with subscription details

-- Nice to have
workspace_usage_summary (workspace_id, date, analysis_count, last_analysis_at)
-- Daily pre-aggregated usage for performance
```

### Critical Ambiguities to Resolve

#### **Package/Subscription Model**
- **Question**: Where is package tier stored? (`workspaces.subscription_tier` vs separate `subscriptions` table?)
- **Impact**: Affects revenue calculations and upgrade tracking
- **Resolution Required**: Define subscription schema before implementation

#### **Analysis Definition**
- **Question**: What constitutes an "analysis"? (Any API call? Successful completion? Billable event?)
- **Impact**: Affects all usage metrics
- **Resolution Required**: Define analysis event tracking

#### **Revenue Recognition**
- **Question**: How is MRR calculated? (Pro-rated? Fixed monthly? Annual pre-pay?)
- **Impact**: Affects revenue metrics accuracy
- **Resolution Required**: Define revenue calculation rules

#### **Workspace vs User Metrics**
- **Question**: Should metrics track users or workspaces as primary entity?
- **Impact**: Affects retention and usage calculations
- **Resolution Required**: Choose primary business entity

#### **Trial Period Handling**
- **Question**: How long are trials? When do they convert/expire?
- **Impact**: Affects conversion and at-risk calculations
- **Resolution Required**: Define trial lifecycle

---

## 5. ARCHITECTURAL ADJUSTMENTS

### Recommended Module Split

#### **Keep in Business.Metrics** (Raw Facts)
```elixir
# Raw counts and sums - minimal computation
def registrations_today()
def registrations_yesterday()
def total_active_workspaces()
def analyses_count(period)
def subscription_counts_by_tier()
def total_mrr()
```

#### **New Module: Business.Analytics** (Derived Insights)
```elixir
# Complex calculations requiring business logic
def workspace_engagement_stats()
def package_performance()
def at_risk_workspaces()
def activation_funnel()
def retention_snapshot()
def usage_distribution()
```

#### **New Module: Business.Definitions** (Constants & Helpers)
```elixir
# Business rules and thresholds
@heavy_user_threshold 20  # analyses per week
@low_usage_threshold 3    # analyses per week
@dormant_period 30        # days

def classify_workspace_usage(analysis_count, period)
def calculate_upgrade_rate(from_date, to_date)
def format_currency(cents)
```

### Caching Strategy (Design Level)

#### **Cache Candidates**
- **Daily aggregates**: Registration counts, analysis counts per workspace
- **MRR calculations**: Package-level revenue (updates monthly)
- **Workspace classifications**: Heavy/low/dormant (updates daily)

#### **Cache Invalidation**
- **Real-time**: User registration (affects today's count)
- **Near real-time**: Analysis execution (affects usage metrics)
- **Batch**: MRR and package metrics (nightly refresh)

#### **Performance Considerations**
- **Workspace usage queries**: Most expensive - consider materialized view
- **Revenue calculations**: Complex aggregations - cache aggressively
- **Trend calculations**: 7-day windows - pre-compute daily

---

## 6. IMPLEMENTATION PHASING

### Phase 1: Truthful Foundation (Week 1)
**Goal**: Accurate basic metrics that won't mislead

**Scope**:
```
✓ User Registration (today/yesterday/7-day avg)
✓ Basic Package Distribution (count by tier)
✓ Simple Workspace Usage (daily/weekly/monthly active)
✓ Revenue by Package (if subscription model is clear)
✓ Basic At-Risk Indicator (paid workspaces with 0 usage)
```

**Data Requirements**:
- Confirm analysis tracking exists
- Confirm package/subscription model
- Implement basic Business.Metrics queries
- Simple LiveView dashboard

**Success Criteria**:
- Dashboard loads without errors
- Numbers are demonstrably accurate
- No misleading derived metrics

### Phase 2: Behavioral Insights (Week 2-3)
**Goal**: Understand workspace engagement patterns

**Scope**:
```
✓ Usage Distribution (heavy/consistent/dormant)
✓ At-Risk Workspace Detection
✓ Activation Metrics (time to first analysis)
✓ Basic Retention (7-day/30-day)
✓ Upgrade Rate Tracking
```

**Data Requirements**:
- Enhanced usage analysis
- Business.Analytics module
- Workspace classification logic
- Performance optimization (caching)

**Success Criteria**:
- Actionable insights for customer success
- Clear churn risk identification
- Upsell signal detection

### Phase 3: Advanced Intelligence (Week 4+)
**Goal**: Predictive and trend analysis

**Scope**:
```
✓ Net Revenue Retention calculation
✓ Usage trend analysis (growing/declining)
✓ Cohort retention (basic)
✓ Package performance comparison
✓ Seasonal adjustment
✓ Export capabilities
```

**Data Requirements**:
- Historical data analysis
- Trend calculation algorithms
- Advanced caching strategy
- Data warehouse considerations

**Success Criteria**:
- Strategic business insights
- Reliable trend identification
- Executive-ready metrics

---

## 7. PRODUCTION READINESS CHECKLIST

### Data Quality Safeguards
- [ ] **Null Handling**: All queries handle missing data gracefully
- [ ] **Division by Zero**: All percentage calculations check denominators
- [ ] **Timezone Consistency**: All date comparisons use UTC
- [ ] **Data Freshness**: Clear indication of when metrics were last updated

### Business Logic Validation
- [ ] **Metric Definitions**: Documented assumptions for every derived metric
- [ ] **Threshold Justification**: Business rationale for "heavy user", "at-risk" thresholds
- [ ] **Edge Case Handling**: Behavior defined for edge cases (new accounts, refunds, etc.)

### Performance Safeguards
- [ ] **Query Timeouts**: Dashboard loads in <3 seconds under normal load
- [ ] **Index Coverage**: All date-range and workspace queries have appropriate indexes
- [ ] **Caching Strategy**: Expensive calculations cached appropriately

### Stakeholder Alignment
- [ ] **Metric Definitions Approved**: All stakeholders agree on metric meanings
- [ ] **Threshold Values Confirmed**: Business teams agree on "at-risk", "heavy user" definitions
- [ ] **Reporting Cadence**: Clear schedule for metric updates and review

---

## 8. BLIND SPOTS & LIMITATIONS

### Known Limitations
1. **Usage Quality**: Measures quantity of analyses, not business value
2. **Customer Context**: Cannot distinguish between legitimate low usage vs abandonment
3. **Seasonal Patterns**: Initial version lacks seasonal adjustment
4. **Multi-User Workspaces**: May misrepresent engagement for team accounts
5. **Product Complexity**: Does not account for different analysis types

### Monitoring Recommendations
1. **Spot Check Accuracy**: Regularly validate metrics against manual counts
2. **Anomaly Detection**: Alert on sudden metric changes (>50% day-over-day)
3. **Customer Success Correlation**: Compare "at-risk" predictions with actual churn
4. **Revenue Reconciliation**: Ensure dashboard revenue matches billing system

### Future Considerations
1. **Customer Segmentation**: Industry, company size, use case
2. **Feature Usage**: Which specific features drive retention
3. **Support Correlation**: Relationship between support tickets and churn
4. **Competitive Intelligence**: External factors affecting metrics

---

## 9. CRITICAL PRE-IMPLEMENTATION QUESTIONS

### Must Resolve Before Starting Phase 1

#### 1. Subscription/Package Schema
**Question**: How is subscription data stored?
```
Option A: workspaces.subscription_tier field
Option B: Separate subscriptions table
Option C: Integration with external billing (Stripe/Chargebee)
```
**Decision Required**: [ ] Document actual schema

#### 2. Analysis Tracking
**Question**: How are analyses tracked?
```
Option A: Dedicated analyses table
Option B: Events/audit log table
Option C: Credit deduction records
```
**Decision Required**: [ ] Confirm analysis tracking mechanism

#### 3. MRR Definition
**Question**: How should Monthly Recurring Revenue be calculated?
```
Option A: Sum of active subscription amounts
Option B: Integration with billing system
Option C: Manual calculation from packages
```
**Decision Required**: [ ] Define MRR calculation method

#### 4. Trial Lifecycle
**Question**: How do trials work?
```
- Trial duration: [?] days
- Trial to paid conversion: automatic or manual?
- Trial expiry behavior: downgrade or delete?
```
**Decision Required**: [ ] Document trial lifecycle

#### 5. Primary Business Entity
**Question**: Is the primary unit "workspace" or "user"?
```
Workspace-centric: Multiple users per workspace, one subscription
User-centric: One user per subscription, multiple workspaces possible
```
**Decision Required**: [ ] Confirm primary business entity

---

## 10. RECOMMENDED FIRST STEPS

### Immediate Actions (Before Implementation)

1. **Schema Audit** (1-2 hours)
   - Review actual database schema
   - Document subscription model
   - Identify analysis tracking mechanism
   - Note any missing tables/fields

2. **Stakeholder Alignment** (1 meeting)
   - Present revised plan to business stakeholders
   - Agree on metric definitions
   - Confirm priority metrics
   - Set success criteria

3. **Data Quality Check** (2-4 hours)
   - Run sample queries on production data
   - Identify data quality issues
   - Estimate query performance
   - Plan necessary indexes

4. **Decision Documentation** (1 hour)
   - Answer all 5 critical questions above
   - Document assumptions
   - Get sign-off from product owner

### After Decisions Made

5. **Phase 1 Implementation** (Week 1)
   - Start with original implementation plan
   - Focus on truthful, accurate metrics
   - Avoid premature optimization
   - Build incrementally

---

## 11. SUCCESS METRICS FOR THE DASHBOARD ITSELF

### How to Measure Dashboard Success

#### Usage Metrics
- Dashboard views per week
- Unique users viewing dashboard
- Average time spent on dashboard
- Sections most frequently viewed

#### Business Impact
- Decisions made based on dashboard insights
- At-risk workspaces saved through early intervention
- Upsells triggered by high-value signals
- Customer success team satisfaction

#### Data Quality
- Metric accuracy validation rate
- Stakeholder confidence in numbers
- Discrepancies with manual counts
- Time to resolve data issues

---

## APPENDIX A: Dashboard UI Mockup (Revised)

```
┌────────────────────────────────────────────────────────────────────┐
│  🎯 Business Dashboard - Sparkline                                │
│  Last updated: 2026-01-18 19:30:00 UTC         [🔄 Auto-refresh] │
├────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  📊 USER ACQUISITION                                               │
│  ┌─────────────────┬─────────────────┬─────────────────┐          │
│  │  Today          │  Yesterday      │  7-Day Avg      │          │
│  │  🟢 12          │  15             │  13.2           │          │
│  │  -20% ↓        │                 │  +5% WoW        │          │
│  └─────────────────┴─────────────────┴─────────────────┘          │
│  Total Active Users: 1,089                                        │
│                                                                     │
│  💰 REVENUE & PACKAGES                                            │
│  ┌─────────────────────────────────────────────────────────┐      │
│  │  Package         │  Workspaces  │  MRR        │  %     │      │
│  │  Free/Trial      │  847         │  $0         │  68%   │      │
│  │  Starter ($49)   │  189         │  $9,261     │  15%   │      │
│  │  Pro ($199)      │  156         │  $31,044    │  13%   │      │
│  │  Team ($499)     │  42          │  $20,958    │  3%    │      │
│  │  Enterprise      │  13          │  $19,500    │  1%    │      │
│  │  ─────────────────────────────────────────────────────  │      │
│  │  TOTAL MRR: $80,763          ARPU: $64.76              │      │
│  └─────────────────────────────────────────────────────────┘      │
│                                                                     │
│  This Week: 8 new subscriptions | $1,592 new MRR                 │
│  Upgrade Rate (30d): 4.2%                                         │
│                                                                     │
│  🏢 WORKSPACE ENGAGEMENT                                          │
│  ┌─────────────────────────────────────────────────────────┐      │
│  │  Usage Tier       │  Count  │  % of Total  │  Status   │      │
│  │  Daily Active     │  234    │  19%         │  🟢       │      │
│  │  Weekly Active    │  456    │  37%         │  🟢       │      │
│  │  Monthly Active   │  687    │  55%         │  🟡       │      │
│  │  Dormant (30d+)   │  560    │  45%         │  🔴       │      │
│  └─────────────────────────────────────────────────────────┘      │
│                                                                     │
│  ⚠️ At-Risk Indicators:                                           │
│  • Paid workspaces with 0 usage (7d): 23                         │
│  • Paid workspaces with low usage (7d): 47                       │
│  • Trial workspaces expiring soon: 12                            │
│                                                                     │
│  ⭐ High-Value Signals:                                           │
│  • Heavy users (>20/week): 34 workspaces                         │
│  • Consistent users (5+ days/week): 89 workspaces                │
│  • Growing usage trend: 23 workspaces                            │
│                                                                     │
│  ⚡ ACTIVATION & RETENTION                                        │
│  ┌─────────────────────────────────────────────────────────┐      │
│  │  Activation (7d)                                         │      │
│  │  • First analysis rate: 67% (103/154 new users)         │      │
│  │  • Time to first analysis: 2.3 days (median)            │      │
│  │                                                          │      │
│  │  Retention                                               │      │
│  │  • 7-day workspace retention: 78%                       │      │
│  │  • 30-day workspace retention: 62%                      │      │
│  │  • Paid workspace churn (monthly): 8.5%                 │      │
│  │  • Net Revenue Retention: 103%                          │      │
│  └─────────────────────────────────────────────────────────┘      │
│                                                                     │
│  📈 TRENDS & INSIGHTS                                             │
│  ┌────────────────────────────────────────────────────────┐        │
│  │  7-Day Registration Trend                              │        │
│  │   15 ─┐                                               │        │
│  │       │     ╱╲                                        │        │
│  │   10 ─┤    ╱  ╲    ╱╲                                │        │
│  │       │   ╱    ╲  ╱  ╲                               │        │
│  │    5 ─┤  ╱      ╲╱    ╲                              │        │
│  │       │ ╱              ╲                             │        │
│  │    0 ─┴──────────────────────────────────────        │        │
│  │       Mon Tue Wed Thu Fri Sat Sun                    │        │
│  └────────────────────────────────────────────────────────┘        │
│                                                                     │
└────────────────────────────────────────────────────────────────────┘
```

---

## APPENDIX B: Comparison - Original vs Revised Plan

| Aspect | Original Plan | Revised Plan |
|--------|---------------|--------------|
| **Purchases** | Generic "purchases today/yesterday/total" | Package-level MRR breakdown |
| **Revenue** | Simple transaction sums | MRR, ARPU, package distribution |
| **Usage** | Minimal (7-day trend only) | Comprehensive workspace engagement |
| **At-Risk** | Not included | Dedicated at-risk indicators |
| **Retention** | Not included | Lightweight retention metrics |
| **Phasing** | Single implementation | 3-phase incremental rollout |
| **Definitions** | Assumed | Explicit with limitations |
| **Blind Spots** | Not documented | Clearly stated |

---

**IMPLEMENTATION RECOMMENDATION**: Proceed with Phase 1 immediately. The foundation is solid, metrics are defensible, and the incremental approach allows for learning and refinement based on real usage patterns.

**RISK MITIGATION**: Primary risk is metric misinterpretation. Mitigate with clear definitions, regular validation, and stakeholder education on limitations.

**NEXT STEP**: Resolve the 5 critical pre-implementation questions (Section 9) before starting Phase 1 development.

---

**Prepared by**: Claude Code (Senior Product Architect Review)
**Date**: 2026-01-18
**Version**: 2.0 (Revised)
**Status**: Ready for Pre-Implementation Discovery Phase 🚀

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
