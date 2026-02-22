+++
title = "OSINT Prompts and Fragments Library"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "czech", "investigation", "agent", "security"]
source = ".claude/fragments"
source_file = ".claude/fragments/osint-prompts-library.md"
provider = "any"
variables = ["company_name", "compliance_standard", "customization_notes", "czech_entity_ico", "domain_name", "email_address", "integration_target", "ip_address", "person_name", "risk_threshold"]
complexity = "intermediate"
stability = "stable"
token_estimate = 6431
use_cases = ["Code snippet integration", "Reusable component", "Czech entity investigation", "Email intelligence gathering", "Risk assessment"]
related_prompts = ["investigation-patterns", "investigation-methodology-detailed", "google-dorks-comprehensive-library", "advanced-osint-patterns", "global-osint-operational-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Overview

Comprehensive collection of specialized OSINT prompts, query fragments, and analytical frameworks
for systematic open source intelligence operations across the Prismatic Platform ecosystem.

## Prompt Categories

### 🔍 Search Engine OSINT Prompts

### 🎯 Czech Republic Registry Intelligence Prompts

#### Advanced Czech Business Intelligence Collection

```yaml
czech_business_comprehensive_analysis:
  prompt: |
    Conduct comprehensive Czech business network intelligence targeting:
    - Primary entity: {target_entity_ico}
    - Business network depth: {network_analysis_depth}
    - Intelligence focus: {analysis_objectives}

    Analysis requirements:
    1. Multi-registry correlation across all Czech business databases
    2. Ownership structure mapping with percentage calculations
    3. Government contract analysis and financial exposure assessment
    4. Property holdings and real estate correlation
    5. Timeline construction with business evolution analysis
    6. Risk assessment with confidence scoring
    7. Network relationship mapping with influence analysis

    Expected deliverables:
    - Complete business network map (minimum 10 related entities)
    - Financial capacity assessment based on government contracts
    - Risk profile with specific exposure calculations
    - Intelligence gaps identification for further investigation

    Proven success: 31 million CZK government contracts discovery pattern

czech_government_contract_intelligence:
  prompt: |
    Execute government contract intelligence analysis for:
    - Target companies: {business_entities}
    - Contract scope: {procurement_categories}
    - Temporal analysis: {contract_timeframe}

    Intelligence objectives:
    1. Complete government contract portfolio analysis
    2. Major client identification and relationship mapping
    3. Financial capacity assessment based on contract values
    4. Political connection inference through contract patterns
    5. Sector specialization and expertise identification
    6. Growth trajectory analysis through contract evolution
    7. Risk exposure through government dependency assessment

    Registry sources for correlation:
    - Veřejné zakázky (Public Procurement)
    - Registr smluv (Contract Registry)
    - ARES business registry
    - Justice ministry databases

    Success pattern: HYDROPROGRESS 97 contracts worth 31M CZK discovery

czech_property_financial_correlation:
  prompt: |
    Analyze property and financial intelligence correlation:
    - Property focus: {real_estate_targets}
    - Financial analysis: {financial_intelligence_scope}
    - Cross-reference scope: {validation_requirements}

    Correlation objectives:
    1. Property ownership mapping with business entity correlation
    2. Shared address analysis for business relationship inference
    3. Property value assessment for financial capacity evaluation
    4. Debt and obligation identification through property records
    5. Geographic business concentration analysis
    6. Family and personal relationship inference through property
    7. Investment pattern analysis through property acquisition

    Advanced pattern: Shared business addresses indicate deeper integration
```

#### Shodan Query Construction Prompts

```yaml
shodan_infrastructure_discovery:
  prompt: |
    Construct advanced Shodan queries for comprehensive infrastructure discovery targeting:
    - Organization: {target_organization}
    - Geographic scope: {geographic_constraints}
    - Infrastructure types: {infrastructure_focus}

    Query requirements:
    1. Identify all externally accessible services and devices
    2. Focus on potentially vulnerable or misconfigured systems
    3. Exclude honeypots and false positives
    4. Include geolocation and organizational attribution
    5. Prioritize critical infrastructure and industrial systems

    Provide systematic query sequence with expected results analysis.

shodan_iot_enumeration:
  prompt: |
    Develop comprehensive IoT device enumeration queries for:
    - Device categories: {device_types}
    - Security focus: {security_assessment_level}
    - Geographic constraints: {location_parameters}

    Requirements:
    1. Systematic device type identification and classification
    2. Security posture assessment and vulnerability identification
    3. Default credential and authentication bypass detection
    4. Device capability and risk assessment
    5. Network topology and infrastructure correlation

    Include device classification framework and risk prioritization.

shodan_industrial_reconnaissance:
  prompt: |
    Execute industrial control systems reconnaissance targeting:
    - Industrial protocols: {protocol_focus}
    - Critical infrastructure: {infrastructure_sectors}
    - Geographic regions: {target_regions}

    Objectives:
    1. SCADA/ICS system identification and enumeration
    2. Industrial protocol analysis and capability assessment
    3. Security vulnerability identification and risk evaluation
    4. Critical infrastructure mapping and dependency analysis
    5. Threat landscape assessment and exposure evaluation

    Provide systematic reconnaissance methodology with security implications.
```

#### Censys Certificate Intelligence Prompts

```yaml
censys_certificate_discovery:
  prompt: |
    Conduct comprehensive certificate intelligence analysis for:
    - Target domains: {domain_targets}
    - Certificate scope: {certificate_analysis_scope}
    - Temporal range: {time_period}

    Analysis requirements:
    1. Complete certificate enumeration and subdomain discovery
    2. SSL/TLS configuration analysis and security assessment
    3. Certificate authority and trust chain validation
    4. Historical certificate analysis and infrastructure evolution
    5. Threat certificate identification and malicious pattern detection

    Include cryptographic assessment and compliance evaluation.

censys_threat_certificate_hunting:
  prompt: |
    Hunt for malicious and suspicious certificates targeting:
    - Brand abuse patterns: {target_brands}
    - Typosquatting indicators: {legitimate_domains}
    - Certificate characteristics: {suspicious_attributes}

    Hunting objectives:
    1. Typosquatting and brand abuse certificate identification
    2. Malicious certificate pattern recognition and analysis
    3. Threat actor infrastructure correlation and attribution
    4. Certificate-based threat intelligence development
    5. Suspicious certificate behavior and anomaly detection

    Provide threat assessment and attribution analysis framework.

censys_infrastructure_mapping:
  prompt: |
    Map certificate-based infrastructure for:
    - Organization focus: {target_organization}
    - Infrastructure scope: {mapping_scope}
    - Analysis depth: {analysis_granularity}

    Mapping requirements:
    1. Complete organizational certificate enumeration
    2. Infrastructure topology and service mapping
    3. Certificate-based subdomain and service discovery
    4. Cryptographic posture and compliance assessment
    5. Infrastructure evolution and change tracking

    Include infrastructure visualization and risk assessment.
```

#### VirusTotal Threat Intelligence Prompts

```yaml
virustotal_malware_analysis:
  prompt: |
    Conduct comprehensive malware analysis using VirusTotal for:
    - Target indicators: {initial_indicators}
    - Analysis scope: {analysis_depth}
    - Attribution focus: {attribution_requirements}

    Analysis objectives:
    1. Comprehensive malware behavior and capability assessment
    2. Threat family classification and technical analysis
    3. Infrastructure correlation and communication analysis
    4. Attribution research and campaign correlation
    5. IOC development and threat signature creation

    Include behavioral analysis and threat actor assessment.

virustotal_infrastructure_hunting:
  prompt: |
    Hunt malicious infrastructure using VirusTotal intelligence:
    - Seed indicators: {initial_infrastructure}
    - Hunt scope: {hunting_parameters}
    - Correlation depth: {analysis_granularity}

    Hunting objectives:
    1. Related malicious infrastructure discovery and enumeration
    2. Command and control infrastructure identification
    3. Threat actor infrastructure pattern recognition
    4. Campaign infrastructure correlation and timeline analysis
    5. Infrastructure behavior and capability assessment

    Provide infrastructure graph analysis and threat correlation.

virustotal_campaign_tracking:
  prompt: |
    Track threat campaigns using VirusTotal intelligence:
    - Campaign indicators: {campaign_seeds}
    - Temporal scope: {tracking_timeframe}
    - Attribution depth: {attribution_analysis}

    Tracking requirements:
    1. Campaign artifact collection and analysis
    2. Threat actor technique and infrastructure evolution
    3. Campaign timeline and phase identification
    4. Attribution assessment and confidence evaluation
    5. Predictive analysis and threat forecasting

    Include campaign correlation and attribution framework.
```

### 🌐 Web Intelligence Prompts

#### Google Dorking Advanced Prompts

```yaml
google_dorking_comprehensive:
  prompt: |
    Develop advanced Google dorking strategies for:
    - Target organization: {organization_focus}
    - Information categories: {data_types}
    - Discovery objectives: {intelligence_goals}

    Dorking requirements:
    1. Systematic information discovery and enumeration
    2. Exposed documents and sensitive data identification
    3. Infrastructure and technology stack reconnaissance
    4. Employee and organizational intelligence gathering
    5. Vulnerability and exposure identification

    Provide systematic search methodology with result validation.

google_dorking_technical:
  prompt: |
    Execute technical reconnaissance using Google dorking:
    - Technology focus: {technical_stack}
    - Vulnerability targeting: {security_focus}
    - Infrastructure scope: {technical_infrastructure}

    Technical objectives:
    1. Technology stack identification and version enumeration
    2. Exposed configuration files and technical documentation
    3. Development and staging environment discovery
    4. Technical vulnerability and misconfiguration identification
    5. Administrative interface and access point discovery

    Include technical assessment and security evaluation.

google_dorking_osint:
  prompt: |
    Conduct comprehensive OSINT using Google dorking:
    - Intelligence targets: {osint_objectives}
    - Source diversification: {source_categories}
    - Validation requirements: {verification_standards}

    OSINT requirements:
    1. Multi-source information correlation and validation
    2. Social media and public record integration
    3. Corporate and organizational intelligence development
    4. Personnel and relationship mapping
    5. Historical information and timeline construction

    Provide comprehensive intelligence assessment and validation.
```

#### Web Crawler Development Prompts

```yaml
web_crawler_intelligent:
  prompt: |
    Design intelligent web crawler for:
    - Target domains: {crawling_targets}
    - Data extraction: {extraction_objectives}
    - Intelligence focus: {analytical_requirements}

    Crawler requirements:
    1. Intelligent content discovery and extraction
    2. Dynamic content handling and JavaScript execution
    3. Anti-detection and stealth capabilities
    4. Content classification and relevance scoring
    5. Automated analysis and intelligence production

    Include AI-powered analysis and pattern recognition.

web_crawler_systematic:
  prompt: |
    Develop systematic web crawling methodology:
    - Crawling scope: {systematic_parameters}
    - Content types: {target_content}
    - Analysis depth: {analytical_granularity}

    Systematic objectives:
    1. Comprehensive content discovery and enumeration
    2. Structured data extraction and organization
    3. Content relationship and correlation analysis
    4. Temporal analysis and change detection
    5. Intelligence synthesis and reporting

    Provide crawling architecture and analysis framework.

web_crawler_specialized:
  prompt: |
    Create specialized crawler for specific intelligence:
    - Specialization focus: {crawler_specialization}
    - Target platforms: {platform_focus}
    - Intelligence outputs: {desired_intelligence}

    Specialization requirements:
    1. Platform-specific optimization and adaptation
    2. Specialized content recognition and extraction
    3. Domain-specific analysis and interpretation
    4. Automated intelligence production and reporting
    5. Integration with broader intelligence workflows

    Include specialized analysis and correlation capabilities.
```

### 📧 Email Intelligence Prompts

#### Advanced Email Intelligence with Business Correlation

```yaml
email_business_network_intelligence:
  prompt: |
    Execute advanced email-to-business network intelligence:
    - Target emails: {email_targets}
    - Business correlation: {company_registry_integration}
    - Network mapping depth: {relationship_analysis_scope}

    Intelligence objectives:
    1. Email-to-business entity correlation through registry matching
    2. Professional network mapping with authority assessment
    3. Government contractor identification through email patterns
    4. Financial capacity inference through business connections
    5. Risk assessment through professional association analysis
    6. Influence network construction with confidence scoring
    7. Timeline analysis of professional relationship evolution

    Advanced correlation: Email domains to business registry integration
    Proven pattern: Government contractor identification through professional emails

email_comprehensive_profiling:
  prompt: |
    Conduct comprehensive email-to-profile intelligence:
    - Target emails: {email_targets}
    - Profiling depth: {analysis_granularity}
    - Correlation scope: {relationship_analysis}

    Profiling objectives:
    1. Complete identity and profile construction
    2. Social media and online presence correlation
    3. Professional and organizational relationship mapping
    4. Digital footprint analysis and timeline construction
    5. Behavioral pattern and preference identification
    6. Business registry correlation for financial assessment
    7. Government connection inference through communication patterns

    Include comprehensive profile validation and confidence assessment.

email_mesh_expansion:
  prompt: |
    Execute email mesh expansion intelligence:
    - Initial email set: {seed_emails}
    - Expansion methodology: {mesh_strategy}
    - Relationship depth: {correlation_levels}

    Expansion requirements:
    1. Related email identification and validation
    2. Network relationship mapping and analysis
    3. Organizational and social correlation
    4. Communication pattern and frequency analysis
    5. Influence and authority assessment

    Provide relationship network analysis and influence mapping.

email_behavioral_analysis:
  prompt: |
    Analyze email behavioral patterns and characteristics:
    - Behavioral focus: {behavior_categories}
    - Analysis timeframe: {temporal_scope}
    - Pattern recognition: {analytical_methods}

    Behavioral objectives:
    1. Communication pattern and preference identification
    2. Social and professional behavior analysis
    3. Temporal activity and engagement patterns
    4. Influence and authority behavioral indicators
    5. Risk and security behavioral assessment

    Include behavioral prediction and risk assessment.
```

### 🔗 Social Media Intelligence Prompts

#### Social Media Comprehensive Analysis

```yaml
social_media_osint:
  prompt: |
    Conduct comprehensive social media OSINT:
    - Platform scope: {social_platforms}
    - Target profiles: {profile_targets}
    - Intelligence objectives: {osint_goals}

    OSINT requirements:
    1. Multi-platform profile discovery and correlation
    2. Content analysis and behavioral assessment
    3. Relationship network mapping and influence analysis
    4. Temporal activity and engagement pattern analysis
    5. Cross-platform validation and verification

    Include comprehensive social intelligence assessment.

social_media_behavioral:
  prompt: |
    Analyze social media behavioral intelligence:
    - Behavioral categories: {behavior_focus}
    - Analysis methodologies: {analytical_approaches}
    - Predictive requirements: {forecasting_needs}

    Behavioral objectives:
    1. Individual and group behavior pattern identification
    2. Influence network and authority assessment
    3. Communication style and preference analysis
    4. Temporal behavior and activity patterns
    5. Risk indicator and security assessment

    Provide behavioral intelligence and risk evaluation.

social_media_network:
  prompt: |
    Map social media networks and relationships:
    - Network scope: {network_parameters}
    - Relationship types: {connection_categories}
    - Analysis depth: {network_granularity}

    Network mapping objectives:
    1. Comprehensive relationship network construction
    2. Influence and authority network analysis
    3. Communication flow and information propagation
    4. Network clustering and community identification
    5. Network evolution and change analysis

    Include network visualization and influence assessment.
```

### 🛡️ Business Intelligence & Risk Assessment Prompts

#### Financial Threat and Business Risk Assessment

```yaml
business_financial_threat_assessment:
  prompt: |
    Execute comprehensive business financial threat analysis:
    - Target entities: {business_network_focus}
    - Risk assessment scope: {financial_risk_categories}
    - Intelligence integration: {multi_source_correlation}

    Assessment objectives:
    1. Government dependency risk analysis (contract concentration)
    2. Financial stability assessment through revenue diversification
    3. Political exposure evaluation through government connections
    4. Regulatory compliance risk based on sector specialization
    5. Market position vulnerability through competitive analysis
    6. Succession planning risks through ownership structure
    7. Operational continuity threats through key person dependency

    Advanced correlation: 31M CZK government contracts = high political dependency
    Risk pattern: Single-sector focus creates regulatory vulnerability

threat_intelligence_comprehensive:
  prompt: |
    Conduct comprehensive threat intelligence analysis:
    - Threat indicators: {initial_indicators}
    - Assessment scope: {intelligence_scope}
    - Attribution requirements: {attribution_depth}

    Intelligence objectives:
    1. Comprehensive threat landscape assessment
    2. Actor identification and capability evaluation
    3. Infrastructure analysis and correlation
    4. Campaign tracking and evolution analysis
    5. Predictive threat intelligence and forecasting
    6. Business network threat propagation analysis
    7. Financial exposure threat assessment

    Include strategic and tactical intelligence production.

threat_attribution_analysis:
  prompt: |
    Execute threat attribution analysis:
    - Attribution indicators: {attribution_evidence}
    - Analysis methodologies: {attribution_methods}
    - Confidence assessment: {confidence_framework}

    Attribution objectives:
    1. Threat actor identification and profiling
    2. Technique and infrastructure pattern analysis
    3. Campaign correlation and timeline construction
    4. Motivation and capability assessment
    5. Attribution confidence and uncertainty evaluation

    Provide comprehensive attribution assessment and validation.

threat_predictive_analysis:
  prompt: |
    Develop predictive threat intelligence:
    - Prediction scope: {forecasting_parameters}
    - Analytical models: {prediction_methodologies}
    - Intelligence integration: {data_sources}

    Predictive objectives:
    1. Threat trend identification and analysis
    2. Actor behavior and capability evolution prediction
    3. Infrastructure and technique development forecasting
    4. Campaign prediction and early warning
    5. Strategic threat landscape evolution assessment

    Include predictive modeling and early warning systems.
```

## Analytical Frameworks

### 🎯 Systematic Analysis Frameworks

#### Multi-Source Intelligence Fusion

```yaml
intelligence_fusion_framework:
  methodology: |
    1. Source Collection and Validation
       - Multi-platform data collection and aggregation
       - Source reliability and credibility assessment
       - Data quality and completeness validation

    2. Correlation and Analysis
       - Cross-source correlation and pattern identification
       - Temporal analysis and timeline construction
       - Relationship mapping and network analysis

    3. Synthesis and Assessment
       - Intelligence synthesis and comprehensive assessment
       - Confidence evaluation and uncertainty quantification
       - Actionable intelligence production and reporting

    4. Validation and Verification
       - Independent verification and validation
       - Alternative hypothesis consideration
       - Bias identification and mitigation

structured_analytical_techniques:
  techniques: |
    1. Analysis of Competing Hypotheses (ACH)
    2. Key Assumptions Check
    3. Devil's Advocacy
    4. Red Team Analysis
    5. Structured Brainstorming
    6. Cross-Impact Analysis
    7. Scenario Development
    8. Indicators and Warnings
```

### 📊 Quality Assurance Frameworks

#### Intelligence Quality Assessment

```yaml
intelligence_quality_framework:
  assessment_criteria: |
    1. Accuracy and Reliability
       - Source credibility and track record
       - Information verification and validation
       - Error rate and correction tracking

    2. Completeness and Coverage
       - Information scope and comprehensiveness
       - Gap identification and mitigation
       - Coverage adequacy assessment

    3. Timeliness and Relevance
       - Information currency and freshness
       - Relevance to intelligence requirements
       - Actionability and decision support

    4. Objectivity and Bias
       - Analytical objectivity and neutrality
       - Bias identification and mitigation
       - Alternative perspective consideration

validation_protocols:
  protocols: |
    1. Source Triangulation
    2. Independent Verification
    3. Expert Review and Validation
    4. Automated Quality Checks
    5. Peer Review and Assessment
    6. Historical Validation
    7. Predictive Validation
    8. User Feedback Integration
```

## Integration Guidelines

### 🔗 Prompt Integration Patterns

#### Agent Coordination Integration

```yaml
agent_coordination_patterns:
  multi_agent_coordination: |
    When executing multi-agent OSINT operations:
    1. Establish clear intelligence requirements and objectives
    2. Coordinate source allocation and avoid duplication
    3. Implement real-time information sharing and correlation
    4. Maintain consistent analytical standards and frameworks
    5. Provide comprehensive intelligence fusion and synthesis

cross_platform_integration: |
    For cross-platform OSINT operations:
    1. Develop unified query strategies across platforms
    2. Implement consistent data collection and validation
    3. Coordinate temporal analysis and timeline construction
    4. Maintain cross-platform correlation and validation
    5. Provide integrated intelligence assessment and reporting

specialized_coordination: |
    For specialized OSINT coordination:
    1. Leverage specialized expertise and capabilities
    2. Coordinate domain-specific analysis and assessment
    3. Implement specialized validation and verification
    4. Maintain expertise integration and knowledge sharing
    5. Provide specialized intelligence production and delivery
```

### 📚 Knowledge Management Integration

#### Knowledge Base Integration

```yaml
knowledge_integration_framework:
  knowledge_domains: |
    1. Technical Knowledge
       - Platform capabilities and limitations
       - Query syntax and optimization techniques
       - Analytical methodologies and frameworks

    2. Domain Knowledge
       - Threat actor techniques and procedures
       - Infrastructure patterns and behaviors
       - Industry-specific intelligence requirements

    3. Procedural Knowledge
       - Analytical workflows and processes
       - Quality assurance and validation procedures
       - Reporting and dissemination protocols

continuous_learning: |
    Implement continuous learning and improvement:
    1. Regular knowledge base updates and maintenance
    2. Lesson learned integration and dissemination
    3. Best practice identification and standardization
    4. Performance feedback and improvement tracking
    5. Innovation and technique development
```

This comprehensive OSINT prompts and fragments library provides systematic, reusable analytical
frameworks and methodologies for all specialized OSINT operations across the Prismatic Platform
ecosystem.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
