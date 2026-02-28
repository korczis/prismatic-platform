# Phase 1 Lock – Business Dashboard

**FINAL AUTHORITY DOCUMENT**
**Date**: 2026-01-18
**Version**: 1.1.0 (CREDIT BALANCE FILTERING REFINEMENT)
**Status**: EXECUTIVE SCOPE CONTRACT
**Violation Policy**: IMPLEMENTATION HALT

---

## 1. PHASE 1 PURPOSE

Phase 1 establishes a **truthful foundation** of basic business facts that can be verified against source systems. The dashboard will display raw counts and basic distributions without interpretation, inference, or prediction. This phase exists to prevent misleading metrics from entering the business intelligence ecosystem.

Phase 1 explicitly does NOT attempt to provide business insights, predict user behavior, calculate financial performance, or recommend actions. It does NOT measure customer success, product-market fit, or business health. These concepts require data maturity and business logic validation that Phase 1 cannot provide.

---

## 2. ALLOWED METRICS (EXPLICIT LIST)

### REGISTRATIONS
- **Today's Registrations**: Count of users created in last 24 hours. Data source: `users.inserted_at`. Does NOT measure user quality or likelihood of conversion.
- **Yesterday's Registrations**: Count of users created 24-48 hours ago. Data source: `users.inserted_at`. Does NOT measure growth trends.
- **7-Day Registration Count**: Sum of registrations in last 7 calendar days. Data source: `users.inserted_at`. Does NOT indicate seasonality or business trajectory.

### PACKAGES
- **Package Distribution**: Count of workspaces by subscription tier (Free, Starter, Pro, Team, Enterprise). Data source: `workspaces.subscription_tier`. Does NOT measure package performance or revenue optimization.
- **Today's New Subscriptions**: Count of workspaces that changed from Free to any paid tier today. Data source: subscription status change events. Does NOT measure conversion effectiveness.

### WORKSPACE USAGE
- **Daily Active Workspaces**: Count of workspaces that executed 1+ analyses in last 24 hours. Data source: analysis execution events. Does NOT measure user satisfaction or value realization.
- **Weekly Active Workspaces**: Count of workspaces that executed 1+ analyses in last 7 days. Data source: analysis execution events. Does NOT indicate engagement quality.
- **Zero-Usage Workspaces**: Count of workspaces with zero analyses in last 7 days. Data source: analysis execution events. Does NOT predict churn or identify problems.

### RISK SIGNAL
- **Paid Workspaces with Credit Balance > 5 and Zero Usage (7d)**: Count of workspaces that meet ALL three criteria: (1) subscription_tier is non-Free, AND (2) current credit balance is greater than 5, AND (3) zero completed analyses in last 7 days. Data sources: `workspaces.subscription_tier`, workspace credit balance system, analysis execution events. Does NOT constitute churn prediction, usage quality assessment, or business intelligence. Does NOT imply financial value, customer satisfaction, or actionable insights.

---

## 3. HARD EXCLUSIONS (NON-NEGOTIABLE)

The following metrics and concepts are **FORBIDDEN** in Phase 1:

**FINANCIAL METRICS**:
- Monthly Recurring Revenue (MRR)
- Annual Recurring Revenue (ARR)
- Average Revenue Per User (ARPU)
- Average Revenue Per Workspace
- Revenue growth rates
- Lifetime Value (LTV)
- Credit balance utilization rates
- Credit spend analysis

**BEHAVIORAL ANALYTICS**:
- Upgrade rates
- Conversion rates
- Retention percentages
- Churn rates
- Net Revenue Retention
- User cohort analysis
- Credit usage patterns

**USAGE CLASSIFICATIONS**:
- "Heavy users" vs "light users"
- "Active" vs "inactive" users
- "At-risk" classifications beyond zero usage
- Usage trend analysis
- Engagement scoring
- Credit balance-based user segmentation

**PREDICTIVE ELEMENTS**:
- Forecasting beyond 7 days
- Trend analysis
- Growth projections
- Risk scoring
- Recommendation engines
- Credit depletion forecasting

**DERIVED INSIGHTS**:
- Time to first analysis
- User journey mapping
- Feature adoption rates
- Success metrics
- Business health indicators
- Credit balance efficiency metrics

**These may appear in future phases but MUST NOT be implemented or approximated in Phase 1.**

---

## 4. CORE DEFINITIONS (LOCKED)

### Primary Business Entity
**Workspace** is the primary entity. All metrics track workspace-level activity, not user-level activity. One workspace may have multiple users but represents one business relationship.

### Analysis Definition
An **analysis** is any successfully completed analysis execution tracked in the system, regardless of complexity or business value. Failed analyses, abandoned analyses, and preview operations do NOT count.

### Paid Workspace Definition
A **paid workspace** is any workspace with `subscription_tier` field set to a non-Free value (Starter, Pro, Team, or Enterprise), regardless of payment status, trial period, or account standing.

### Credit Balance Definition (Phase 1)
**Credit Balance (Phase 1)** is the raw numeric value representing a workspace's current credit count as stored in the system, measured at the time of dashboard query execution. This value represents a system state only and carries NO behavioral, financial, or predictive interpretation. Credit balance is treated purely as a filtering criteria and does NOT imply spending patterns, user engagement, financial value, or business intelligence.

---

## 5. DATA DEPENDENCY GATES (STOP CONDITIONS)

### Required Data Sources (MANDATORY)
1. **User Registration Data**: `users` table with `inserted_at` timestamp
2. **Workspace Subscription Data**: `workspaces` table with `subscription_tier` field
3. **Analysis Execution Data**: Trackable analysis events with `workspace_id` and `executed_at` timestamp
4. **Workspace Credit Balance Data**: Reliable, current credit balance source for all workspaces

### Schema Validation Requirements
1. **Analysis Tracking Confirmed**: Mechanism exists to count completed analyses per workspace
2. **Subscription Model Documented**: Package tiers and Free vs Paid distinction clearly defined
3. **Data Freshness Verified**: All required tables updated in real-time or near real-time
4. **Credit Balance Reliability Verified**: Credit balance data source is consistent, current, and accessible

🚨 **IMPLEMENTATION STOP CONDITIONS**

Implementation MUST HALT if ANY of the following conditions exist:
- Analysis tracking mechanism is unclear or unreliable
- Subscription tier definitions are ambiguous
- Required database tables do not exist or lack necessary fields
- Data freshness cannot be guaranteed within 1 hour
- Credit balance data source cannot be retrieved consistently
- Credit balance data is stale, unreliable, or requires complex business logic to calculate
- Any metric calculation requires business logic not documented in this phase

**CREDIT BALANCE EXCLUSION CONDITION**: If workspace credit balance cannot be reliably retrieved for the risk signal metric, that specific metric MUST be excluded from Phase 1 implementation. The remaining 8 metrics may proceed independently.

---

## 6. VALIDATION & COMPLETION CRITERIA

### Evidence Requirements
**Manual Verification**: Each metric must be manually verifiable by running SQL queries against production data. Dashboard numbers must match manual counts within 5% margin.

**Data Integrity**: All counts must be positive integers. Date ranges must be internally consistent. Subscription tier distribution must sum to total workspace count. Credit balance values must be numeric and non-negative.

**Performance Validation**: Dashboard must load all metrics within 3 seconds under normal load conditions.

### Completion Checklist
- [ ] All 9 allowed metrics display accurate counts (or 8 metrics if credit balance excluded)
- [ ] No forbidden metrics appear anywhere in the interface
- [ ] Manual SQL validation completed for all metrics
- [ ] Dashboard loads without errors in production environment
- [ ] Zero business logic assumptions embedded in calculations
- [ ] Credit balance filtering verified against manual queries (if included)

### Invalidation Triggers
Phase 1 metrics become INVALID if:
- Manual counts differ from dashboard by >5%
- Any metric requires explanation or interpretation
- Business stakeholders request "additional context" for numbers
- Metrics cannot be reproduced by independent SQL queries
- Credit balance data source becomes unreliable or stale

---

## 7. COMMON FAILURE MODES (WARNING SECTION)

### Scope Creep Patterns
**"Just a small calculation"**: Teams will attempt to add percentage changes, growth rates, or "simple" ratios. All calculations beyond basic counts are forbidden.

**"Obviously we need context"**: Stakeholders will request trend arrows, color coding, or threshold warnings. All interpretive elements are forbidden.

**"The data is right there"**: Engineers will notice related data and suggest "obvious" additional metrics. Only explicitly allowed metrics may be implemented.

### Financial Inference Traps
**Revenue Approximation**: Teams will attempt to estimate revenue by multiplying workspace counts by package prices. This is forbidden as it ignores discounts, trials, and payment failures.

**MRR Backdoor**: Teams will attempt to calculate "subscription value" or "potential revenue" as MRR proxies. All financial calculations are forbidden.

**Credit Balance Financial Interpretation**: Teams will attempt to convert credit balances to dollar values or analyze spend patterns. Credit balance is a filtering criteria only and MUST NOT be interpreted financially.

### Business Logic Infiltration
**Intelligent Defaults**: Teams will add business rules like "exclude test accounts" or "filter inactive workspaces." Only explicit technical filters (e.g., deleted records) are permitted.

**Smart Groupings**: Teams will attempt to group metrics by "meaningful" categories or time periods. Only the explicitly defined groupings are permitted.

**Credit Balance Thresholds**: Teams will attempt to justify the "> 5" threshold with business logic or suggest "optimizations." The threshold is arbitrary and MUST NOT be adjusted based on business reasoning.

### Data Quality Rationalization
**"We can fix the data"**: Teams will discover data quality issues and attempt to "clean" or "improve" the data for dashboard purposes. Display the data as it exists.

**"Everyone knows X means Y"**: Teams will make unstated assumptions about data relationships. All assumptions must be explicitly documented or the metric excluded.

**"Credit balances mean engagement"**: Teams will attempt to correlate credit balances with user behavior or business value. Credit balance is a filtering criteria only and carries NO behavioral interpretation.

---

## APPENDIX A: Quick Reference

### Allowed Metrics Summary (9 Total)
```
REGISTRATIONS (3 metrics)
├── Today's registrations
├── Yesterday's registrations
└── 7-day registration count

PACKAGES (2 metrics)
├── Package distribution (count by tier)
└── Today's new subscriptions

WORKSPACE USAGE (3 metrics)
├── Daily active workspaces
├── Weekly active workspaces
└── Zero-usage workspaces

RISK SIGNAL (1 metric)
└── Paid workspaces with credit balance > 5 and zero usage (7d)
```

### Forbidden Concepts (Quick Check)
If you're considering adding any of these, STOP:
- Percentages (growth, conversion, retention, churn)
- Revenue (MRR, ARR, ARPU, LTV)
- Predictions (trends, forecasts, risk scores)
- Classifications (heavy/light, active/inactive, at-risk)
- Insights (time to value, user journeys, success metrics)
- Credit analysis (spend patterns, utilization rates, financial value)

---

## APPENDIX B: Pre-Implementation Checklist

Before starting Phase 1 implementation, verify:

### Data Source Validation
- [ ] Run manual SQL query to count today's registrations
- [ ] Verify `workspaces.subscription_tier` field exists and is populated
- [ ] Confirm analysis execution tracking mechanism
- [ ] Verify credit balance data source exists and is reliable
- [ ] Test query performance for all 9 metrics
- [ ] Verify data freshness (max 1 hour lag)

### Schema Documentation
- [ ] Document exact subscription tier values (Free/Starter/Pro/Team/Enterprise)
- [ ] Document what constitutes a "completed analysis"
- [ ] Document credit balance data source and format
- [ ] Document any technical exclusions (deleted records, test accounts)
- [ ] Confirm timezone handling for date-based metrics

### Credit Balance Validation
- [ ] Confirm credit balance values are numeric and current
- [ ] Verify credit balance query performance under load
- [ ] Test credit balance filtering logic (> 5 threshold)
- [ ] Document fallback plan if credit balance source fails

### Stakeholder Alignment
- [ ] Present this Phase 1 Lock document to business stakeholders
- [ ] Get explicit sign-off on metric limitations
- [ ] Confirm understanding that no financial metrics will be shown
- [ ] Confirm understanding that credit balance is filtering only, not analysis
- [ ] Set expectations for Phase 2/3 timeline

### Technical Readiness
- [ ] Database indexes exist for required queries
- [ ] LiveView framework ready for dashboard implementation
- [ ] Admin authentication mechanism in place
- [ ] Performance monitoring configured

---

## APPENDIX C: Version History

### Version 1.1.0 (2026-01-18)
**Change Type**: FILTERING REFINEMENT (scope preserved)

**Changes Made**:
1. Updated "Paid Workspaces with Zero Usage (7d)" metric to "Paid Workspaces with Credit Balance > 5 and Zero Usage (7d)"
2. Added credit balance as additional filtering criteria (subscription_tier AND credit_balance > 5 AND zero_usage)
3. Added "Credit Balance Definition (Phase 1)" to Core Definitions (Section 4)
4. Added "Workspace Credit Balance Data" to Required Data Sources (Section 5)
5. Added credit balance reliability verification to Schema Validation Requirements (Section 5)
6. Added CREDIT BALANCE EXCLUSION CONDITION to Implementation Stop Conditions (Section 5)
7. Added credit balance-specific forbidden concepts to Hard Exclusions (Section 3)
8. Added credit balance validation warnings to Common Failure Modes (Section 7)
9. Added credit balance validation checklist items to Appendix B

**Scope Impact**: NONE - This is a filtering refinement, not a new metric or capability expansion

**Rationale**: Narrowing the risk signal to workspaces with credits available but unused provides more actionable data while maintaining Phase 1's raw count approach

### Version 1.0.0 (2026-01-18)
**Initial Release**: Phase 1 Lock with 9 base metrics

---

**WARNING: This document represents a binding scope contract. Any deviation requires explicit written approval from senior product leadership. Phase 1 success is measured by adherence to these constraints, not by business value delivered.**

**ENFORCEMENT**: Violations of this scope will result in immediate implementation halt and dashboard redesign.

---

**Document Control**
- **Version**: 1.1.0 (Credit Balance Filtering Refinement)
- **Previous Version**: 1.0.0 (Phase 1 Lock)
- **Change Summary**: Added credit balance filtering to risk signal metric; added credit balance core definition and data dependency requirements
- **Author**: Claude Code (Senior Product Architect)
- **Approvers Required**: Product Owner, Engineering Lead, Business Stakeholder
- **Review Cycle**: This document is LOCKED and cannot be modified without full stakeholder review
- **Next Review**: After Phase 1 completion or upon scope change request

**Signature Section** (for approval tracking):
```
Product Owner: _________________ Date: _______
Engineering Lead: _______________ Date: _______
Business Stakeholder: ___________ Date: _______
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
