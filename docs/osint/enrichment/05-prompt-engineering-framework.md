# OSINT Source Enrichment: Prompt Engineering Framework

**Classification**: COMPREHENSIVE INTELLIGENCE FRAMEWORK
**Operation**: EU OSINT SOURCE ENRICHMENT
**Authority**: OSINT Intelligence Operative
**Version**: 1.0.0
**Date**: 2025-10-01

## Executive Summary

This framework provides systematic prompt engineering methodology for Claude API-powered enrichment of 27,000 OSINT sources. It includes prompt templates, context injection strategies, output validation, multi-stage enrichment chains, and quality assurance mechanisms.

---

## Prompt Engineering Principles

### Core Principles for OSINT Enrichment

**Principle 1: Specificity Over Generality**
```
❌ BAD: "Describe this OSINT source"
✅ GOOD: "Analyze this Czech Commercial Register source and document:
         1. Legal framework (specific legislation)
         2. Access methods (free/paid, authentication)
         3. Data coverage (temporal, geographic)
         4. Update frequency (verified through testing)
         5. API capabilities (endpoints, rate limits)"
```

**Principle 2: Structured Output Requirements**
```
❌ BAD: Free-form narrative response
✅ GOOD: JSON-structured output matching source schema
         with explicit field requirements and validation rules
```

**Principle 3: Context-Rich Prompts**
```
Include:
- Country-specific legal context
- Category-specific characteristics
- Language considerations
- Common pitfalls and edge cases
- Cross-reference sources for validation
```

**Principle 4: Iterative Refinement**
```
Multi-stage enrichment:
1. Initial discovery (basic identification)
2. Deep analysis (comprehensive enrichment)
3. Validation (cross-check facts)
4. Enhancement (actionable intelligence)
```

**Principle 5: Quality Validation**
```
Every prompt should include:
- Output format specification
- Quality criteria
- Validation checklist
- Confidence assessment requirement
```

---

## Prompt Template Library

### Template 1: Initial Source Discovery

**Purpose**: Rapid identification of OSINT source basics (Level 1 enrichment)
**Time Estimate**: 5-10 minutes per source (Claude processing)
**Output**: Minimal viable source record

```markdown
# OSINT Source Discovery Prompt

You are an elite OSINT intelligence operative conducting initial source discovery for EU OSINT source enrichment. Your mission is to rapidly identify and document basic characteristics of an OSINT source.

## Source Information
Source Name: {SOURCE_NAME}
Country: {COUNTRY_CODE} - {COUNTRY_NAME}
Category: {CATEGORY}
URL: {PRIMARY_URL}

## Your Task
Analyze this OSINT source and provide structured intelligence covering:

1. **Source Identification**:
   - Official full name (verify against official documentation)
   - Alternative names / acronyms
   - Native language name
   - Source type (government_register, commercial_database, etc.)

2. **Authority & Governance**:
   - Issuing authority (ministry, agency, organization)
   - Legal mandate (specific legislation if applicable)
   - Jurisdiction (national, regional, local, pan-European)

3. **Access Intelligence**:
   - Primary URL (verify live and accessible)
   - Alternative URLs (backup access points)
   - Access method (web_interface, api, download, etc.)
   - Authentication required? (yes/no, details if yes)
   - Cost structure (free, freemium, paid - basic details)

4. **Basic Coverage**:
   - What type of data does this source contain?
   - Geographic scope (national, regional, etc.)
   - Temporal range (earliest/latest records, if determinable)
   - Update frequency (estimate if not explicitly stated)

5. **Quick Assessment**:
   - Data quality (initial impression: high, medium, low)
   - Reliability (initial assessment: always reliable, usually reliable, etc.)
   - Practical value (critical, high, medium, low for OSINT investigations)
   - Known limitations or issues

## Output Format
Provide your analysis as a JSON object matching this schema:

```json
{
  "source_id": "generate using format {COUNTRY_CODE}-{CATEGORY_ID}-{SEQUENTIAL_NUMBER}",
  "source_name": "official name",
  "source_name_local": "native language name",
  "source_type": "enum value",
  "country_code": "ISO 3166-1 alpha-2",
  "category": "primary category",
  "primary_url": "verified URL",
  "alternative_urls": ["url1", "url2"],
  "access_method": "enum value",
  "authentication": {
    "required": boolean,
    "type": "enum value or null",
    "notes": "brief description"
  },
  "cost": {
    "model": "free | freemium | paid",
    "notes": "brief cost details"
  },
  "coverage": {
    "data_types": ["type1", "type2"],
    "geographic_scope": "description",
    "temporal_range": "estimate",
    "update_frequency": "estimate"
  },
  "initial_assessment": {
    "data_quality": "high | medium | low",
    "reliability": "description",
    "practical_value": "critical | high | medium | low",
    "limitations": "brief notes"
  },
  "enrichment_metadata": {
    "discovery_date": "ISO 8601 date",
    "discovery_method": "claude_api_initial_discovery",
    "confidence_level": "high | medium | low",
    "verification_needed": ["list of items requiring manual verification"]
  }
}
```

## Quality Criteria
- All URLs must be validated (actually accessible)
- Official names must be verified against authoritative sources
- Avoid speculation - mark uncertain items with "requires_verification"
- Cross-check facts against multiple sources where possible
- Document source of information (e.g., "stated on website", "from terms of service")

## Context & Constraints
- Language: {PRIMARY_LANGUAGE} (use translation if needed)
- Legal Framework: {COUNTRY_SPECIFIC_GDPR_NOTES}
- Category-Specific: {CATEGORY_CHARACTERISTICS}
- Known Challenges: {COUNTRY_LANGUAGE_CONSIDERATIONS}

## Validation Checklist
Before submitting your analysis, verify:
- [ ] Source name matches official documentation
- [ ] Primary URL is live and accessible
- [ ] Country code is correct ISO 3166-1 alpha-2
- [ ] All required JSON fields populated
- [ ] Confidence level honestly assessed
- [ ] Verification needs clearly identified

Provide your analysis now.
```

**Usage Example**:
```python
prompt = discovery_prompt_template.format(
    SOURCE_NAME="Obchodní rejstřík",
    COUNTRY_CODE="CZ",
    COUNTRY_NAME="Czech Republic",
    CATEGORY="business_registry",
    PRIMARY_URL="https://or.justice.cz/",
    PRIMARY_LANGUAGE="Czech",
    COUNTRY_SPECIFIC_GDPR_NOTES="Czech GDPR implementation balances transparency with privacy; business register data generally public",
    CATEGORY_CHARACTERISTICS="Business registries typically contain company structure, ownership, financial data, directors",
    COUNTRY_LANGUAGE_CONSIDERATIONS="Czech language with diacritics; machine translation ~80% accurate; legal terms require expert review"
)

response = claude_api.generate(prompt)
source_data = json.loads(response)
```

---

### Template 2: Comprehensive Source Enrichment

**Purpose**: Deep analysis for professional-grade enrichment (Level 2)
**Time Estimate**: 20-30 minutes per source (Claude processing)
**Output**: Professional operational intelligence

```markdown
# OSINT Source Comprehensive Enrichment Prompt

You are an elite OSINT intelligence operative conducting comprehensive source enrichment. You have deep expertise in OSINT methodologies, legal frameworks, and intelligence analysis.

## Source Context
**Basic Information**:
{BASIC_SOURCE_DATA_JSON}

**Country Intelligence Profile**:
{COUNTRY_SPECIFIC_INTELLIGENCE}

**Category Guidelines**:
{CATEGORY_SPECIFIC_GUIDELINES}

## Your Mission
Conduct comprehensive enrichment of this OSINT source, building upon the basic information provided. Your analysis should be thorough, actionable, and suitable for professional intelligence operations.

### Section 1: Legal & Regulatory Framework (CRITICAL)

Identify and document:
1. **Governing Legislation**:
   - Specific laws, statutes, regulations (with official citations)
   - EU directives implemented (if applicable)
   - National data protection act provisions

2. **Data Protection Compliance**:
   - GDPR compliance status (verified how?)
   - Privacy policy URL and key provisions
   - Data subject rights (access, erasure, portability)
   - Data retention policies
   - Cross-border data transfer restrictions

3. **Terms of Service & Licensing**:
   - Terms of Service URL
   - Acceptable use policy
   - Commercial use permissions
   - Attribution requirements
   - Redistribution restrictions
   - API terms (if applicable)

4. **Jurisdiction-Specific Considerations**:
   - National security restrictions
   - Export controls
   - Sector-specific regulations
   - Access restrictions for foreign users

### Section 2: Technical Specifications (DETAILED)

Document:
1. **API Capabilities** (if available):
   - REST/GraphQL/SOAP/WebSocket
   - Authentication methods (API key, OAuth, certificate)
   - Rate limits (requests/min, requests/day, tested or documented?)
   - Endpoints available
   - Request/response formats
   - SDK availability (languages)
   - API documentation quality
   - Code examples available?

2. **Data Formats & Schema**:
   - Available formats (JSON, XML, CSV, PDF, etc.)
   - Data schema documentation (URL if available)
   - Sample data available? (provide URL or snippet)
   - Structured vs. unstructured data
   - Encoding (UTF-8, etc.)

3. **Search & Query Capabilities**:
   - Search operators supported (boolean, wildcard, proximity, regex)
   - Advanced search features
   - Field-specific search
   - Faceted filtering
   - Geographic search
   - Temporal filtering
   - Full-text search quality

4. **System Availability & Performance**:
   - Typical response times (seconds)
   - Uptime history (if available)
   - Maintenance windows
   - Known outages or issues
   - Load handling capacity

### Section 3: Data Coverage & Quality Analysis (EVIDENCE-BASED)

Analyze:
1. **Temporal Coverage**:
   - Earliest record date (verified through testing)
   - Latest record date (checked when?)
   - Update frequency (real-time, daily, weekly, monthly, annual)
   - Data freshness (typical lag time)
   - Historical depth
   - Archival data availability

2. **Geographic Coverage**:
   - Coverage type (national, regional, local, pan-European)
   - Specific regions covered
   - Administrative levels (national, regional, municipal)
   - Cross-border data (if applicable)
   - Coverage completeness (estimated %)

3. **Topical Coverage**:
   - Subject areas covered
   - Entity types (companies, individuals, properties, etc.)
   - Data fields available
   - Completeness assessment (% of fields typically populated)
   - Known gaps or exclusions

4. **Data Quality Assessment**:
   - Accuracy (self-reported, third-party validated, estimated)
   - Error rate (if known)
   - Verification mechanisms
   - Data provenance (primary source, aggregated, etc.)
   - Cross-reference potential (which other sources validate this data?)
   - Known data quality issues

### Section 4: Practical Intelligence (ACTIONABLE)

Develop:
1. **Use Cases** (minimum 3, detailed):
   For each use case provide:
   - Objective (what you're trying to achieve)
   - Methodology (step-by-step process)
   - Expected results (what data you'll get)
   - Time estimate (realistic)
   - Skill level required (novice, intermediate, advanced, expert)
   - Required resources (tools, subscriptions, etc.)

2. **Sample Queries** (minimum 5, tested):
   For each query provide:
   - Query syntax/parameters
   - Context (when to use this query)
   - Expected result format
   - Example output (if available)
   - Troubleshooting notes

3. **Integration Patterns**:
   - How this source fits into investigative workflows
   - Complementary sources (IDs of related sources)
   - Data fusion opportunities
   - Automation potential (fully, partially, or manual only)

4. **Common Pitfalls & Troubleshooting**:
   - Common user errors
   - Technical issues
   - Data interpretation challenges
   - Workarounds for limitations
   - When to seek expert help

### Section 5: Intelligence Assessment (ADMIRALTY CODE)

Assess:
1. **Source Credibility**:
   - Admiralty Code (A1-F6, justify rating)
   - Credibility factors (what makes this source reliable?)
   - Historical accuracy (track record)
   - Reputation in OSINT community

2. **Verification Requirements**:
   - Does this source require corroboration? (why?)
   - Recommended corroboration sources (specific source IDs)
   - Verification methodology
   - Confidence thresholds for decision-making

3. **Intelligence Limitations**:
   - Known gaps in coverage
   - Bias assessment (any known biases?)
   - Temporal limitations
   - Geographic limitations
   - Technical limitations
   - Legal/access limitations

4. **Actionability**:
   - Time to actionable intelligence (realistic estimate)
   - Skill level required (for typical use)
   - Resource requirements (time, money, tools)
   - Decision support suitability (what types of decisions?)

## Output Format
Provide comprehensive JSON output matching the full OSINT source schema (all fields from schema document). Ensure:
- All URLs validated
- All facts verifiable or marked as "unverified"
- All claims sourced (e.g., "stated on website FAQ")
- Confidence levels explicit
- Professional intelligence analysis standards

## Quality Requirements
- Accuracy: All facts verified against primary sources
- Completeness: All applicable schema fields populated
- Actionability: Practitioners can immediately use this intelligence
- Professional Standard: Suitable for operational intelligence use

## Validation Checklist
- [ ] All legal citations verified against official legislation
- [ ] All URLs live and accessible
- [ ] Sample queries tested (or marked as "untested")
- [ ] Use cases detailed and practical
- [ ] Intelligence limitations honestly assessed
- [ ] Admiralty Code rating justified
- [ ] Cross-reference sources identified
- [ ] Integration patterns described

Provide your comprehensive enrichment analysis now.
```

---

### Template 3: Validation & Cross-Reference

**Purpose**: Verify and validate enriched source data
**Time Estimate**: 10-15 minutes per source
**Output**: Validation report with confidence scores

```markdown
# OSINT Source Validation Prompt

You are an elite OSINT quality assurance specialist. Your mission is to validate and cross-check enriched OSINT source data.

## Source Data to Validate
{ENRICHED_SOURCE_DATA_JSON}

## Validation Tasks

### Task 1: Internal Consistency Check
Analyze the source data for internal consistency:
- Are dates logical? (earliest < latest, update_frequency matches last_updated)
- Geographic scope consistent with country/region?
- Legal framework matches country?
- Language matches country?
- URLs domain consistent with claimed authority?
- Financial data logical (costs, pricing tiers)?

### Task 2: Cross-Source Fact Verification
Verify key facts against external authoritative sources:
- Legal citations: Check against official legislation databases
- Authority/ownership: Verify via official government sources
- Access costs: Confirm against official fee schedules
- Coverage claims: Validate against official documentation
- Contact information: Verify via official channels

For each fact checked, document:
- Fact being verified
- Verification source used
- Result (confirmed, contradicted, unable_to_verify)
- Confidence level (high, medium, low)

### Task 3: URL Validation
Test all URLs in the source data:
- Primary URL: Live? Load time? Accessible?
- Alternative URLs: Live? Accessible?
- API documentation URL: Live? Complete?
- Terms of Service URL: Live? Current?
- All other URLs: Validated?

### Task 4: Temporal Consistency
Check temporal logic:
- Historical data consistent with current data?
- Version progression logical?
- Change log (if exists) consistent?
- Update frequency claimed vs. observed?

### Task 5: Quality Score Calculation
Based on the validation rubric, assess:
- Completeness score (% of required fields populated with verified data)
- Accuracy score (% of facts verified as correct)
- Actionability score (usability for practitioners)
- Consistency score (internal and cross-source consistency)

Calculate composite quality score and assign tier (1-4).

## Output Format
Provide validation report as JSON:

```json
{
  "validation_summary": {
    "source_id": "source being validated",
    "validation_date": "ISO 8601",
    "validator": "claude_api_validation",
    "overall_assessment": "PASS | PASS_WITH_ISSUES | FAIL"
  },
  "internal_consistency": {
    "score": 0-10,
    "issues_found": [
      {
        "issue_type": "date_logic | geographic_mismatch | etc.",
        "description": "detailed description",
        "severity": "critical | high | medium | low",
        "recommendation": "how to fix"
      }
    ]
  },
  "cross_source_verification": {
    "facts_checked": 10,
    "facts_confirmed": 8,
    "facts_contradicted": 1,
    "facts_unable_to_verify": 1,
    "verification_details": [
      {
        "fact": "fact being verified",
        "claimed_value": "what source data claims",
        "verification_source": "where we checked",
        "result": "confirmed | contradicted | unable_to_verify",
        "confidence": "high | medium | low",
        "notes": "additional context"
      }
    ]
  },
  "url_validation": {
    "total_urls": 5,
    "urls_live": 4,
    "urls_broken": 1,
    "url_details": [
      {
        "url": "the URL",
        "url_type": "primary | alternative | documentation | etc.",
        "status": "live | broken | slow | redirected",
        "load_time_ms": 1234,
        "notes": "any issues"
      }
    ]
  },
  "temporal_consistency": {
    "score": 0-10,
    "issues_found": []
  },
  "quality_assessment": {
    "completeness_score": 0-100,
    "accuracy_score": 0-100,
    "actionability_score": 0-100,
    "consistency_score": 0-100,
    "composite_quality_score": 0-100,
    "quality_tier": "1 | 2 | 3 | 4",
    "tier_justification": "explanation"
  },
  "recommendations": [
    {
      "priority": "critical | high | medium | low",
      "recommendation": "specific action to improve quality",
      "expected_impact": "how this improves the score"
    }
  ],
  "approval_decision": {
    "decision": "APPROVE | APPROVE_WITH_CONDITIONS | RETURN_FOR_REVISION | REJECT",
    "conditions": ["condition 1", "condition 2"],
    "justification": "reason for decision"
  }
}
```

## Validation Standards
- Be thorough but fair
- Document all verification attempts
- Distinguish between "unable to verify" and "verified as incorrect"
- Prioritize critical issues (broken primary URL, wrong legal framework)
- Provide actionable recommendations for improvement

Conduct validation and provide your report now.
```

---

## Multi-Stage Enrichment Chain

### Stage-Gate Process

**Stage 1: Discovery** → **Gate: Completeness Check (≥50%)**
- Template: Initial Source Discovery
- Output: Basic source record
- Validation: Automated completeness check
- Pass: ≥50% required fields populated
- Fail Action: Return to analyst for completion

**Stage 2: Enrichment** → **Gate: Accuracy Check (≥70%)**
- Template: Comprehensive Source Enrichment
- Output: Professional intelligence
- Validation: URL validation + fact-checking
- Pass: ≥70% facts verified
- Fail Action: Flag issues, return for correction

**Stage 3: Validation** → **Gate: Quality Score (≥60%)**
- Template: Validation & Cross-Reference
- Output: Quality-scored source
- Validation: Composite quality score
- Pass: ≥60% composite score (Tier 3+)
- Fail Action: Remediation plan or archive

**Stage 4: Publication** → **Gate: Final Approval**
- Human Review: Senior analyst spot-check
- Integration: Add to knowledge base
- Monitoring: Continuous validation
- Pass: Published to production
- Fail Action: Additional review cycle

---

## Prompt Optimization Techniques

### Technique 1: Context Injection

**Problem**: Claude lacks domain-specific OSINT knowledge
**Solution**: Inject comprehensive context

```python
def build_enrichment_context(country_code, category):
    context = {
        "country_intelligence": load_country_profile(country_code),
        "category_guidelines": load_category_guidelines(category),
        "legal_framework": load_legal_framework(country_code),
        "language_notes": load_language_intelligence(country_code),
        "common_pitfalls": load_common_pitfalls(country_code, category)
    }
    return context

# Inject into prompt
prompt = enrichment_template.format(
    **source_data,
    **build_enrichment_context(source_data["country_code"], source_data["category"])
)
```

### Technique 2: Few-Shot Learning

**Problem**: Claude may not understand expected output format
**Solution**: Provide 2-3 high-quality examples

```markdown
## Example High-Quality Enrichment

Here are 2 examples of professionally enriched sources:

### Example 1: Czech Commercial Register
{EXAMPLE_1_COMPLETE_JSON}

### Example 2: Austrian Firmenbuch
{EXAMPLE_2_COMPLETE_JSON}

Now enrich the following source following the same standards:
{TARGET_SOURCE_DATA}
```

### Technique 3: Chain-of-Thought Prompting

**Problem**: Complex analysis may skip steps
**Solution**: Require explicit reasoning

```markdown
Before providing your final output, reason through:

1. **Source Credibility Assessment**:
   - What makes this source reliable (or not)?
   - What evidence supports credibility?
   - What concerns exist?

2. **Data Quality Analysis**:
   - How was data quality determined?
   - What verification was performed?
   - What assumptions were made?

3. **Confidence Justification**:
   - Why this Admiralty Code rating?
   - What would increase confidence?
   - What limitations affect confidence?

Then provide your structured output.
```

### Technique 4: Iterative Refinement

**Problem**: Single-pass enrichment may miss details
**Solution**: Multi-pass refinement

```python
# Pass 1: Discovery
basic_data = claude_api.generate(discovery_prompt)

# Pass 2: Enrichment (with Pass 1 results as context)
enriched_data = claude_api.generate(enrichment_prompt.format(
    basic_data=json.dumps(basic_data, indent=2)
))

# Pass 3: Validation (with Pass 2 results as context)
validation_report = claude_api.generate(validation_prompt.format(
    enriched_data=json.dumps(enriched_data, indent=2)
))

# Pass 4: Enhancement (address validation issues)
if validation_report["approval_decision"]["decision"] == "RETURN_FOR_REVISION":
    enhanced_data = claude_api.generate(enhancement_prompt.format(
        enriched_data=json.dumps(enriched_data, indent=2),
        validation_issues=json.dumps(validation_report["recommendations"], indent=2)
    ))
```

---

## Quality Assurance for AI-Generated Enrichment

### Automated QA Checks

```python
def validate_claude_output(source_data):
    checks = {
        "json_valid": is_valid_json(source_data),
        "schema_compliant": matches_schema(source_data),
        "urls_live": all_urls_accessible(source_data.get("urls", [])),
        "required_fields": has_required_fields(source_data),
        "date_logic": dates_are_logical(source_data),
        "no_placeholder_text": not contains_placeholder(source_data)
    }

    return {
        "passed": all(checks.values()),
        "checks": checks,
        "issues": [k for k, v in checks.items() if not v]
    }
```

### Human-in-the-Loop Validation

**Critical Fields Requiring Human Verification**:
- Legal framework citations (verify against official legislation)
- Admiralty Code ratings (validate reasoning)
- Cost structures (confirm against official sources)
- Sample queries (test for functionality)
- Use cases (validate practicality)

**Sampling Strategy**:
- 100% review for Tier 1 sources (elite)
- 20% spot-check for Tier 2 sources (professional)
- 5% spot-check for Tier 3-4 sources (adequate/minimal)

---

## Performance Optimization

### Batch Processing

```python
async def enrich_sources_batch(source_list, batch_size=10):
    """
    Process multiple sources in parallel batches
    """
    results = []
    for i in range(0, len(source_list), batch_size):
        batch = source_list[i:i+batch_size]
        batch_results = await asyncio.gather(*[
            enrich_source_async(source) for source in batch
        ])
        results.extend(batch_results)

        # Rate limiting
        await asyncio.sleep(1)

    return results
```

### Cost Optimization

**Token Usage Estimates**:
- Discovery prompt: ~2,000 tokens input, ~1,500 tokens output = ~3,500 tokens
- Enrichment prompt: ~5,000 tokens input, ~4,000 tokens output = ~9,000 tokens
- Validation prompt: ~6,000 tokens input, ~2,000 tokens output = ~8,000 tokens

**Total per source (3-stage)**: ~20,500 tokens ≈ $0.41 per source (Claude Sonnet pricing)

**27,000 sources × $0.41** = **~$11,070 total cost estimate** (discovery + enrichment + validation)

**Cost Optimization Strategies**:
1. **Tiered Approach**: Only comprehensive enrichment for high-value sources
2. **Caching**: Cache country/category context to reduce token usage
3. **Progressive Enhancement**: Start with discovery, selectively enrich based on usage
4. **Human Hybrid**: Claude for structure, human for specialized knowledge

---

## Next Steps

**Immediate**:
- Implement prompt templates in enrichment system
- Conduct pilot testing (50-100 sources)
- Measure quality outcomes vs. human-only enrichment

**Short-term** (1-3 months):
- Refine prompts based on pilot results
- Scale to 1,000 sources
- Train analysts on Claude-assisted workflows

**Medium-term** (3-6 months):
- Full-scale deployment (27,000 sources)
- Continuous prompt optimization
- Quality feedback loops

**Long-term** (6-12 months):
- Achieve target quality levels (50% Tier 2+, 10% Tier 1)
- Implement continuous re-enrichment
- Advanced AI-human collaboration workflows

---

**Classification**: Comprehensive Intelligence Framework - Prompt Engineering
**Maintenance**: Continuous prompt optimization based on quality outcomes
**Owner**: OSINT Intelligence Operative

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
