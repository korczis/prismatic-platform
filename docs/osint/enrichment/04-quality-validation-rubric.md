# OSINT Source Quality Validation Rubric

**Classification**: COMPREHENSIVE INTELLIGENCE FRAMEWORK
**Operation**: EU OSINT SOURCE ENRICHMENT
**Authority**: OSINT Intelligence Operative
**Version**: 1.0.0
**Date**: 2025-10-01

## Executive Summary

This rubric provides systematic criteria for assessing the quality, completeness, accuracy, and actionability of enriched OSINT sources. It enables consistent quality assurance across 27,000 sources and multiple analysts.

---

## Quality Assessment Framework

### Four-Dimensional Quality Model

```
Quality Score = (Completeness × 0.30) + (Accuracy × 0.35) +
                (Actionability × 0.25) + (Consistency × 0.10)
```

**Dimension Weights Rationale**:
- **Accuracy (35%)**: Most critical - inaccurate intelligence is dangerous
- **Completeness (30%)**: Comprehensive data enables better decisions
- **Actionability (25%)**: Intelligence must be usable by practitioners
- **Consistency (10%)**: Cross-source validation increases confidence

**Quality Tiers**:
- **Tier 1 (Elite)**: Score ≥90% - Comprehensive, highly reliable
- **Tier 2 (Professional)**: Score 75-89% - Solid operational intelligence
- **Tier 3 (Adequate)**: Score 60-74% - Usable with verification
- **Tier 4 (Minimal)**: Score <60% - Requires significant enhancement

---

## Dimension 1: Completeness Assessment

### Core Fields Completeness (Weight: 40% of Completeness Score)

**Level 1 Identification Fields** (Required - all must be present)

| Field | Scoring Criteria | Weight | Points |
|-------|------------------|--------|--------|
| source_id | Unique, properly formatted ID | 10% | 0/5/10 |
| source_name | Official name (verified) | 10% | 0/5/10 |
| source_name_local | Native language name | 5% | 0/3/5 |
| country_code | ISO 3166-1 alpha-2 | 10% | 0/5/10 |
| category | Primary OSINT category | 10% | 0/5/10 |
| primary_url | Live, validated URL | 10% | 0/5/10 |

**Scoring**:
- 0 points: Field missing or invalid
- Half points: Field present but unverified/incomplete
- Full points: Field present, verified, properly formatted

**Level 1 Minimum Threshold**: 80% of Level 1 fields must score full points

---

**Level 2 Access Intelligence** (Professional Standard)

| Field Group | Fields | Scoring | Weight |
|-------------|--------|---------|--------|
| **Access Methods** | primary_url, alternative_urls, access_method | 5 points: All present and verified<br>3 points: Primary only<br>0 points: Missing/broken | 15% |
| **Authentication** | authentication.required, authentication.type, authentication.process | 5 points: Complete authentication guide<br>3 points: Basic info only<br>0 points: Missing | 15% |
| **Rate Limits** | requests_per_minute, requests_per_day, throttling_mechanisms | 5 points: Documented and tested<br>3 points: Documented only<br>0 points: Unknown | 10% |
| **Cost Model** | cost_structure, pricing_tiers | 5 points: Detailed pricing<br>3 points: Basic cost info<br>0 points: Unknown | 10% |
| **API Documentation** | api_capabilities, api_documentation_url, sdk_available | 5 points: Full API docs + testing<br>3 points: Docs only<br>0 points: No API or undocumented | 10% |

**Level 2 Minimum Threshold**: 70% of Level 2 fields must score ≥3 points

---

**Level 3 Data Coverage** (Comprehensive Standard)

| Field Group | Fields | Scoring | Weight |
|-------------|--------|---------|--------|
| **Temporal Coverage** | earliest_record, latest_record, update_frequency, historical_depth | 10 points: All verified through testing<br>6 points: Documentation only<br>0 points: Unknown | 20% |
| **Geographic Scope** | coverage_type, specific_regions, administrative_levels | 10 points: Precisely mapped<br>6 points: General description<br>0 points: Unclear | 15% |
| **Topical Scope** | subject_areas, data_types, completeness_percentage, known_gaps | 10 points: Detailed with gap analysis<br>6 points: Basic description<br>0 points: Undefined | 15% |

**Level 3 Minimum Threshold**: 60% of Level 3 fields must score ≥6 points

---

### Completeness Scoring Formula

```
Completeness Score = (Level1_Score × 0.40) + (Level2_Score × 0.35) + (Level3_Score × 0.25)

Where:
Level1_Score = (Σ Level1_Points / Level1_Max_Points) × 100
Level2_Score = (Σ Level2_Points / Level2_Max_Points) × 100
Level3_Score = (Σ Level3_Points / Level3_Max_Points) × 100
```

**Example Calculation**:
```
Level 1: 50/60 points = 83.3%
Level 2: 30/55 points = 54.5%
Level 3: 25/50 points = 50.0%

Completeness = (83.3 × 0.40) + (54.5 × 0.35) + (50.0 × 0.25)
             = 33.32 + 19.08 + 12.50
             = 64.9%
```
**Assessment**: Tier 3 (Adequate) - Professional enrichment needed

---

## Dimension 2: Accuracy Assessment

### Verification Methods (Weight: 50% of Accuracy Score)

**Method 1: URL Validation**
```
Test: Automated link checking
Frequency: Daily (automated), Weekly (manual spot check)

Scoring:
10 points: All URLs live, load within 5 seconds
7 points: All URLs live, some slow loading (5-15 sec)
4 points: 1-2 broken links, majority functional
0 points: Primary URL broken or >3 broken links

Critical: Primary URL must be functional (auto-fail if broken)
```

**Method 2: Data Format Verification**
```
Test: Download sample data, verify format matches documentation
Frequency: Monthly

Scoring:
10 points: Format exactly as documented, parseable
7 points: Minor variations, still parseable
4 points: Significant discrepancies, manual handling required
0 points: Format completely different or unparseable

Evidence Required: Sample data file + parsing script
```

**Method 3: Query Pattern Validation**
```
Test: Execute documented sample queries, verify results
Frequency: Quarterly

Scoring:
10 points: All sample queries return expected results
7 points: 80-90% of queries work as documented
4 points: 60-79% of queries work
0 points: <60% query success rate

Evidence Required: Query log with screenshots
```

**Method 4: Cross-Source Fact Checking**
```
Test: Verify key facts against multiple independent sources
Frequency: During enrichment, annually thereafter

Checklist:
[ ] Legal framework citations verified against official legislation
[ ] Access costs verified against official fee schedules
[ ] Update frequency verified through date stamping
[ ] Coverage claims verified through sample testing
[ ] Authority/ownership verified through official channels

Scoring:
10 points: All facts verified (5/5 checks pass)
8 points: 4/5 checks pass
6 points: 3/5 checks pass
0 points: <3/5 checks pass
```

**Method 5: Technical Specifications Testing**
```
Test: API testing, rate limit verification, authentication testing
Frequency: Quarterly (or after source system changes)

Scoring:
10 points: All technical specs verified through testing
7 points: Partial testing, documentation trusted for rest
4 points: Documentation only, no testing conducted
0 points: Technical specs unknown or undocumented

Evidence Required: API test logs, rate limit test results
```

### Accuracy Scoring Formula

```
Accuracy Score = (URL_Valid × 0.25) + (Format_Valid × 0.20) +
                 (Queries_Valid × 0.25) + (Facts_Valid × 0.20) +
                 (Tech_Valid × 0.10)
```

**Quality Thresholds**:
- **Tier 1 (Elite)**: Accuracy ≥95% - All verification methods pass
- **Tier 2 (Professional)**: Accuracy 85-94% - Minor issues, core data accurate
- **Tier 3 (Adequate)**: Accuracy 70-84% - Usable with verification
- **Tier 4 (Failing)**: Accuracy <70% - Requires major correction

**Auto-Fail Conditions** (regardless of other scores):
- Primary URL broken for >7 days
- Critical factual errors (e.g., wrong legal authority)
- Data format completely unusable
- Sample queries fail >50%

---

## Dimension 3: Actionability Assessment

### Practitioner Usability (Weight: 60% of Actionability Score)

**Criterion 1: Use Case Documentation**
```
Requirements:
- Minimum 3 practical use cases
- Each use case includes:
  * Clear objective
  * Step-by-step methodology
  * Expected results
  * Time estimate
  * Skill level required

Scoring:
10 points: 5+ detailed use cases with all elements
7 points: 3-4 use cases with most elements
4 points: 1-2 use cases or incomplete
0 points: No use cases documented

Weight: 25% of Actionability
```

**Criterion 2: Sample Queries**
```
Requirements:
- Minimum 5 tested sample queries
- Each query includes:
  * Query syntax/parameters
  * Context (when to use)
  * Expected result format
  * Screenshot or example output
  * Troubleshooting notes

Scoring:
10 points: 10+ tested queries with all elements
7 points: 5-9 queries with most elements
4 points: 1-4 queries or incomplete
0 points: No sample queries

Weight: 25% of Actionability
```

**Criterion 3: Integration Patterns**
```
Requirements:
- Documented integration workflows
- Complementary source identification
- Data fusion opportunities
- Automation potential assessment

Scoring:
10 points: Comprehensive integration guide
7 points: Basic integration patterns
4 points: Minimal integration notes
0 points: No integration guidance

Weight: 20% of Actionability
```

**Criterion 4: Troubleshooting Guide**
```
Requirements:
- Common issues documented
- Resolution steps for each issue
- Contact information for support
- Workarounds for known limitations

Scoring:
10 points: Comprehensive troubleshooting guide
7 points: Common issues covered
4 points: Minimal troubleshooting info
0 points: No troubleshooting guidance

Weight: 15% of Actionability
```

**Criterion 5: Time Estimates**
```
Requirements:
- Realistic time estimates for common tasks
- Skill level requirements identified
- Resource requirements documented

Scoring:
10 points: Detailed time/resource estimates
7 points: Basic estimates provided
4 points: Vague estimates
0 points: No estimates

Weight: 15% of Actionability
```

### Actionability Scoring Formula

```
Actionability = (UseCases × 0.25) + (SampleQueries × 0.25) +
                (Integration × 0.20) + (Troubleshooting × 0.15) +
                (TimeEstimates × 0.15)
```

**Time-to-Actionable-Intelligence Targets**:
- **Tier 1**: <15 minutes for basic query (following documented procedure)
- **Tier 2**: <30 minutes for basic query
- **Tier 3**: <60 minutes for basic query
- **Tier 4**: >60 minutes or requires external expertise

---

## Dimension 4: Consistency Assessment

### Cross-Source Validation (Weight: 100% of Consistency Score)

**Validation Level 1: Internal Consistency**
```
Check: Data within the source consistent with itself
Tests:
[ ] Dates logical (earliest < latest, update frequency matches last_updated)
[ ] Geographic scope consistent with country/region fields
[ ] Legal framework matches country
[ ] Language matches country
[ ] URLs domain matches claimed authority

Scoring:
10 points: No internal inconsistencies
7 points: 1-2 minor inconsistencies (e.g., date format variations)
4 points: 3-5 inconsistencies
0 points: Major internal inconsistencies

Weight: 30% of Consistency
```

**Validation Level 2: Cross-Source Consistency**
```
Check: Data consistent with other authoritative sources
Tests:
[ ] Legal citations match official legislation databases
[ ] Authority/ownership verified via official channels
[ ] Access costs match official fee schedules
[ ] Coverage claims consistent with official documentation
[ ] Contact information matches official sources

Scoring:
10 points: Perfect cross-source consistency
7 points: Minor discrepancies, overall consistent
4 points: Some conflicts requiring investigation
0 points: Major conflicts with authoritative sources

Weight: 40% of Consistency
```

**Validation Level 3: Temporal Consistency**
```
Check: Historical data consistency, change tracking
Tests:
[ ] Change log maintained (if source has been updated)
[ ] Historical data consistent with current data
[ ] Version numbers logical progression
[ ] Update frequency matches claimed schedule

Scoring:
10 points: Perfect temporal consistency, complete change log
7 points: Minor gaps in history, generally consistent
4 points: Significant historical gaps
0 points: Temporal inconsistencies or no change tracking

Weight: 30% of Consistency
```

### Consistency Scoring Formula

```
Consistency = (Internal × 0.30) + (CrossSource × 0.40) + (Temporal × 0.30)
```

---

## Composite Quality Score

### Overall Quality Calculation

```
Quality Score = (Completeness × 0.30) + (Accuracy × 0.35) +
                (Actionability × 0.25) + (Consistency × 0.10)
```

### Quality Tier Classification

| Tier | Score Range | Classification | Description | Target % of Sources |
|------|-------------|----------------|-------------|---------------------|
| **Tier 1** | 90-100% | Elite | Comprehensive, highly reliable, immediately actionable | 10% (2,700 sources) |
| **Tier 2** | 75-89% | Professional | Solid operational intelligence, minor gaps | 40% (10,800 sources) |
| **Tier 3** | 60-74% | Adequate | Usable with verification, needs enrichment | 35% (9,450 sources) |
| **Tier 4** | <60% | Minimal | Requires significant enhancement or deprecation | 15% (4,050 sources) |

### Quality Improvement Pathways

**Tier 4 → Tier 3** (Minimal to Adequate):
- Focus: Completeness (fill missing Level 1 fields)
- Effort: 1-2 hours per source
- Priority: High-value sources first

**Tier 3 → Tier 2** (Adequate to Professional):
- Focus: Accuracy + Actionability (verify data, add use cases)
- Effort: 2-4 hours per source
- Priority: Frequently-used sources

**Tier 2 → Tier 1** (Professional to Elite):
- Focus: Comprehensive enrichment (all dimensions optimized)
- Effort: 5-8 hours per source
- Priority: Strategic sources only

---

## Quality Assurance Workflow

### Stage 1: Initial Enrichment
```
Analyst: Complete enrichment template
Output: Enriched source (draft)
Time: 30 min (Tier 4) to 8 hours (Tier 1)
Quality Check: Automated completeness check (must pass 60% threshold)
```

### Stage 2: Automated Validation
```
System: Run automated validation suite
Tests:
- URL validation (all links)
- Format validation (JSON schema)
- Internal consistency checks
- Completeness calculation

Output: Validation report with auto-generated score
Pass Criteria: No auto-fail conditions, completeness ≥50%
```

### Stage 3: Peer Review
```
Reviewer: Second analyst
Tasks:
- Manual fact-checking (spot checks)
- Query validation (test sample queries)
- Cross-source validation
- Actionability assessment

Output: Peer review report with recommendations
Pass Criteria: Accuracy ≥70%, actionability ≥60%
```

### Stage 4: Quality Scoring
```
System: Calculate composite quality score
Output: Final quality score + tier classification
Decision:
- Tier 1-2: Approve for publication
- Tier 3: Approve with improvement plan
- Tier 4: Return for enhancement or archive
```

### Stage 5: Publication & Monitoring
```
System: Publish to knowledge base
Monitoring:
- Daily: Automated URL checks
- Weekly: Update frequency verification
- Monthly: Sample query validation
- Quarterly: Comprehensive re-validation
- Annual: Full quality re-assessment
```

---

## Quality Metrics Dashboard

### Key Performance Indicators (KPIs)

**Enrichment Productivity**:
- Sources enriched per analyst per day
- Average time per enrichment (by tier)
- Enrichment backlog size
- Enrichment velocity (sources/week)

**Quality Metrics**:
- Average quality score (overall)
- Quality score distribution (by tier)
- Quality improvement rate (tier transitions)
- Auto-fail rate (sources failing validation)

**Operational Metrics**:
- URL uptime percentage (target: >99%)
- Query success rate (target: >90%)
- Source update currency (% updated within last 12 months)
- User satisfaction score (from practitioner feedback)

**Coverage Metrics**:
- % of 27,000 sources enriched (by tier)
- % of sources at Tier 2+ (target: 50% = 13,500 sources)
- % of sources at Tier 1 (target: 10% = 2,700 sources)
- Geographic coverage (sources per country)
- Category coverage (sources per category)

---

## Next Steps

**Immediate**:
- Implement automated validation scripts
- Train analyst team on rubric usage
- Begin systematic quality assessment of existing sources

**Short-term** (1-3 months):
- Complete quality baseline assessment (sample 500 sources)
- Establish quality improvement workflows
- Develop analyst performance metrics

**Medium-term** (3-6 months):
- Achieve 50% of sources at Tier 2+ (13,500 sources)
- Implement continuous monitoring systems
- Establish quality feedback loops

**Long-term** (6-12 months):
- Achieve 80% of sources at Tier 2+ (21,600 sources)
- Achieve 10% of sources at Tier 1 (2,700 sources)
- Implement machine learning for quality prediction

---

**Classification**: Comprehensive Intelligence Framework - Quality Validation
**Maintenance**: Quarterly rubric review, annual comprehensive update
**Owner**: OSINT Intelligence Operative

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
