# OSINT Source Template Schema

**Classification**: COMPREHENSIVE INTELLIGENCE FRAMEWORK
**Operation**: EU OSINT SOURCE ENRICHMENT
**Authority**: OSINT Intelligence Operative
**Version**: 1.0.0
**Date**: 2025-10-01

## Executive Summary

This document defines the comprehensive metadata structure for enriching 27,000 OSINT sources across 27 EU countries. The schema ensures consistent, high-quality intelligence documentation that practitioners can immediately operationalize.

## Core Schema Structure

### Level 1: Source Identification

```json
{
  "source_id": "string (unique, format: {COUNTRY_CODE}-{CATEGORY_ID}-{SUBCATEGORY_ID}-{APPLICATION_ID})",
  "source_name": "string (official designation)",
  "source_name_local": "string (native language)",
  "source_type": "enum [government, commercial, open_source, academic, hybrid]",
  "classification_tier": "enum [tier_1, tier_2, tier_3, tier_4]",
  "country_code": "string (ISO 3166-1 alpha-2)",
  "country_name": "string",
  "category": "string (primary OSINT category)",
  "subcategories": "array<string> (related classifications)"
}
```

**Enrichment Criteria**:
- Source ID must be globally unique and follow hierarchical structure
- Official names verified against government registries or corporate filings
- Local language names critical for search optimization
- Classification tier based on reliability, accessibility, and data quality

### Level 2: Access Intelligence

```json
{
  "primary_url": "string (main access point)",
  "alternative_urls": "array<string> (backup access, mirrors)",
  "access_method": "enum [web_interface, api, download, scraping, request]",
  "authentication": {
    "required": "boolean",
    "type": "enum [none, registration, api_key, oauth, certificate, paid_subscription]",
    "registration_process": "string (step-by-step guide)",
    "api_documentation_url": "string",
    "cost_model": "object {free, freemium, paid, enterprise}"
  },
  "rate_limits": {
    "requests_per_minute": "integer",
    "requests_per_day": "integer",
    "data_export_limits": "string",
    "throttling_mechanisms": "array<string>"
  },
  "availability": {
    "uptime_percentage": "float",
    "maintenance_schedule": "string",
    "historical_reliability": "enum [excellent, good, fair, poor]"
  }
}
```

**Enrichment Criteria**:
- All URLs must be validated and live-tested
- Authentication procedures documented with screenshots where possible
- Rate limits derived from official documentation + practical testing
- Availability metrics from historical monitoring data

### Level 3: Technical Specifications

```json
{
  "api_capabilities": {
    "rest_api": "boolean",
    "graphql": "boolean",
    "soap": "boolean",
    "websocket": "boolean",
    "bulk_export": "boolean",
    "real_time_updates": "boolean",
    "webhooks": "boolean",
    "api_version": "string",
    "sdk_available": "array<string> (languages)",
    "swagger_openapi_spec": "string (URL)"
  },
  "data_formats": {
    "supported_formats": "array<enum> [json, xml, csv, excel, pdf, html, rdf, sparql]",
    "structured_data": "boolean",
    "data_schema_available": "boolean",
    "schema_url": "string",
    "sample_data_url": "string"
  },
  "query_capabilities": {
    "search_operators": "array<string> (boolean, wildcard, proximity, etc.)",
    "advanced_search": "boolean",
    "field_specific_search": "boolean",
    "faceted_filtering": "boolean",
    "geographic_search": "boolean",
    "temporal_search": "boolean",
    "regex_support": "boolean"
  }
}
```

**Enrichment Criteria**:
- API capabilities verified through technical documentation review
- Data format support tested with actual queries
- Query operators documented with practical examples
- Schema URLs validated and archived

### Level 4: Data Coverage & Quality

```json
{
  "coverage_scope": {
    "temporal_range": {
      "earliest_record": "date (ISO 8601)",
      "latest_record": "date",
      "update_frequency": "enum [real_time, daily, weekly, monthly, quarterly, annual, irregular]",
      "historical_depth": "string (e.g., '20 years')",
      "data_freshness": "string (typical lag time)"
    },
    "geographic_scope": {
      "coverage_type": "enum [national, regional, local, pan_european, global]",
      "specific_regions": "array<string>",
      "administrative_levels": "array<string> (national, regional, municipal)",
      "cross_border_data": "boolean"
    },
    "topical_scope": {
      "subject_areas": "array<string>",
      "data_types": "array<string> (entities, transactions, events, etc.)",
      "completeness_percentage": "float (0-100)",
      "known_gaps": "array<string>"
    }
  },
  "data_quality": {
    "accuracy_assessment": {
      "self_reported_accuracy": "float (0-100)",
      "third_party_validation": "boolean",
      "error_rate": "float",
      "quality_metrics": "object"
    },
    "reliability_indicators": {
      "source_authority": "enum [primary, secondary, tertiary]",
      "verification_methods": "array<string>",
      "cross_reference_potential": "array<string> (other sources)",
      "known_biases": "array<string>",
      "data_provenance": "string"
    },
    "completeness": {
      "field_coverage": "object {field: percentage_populated}",
      "missing_data_patterns": "string",
      "data_quality_issues": "array<string>"
    }
  }
}
```

**Enrichment Criteria**:
- Temporal ranges verified through manual inspection of earliest/latest records
- Geographic coverage mapped to administrative hierarchy
- Completeness assessed through statistical sampling
- Quality metrics derived from validation testing

### Level 5: Legal & Compliance Framework

```json
{
  "legal_framework": {
    "governing_legislation": "array<string> (specific laws/regulations)",
    "data_protection_compliance": {
      "gdpr_compliant": "boolean",
      "data_protection_officer": "object {name, contact}",
      "privacy_policy_url": "string",
      "data_retention_policy": "string",
      "right_to_erasure": "boolean",
      "data_portability": "boolean"
    },
    "terms_of_service": {
      "tos_url": "string",
      "acceptable_use_policy": "string",
      "commercial_use_allowed": "boolean",
      "attribution_required": "boolean",
      "redistribution_allowed": "boolean"
    },
    "licensing": {
      "license_type": "enum [public_domain, cc_by, cc_by_sa, proprietary, custom]",
      "license_url": "string",
      "cost_structure": "string",
      "usage_restrictions": "array<string>"
    }
  },
  "jurisdiction_specific": {
    "national_security_restrictions": "boolean",
    "export_controls": "boolean",
    "sector_specific_regulations": "array<string>",
    "cross_border_transfer_restrictions": "boolean"
  }
}
```

**Enrichment Criteria**:
- Legal citations verified against official government sources
- GDPR compliance assessed through privacy policy review
- Licensing terms extracted from official documentation
- Jurisdiction-specific restrictions researched through legal databases

### Level 6: Practical Intelligence

```json
{
  "use_cases": {
    "primary_applications": "array<object> [{use_case, description, methodology}]",
    "investigation_types": "array<enum> [corporate_dd, fraud, compliance, background_checks, etc.]",
    "intelligence_value": {
      "strategic_value": "enum [critical, high, medium, low]",
      "tactical_value": "enum [critical, high, medium, low]",
      "operational_value": "enum [critical, high, medium, low]"
    }
  },
  "integration_patterns": {
    "workflow_integration": "array<string> (typical investigative workflows)",
    "complementary_sources": "array<string> (source IDs for cross-referencing)",
    "data_fusion_opportunities": "array<string>",
    "automation_potential": "enum [fully_automatable, partially_automatable, manual_only]"
  },
  "practical_examples": {
    "sample_queries": "array<object> [{query, description, expected_results}]",
    "case_studies": "array<object> [{case_id, description, methodology, outcomes}]",
    "best_practices": "array<string>",
    "common_pitfalls": "array<string>",
    "troubleshooting": "array<object> [{issue, resolution}]"
  }
}
```

**Enrichment Criteria**:
- Use cases derived from practitioner interviews and case studies
- Integration patterns documented through workflow analysis
- Sample queries tested and results validated
- Best practices compiled from operational experience

### Level 7: Intelligence Assessment

```json
{
  "intelligence_assessment": {
    "source_credibility": {
      "admiralty_code": "string (e.g., 'A1', 'B2')",
      "credibility_factors": "array<string>",
      "historical_accuracy": "float (0-100)",
      "reputation_score": "float (0-100)"
    },
    "verification_requirements": {
      "corroboration_needed": "boolean",
      "recommended_corroboration_sources": "array<string> (source IDs)",
      "verification_methodology": "string",
      "confidence_thresholds": "object"
    },
    "intelligence_limitations": {
      "known_gaps": "array<string>",
      "bias_assessment": "string",
      "temporal_limitations": "string",
      "geographic_limitations": "string",
      "technical_limitations": "array<string>"
    },
    "actionability": {
      "time_to_actionable_intelligence": "string (typical duration)",
      "skill_level_required": "enum [novice, intermediate, advanced, expert]",
      "resource_requirements": "object {time, cost, technical}",
      "decision_support_suitability": "array<string>"
    }
  }
}
```

**Enrichment Criteria**:
- Admiralty Code assigned through systematic reliability assessment
- Verification requirements based on intelligence tradecraft standards
- Limitations identified through operational testing
- Actionability assessed through practitioner feedback

### Level 8: Metadata & Maintenance

```json
{
  "metadata": {
    "last_verified": "datetime (ISO 8601)",
    "last_updated": "datetime",
    "verification_method": "string",
    "verified_by": "string (analyst ID)",
    "version": "string (semantic versioning)",
    "change_log": "array<object> [{date, change_type, description}]",
    "quality_score": "float (0-100, composite metric)",
    "enrichment_status": "enum [minimal, partial, comprehensive, complete]",
    "review_schedule": "string (next review date)",
    "maintenance_priority": "enum [critical, high, medium, low]"
  },
  "intelligence_provenance": {
    "enrichment_sources": "array<string> (where information came from)",
    "validation_methods": "array<string>",
    "analyst_notes": "string (internal observations)",
    "peer_review_status": "enum [pending, approved, rejected]"
  }
}
```

**Enrichment Criteria**:
- Timestamps recorded at UTC for consistency
- Verification methods documented for auditability
- Quality scores calculated using weighted composite metrics
- Change logs maintained for version control

## Schema Extensions

### Country-Specific Extensions

Each country may have unique fields based on national characteristics:

```json
{
  "country_extensions": {
    "CZ": {
      "administrative_structure": "object (Czech-specific hierarchy)",
      "language_considerations": "array<string>",
      "national_identifiers": "object (ICO, DIC, etc.)"
    }
  }
}
```

### Category-Specific Extensions

Categories may require specialized fields:

```json
{
  "category_extensions": {
    "business_registry": {
      "company_types": "array<string>",
      "filing_requirements": "object",
      "registration_numbers": "object"
    },
    "court_records": {
      "court_hierarchy": "object",
      "case_types": "array<string>",
      "judgment_types": "array<string>"
    }
  }
}
```

## Validation Framework

### Required Fields (Tier 1)

Minimum viable enrichment:
- source_id, source_name, country_code, category
- primary_url, access_method
- temporal_range (basic), geographic_scope (basic)
- legal_framework (basic GDPR compliance)

### Recommended Fields (Tier 2)

Professional enrichment:
- All Tier 1 fields
- API capabilities, data formats, query capabilities
- Data quality assessment, reliability indicators
- Use cases, practical examples
- Intelligence assessment

### Comprehensive Fields (Tier 3)

Complete enrichment:
- All Tier 2 fields
- Integration patterns, workflow integration
- Verification requirements, intelligence limitations
- Detailed case studies, troubleshooting guides
- Complete metadata and provenance

## Quality Assurance Metrics

### Completeness Score

```
Completeness = (Fields_Populated / Total_Fields) × 100
```

Target:
- Tier 1: ≥60% (minimal viable)
- Tier 2: ≥80% (professional)
- Tier 3: ≥95% (comprehensive)

### Accuracy Score

```
Accuracy = Verified_Facts / Total_Facts × 100
```

Target: ≥95% for all tiers

### Actionability Score

```
Actionability = (Practical_Examples + Use_Cases + Integration_Patterns) / 3
```

Scale: 0-10, Target: ≥7 for Tier 2+

## Implementation Guidelines

### Enrichment Workflow

1. **Initial Assessment** (30 minutes)
   - Verify source existence and accessibility
   - Document basic identification fields
   - Capture URLs and access methods

2. **Technical Analysis** (60 minutes)
   - Test API capabilities
   - Document data formats and schemas
   - Validate query operators

3. **Coverage Analysis** (45 minutes)
   - Determine temporal range through sampling
   - Map geographic coverage
   - Assess data completeness

4. **Legal Review** (30 minutes)
   - Extract legal framework citations
   - Review GDPR compliance documentation
   - Document licensing terms

5. **Practical Intelligence** (60 minutes)
   - Develop sample queries
   - Document use cases
   - Identify integration patterns

6. **Intelligence Assessment** (45 minutes)
   - Assign credibility ratings
   - Identify verification requirements
   - Document limitations

7. **Quality Validation** (30 minutes)
   - Verify all URLs and links
   - Cross-check facts
   - Calculate quality scores

**Total Enrichment Time per Source**: ~5 hours (Tier 3 comprehensive)

### Automation Opportunities

- **URL validation**: Automated link checking
- **Data format detection**: Automated content-type analysis
- **Temporal range extraction**: Automated date field analysis
- **Quality scoring**: Automated completeness calculation

### Human Expertise Requirements

- **Legal framework analysis**: Legal expertise required
- **Intelligence assessment**: OSINT tradecraft expertise
- **Use case development**: Investigative experience required
- **Actionability assessment**: Practitioner judgment required

## Versioning & Updates

### Version Control

- Schema version: Semantic versioning (MAJOR.MINOR.PATCH)
- Individual source version: Timestamp-based with change log
- Review cycle: Quarterly for Tier 1 sources, Annual for Tier 2-3

### Change Management

- Breaking changes: Major version increment
- New optional fields: Minor version increment
- Clarifications/corrections: Patch version increment

## Output Formats

### JSON Schema

Primary machine-readable format for system integration

### Markdown Documentation

Human-readable format for manual investigation

### Database Schema

Structured storage for query and analysis

### API Response Format

RESTful API endpoints for programmatic access

---

**Next Steps**: Apply this schema to country intelligence profiles and category-specific guidelines.

**Quality Target**: 27,000 sources enriched to Tier 2+ standard within 12-month operational cycle.

**Maintenance Protocol**: Continuous validation with quarterly comprehensive reviews.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
