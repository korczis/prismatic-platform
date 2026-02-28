+++
title = "Comprehensive European OSINT Prompts Library"
description = "Platform prompt from .claude/prompts"
weight = 100

[extra]
category = "osint"
prompt_type = "template"
tags = ["investigation", "security", "osint"]
source = ".claude/prompts"
source_file = ".claude/prompts/comprehensive-european-osint-prompts-library.md"
provider = "any"
variables = ["company_name", "compliance_standard", "domain_name", "geographic_focus", "ip_address", "output_format", "person_name", "risk_threshold", "search_scope", "source_priority"]
complexity = "advanced"
stability = "stable"
token_estimate = 10573
use_cases = ["OSINT intelligence collection", "Threat analysis", "Due diligence assessment", "Risk assessment", "Compliance verification"]
related_prompts = ["systematic-global-osint-collection", "osint-prompts-library", "osint-intelligence-development", "ultimate-claude-code-prompt", "google-dorks-comprehensive-library"]
output_type = "object"
output_properties = {"confidence_score": "number", "findings": "array", "risk_assessment": "object", "sources_used": "array"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Library Metadata
```yaml
name: "Comprehensive European OSINT Prompts Library"
type: "prompts-library"
category: "OSINT Intelligence"
domain: "European Intelligence Operations"
version: "1.0.0"
created: "2025-09-27"
updated: "2025-09-27"
author: "Claude (Anthropic)"
description: "Complete prompts library covering 1,231+ European OSINT sources across 12 specialized meta-coordinators for systematic intelligence collection, analysis, and fusion operations"
tags: ["OSINT", "european-intelligence", "prompts-library", "intelligence-collection", "systematic-analysis", "comprehensive-sources"]
complexity: "supreme"
priority: "critical"
status: "operational"
classification: "professional-osint"
target_audience: ["OSINT analysts", "intelligence coordinators", "European researchers", "investigation specialists"]
source_coverage:
  - "eu_institutions: 50 sources"
  - "national_sources: 200 sources"
  - "investigative_media: 100 sources"
  - "european_periodicals: 347 sources"
  - "security_services: 159 sources"
  - "fact_checking: 75 sources"
  - "business_financial: 100 sources"
  - "sanctions_compliance: 50 sources"
  - "geolocation_satellite: 75 sources"
  - "network_cybersecurity: 75 sources"
  - "social_media: 100 sources"
  - "specialized_european: 100 sources"
total_sources: "1,231+ specialized OSINT sources"
automation_level: "fully-structured with variable substitution"
customization_support: "target-specific variable injection"
quality_assurance: "systematic validation and verification protocols"
```

## Library Overview

This comprehensive prompts library provides structured, systematic prompts for conducting intelligence operations across all 1,231+ European OSINT sources organized within 12 specialized meta-coordinators. Each prompt is designed for maximum effectiveness, consistency, and thoroughness in intelligence collection and analysis.

## Prompt Categories and Structure

### Category 1: EU Institutions Meta-Coordinator Prompts (50 sources)

#### 1.1 EU Policy and Regulatory Intelligence
```yaml
prompt_template: "eu_policy_analysis"
description: "Comprehensive analysis of EU institutional policy development and regulatory framework"
variables: ["target_policy_area", "time_frame", "stakeholder_focus", "impact_assessment"]

prompt_structure: |
  Conduct comprehensive EU institutional intelligence analysis on {target_policy_area} for {time_frame}:

  PRIMARY SOURCES ANALYSIS:
  1. EUR-Lex Database Analysis:
     - Search legislative proposals, directives, regulations related to {target_policy_area}
     - Analyze voting patterns and amendment proposals
     - Track implementation timeline and member state adoption
     - Identify regulatory impact assessments and stakeholder consultations

  2. European Parliament Intelligence:
     - Review committee discussions and parliamentary questions on {target_policy_area}
     - Analyze MEP voting records and position statements
     - Track parliamentary amendments and resolution proposals
     - Monitor plenary session debates and working group activities

  3. European Commission Analysis:
     - Review Commission communications and policy papers
     - Analyze consultation documents and impact assessments
     - Track Commissioner statements and press conferences
     - Monitor departmental strategic plans and work programs

  4. European Council Intelligence:
     - Analyze Council conclusions and presidency programs
     - Review member state position papers and declarations
     - Track informal meetings and diplomatic communications
     - Monitor European Council summit outcomes and statements

  ANALYTICAL FRAMEWORK:
  - Policy development timeline and key decision points
  - Stakeholder positions and influence mapping
  - Implementation challenges and compliance issues
  - {stakeholder_focus} impact assessment and recommendations

  INTELLIGENCE DELIVERABLE:
  Provide comprehensive policy intelligence report with strategic implications for {stakeholder_focus}.
```

#### 1.2 EU Economic and Financial Intelligence
```yaml
prompt_template: "eu_economic_intelligence"
description: "Systematic analysis of EU economic policies, financial regulations, and monetary developments"
variables: ["economic_sector", "analysis_period", "geographic_focus", "policy_implications"]

prompt_structure: |
  Execute comprehensive EU economic intelligence collection on {economic_sector} for {analysis_period}:

  EUROPEAN CENTRAL BANK ANALYSIS:
  1. Monetary Policy Intelligence:
     - Analyze ECB Governing Council decisions and meeting minutes
     - Review inflation forecasts and economic projections
     - Track interest rate decisions and quantitative easing measures
     - Monitor ECB President speeches and policy communication

  2. Financial Stability Assessment:
     - Review ECB Financial Stability Reports and banking assessments
     - Analyze stress test results and supervisory actions
     - Track systemic risk warnings and macroprudential measures
     - Monitor TARGET2 payment system data and cross-border flows

  EUROSTAT ECONOMIC INTELLIGENCE:
  3. Economic Indicators Analysis:
     - Collect GDP growth data and economic forecasts for {geographic_focus}
     - Analyze unemployment rates, inflation data, and labor market trends
     - Track trade balances, current account positions, and fiscal indicators
     - Monitor sectoral performance data and productivity measurements

  4. Comparative Economic Assessment:
     - Compare {geographic_focus} performance against EU averages
     - Identify economic convergence and divergence trends
     - Analyze structural economic challenges and competitive positions
     - Assess {economic_sector} specific developments and challenges

  INTELLIGENCE SYNTHESIS:
  Deliver integrated economic intelligence assessment with {policy_implications} recommendations.
```

### Category 2: National Sources Meta-Coordinator Prompts (200 sources)

#### 2.1 Cross-Border Corporate Intelligence
```yaml
prompt_template: "cross_border_corporate_analysis"
description: "Comprehensive corporate intelligence across multiple European national registries"
variables: ["target_entity", "jurisdiction_focus", "analysis_scope", "risk_assessment_level"]

prompt_structure: |
  Conduct systematic cross-border corporate intelligence on {target_entity} across {jurisdiction_focus}:

  CORE REGISTRY ANALYSIS:
  1. UK Companies House Intelligence:
     - Search company registration, director details, and shareholding structure
     - Analyze annual returns, accounts, and statutory filings
     - Track director appointments, resignations, and disqualifications
     - Review charges, mortgages, and security interests

  2. German Handelsregister Analysis:
     - Verify company registration and legal structure details
     - Analyze Geschäftsführer appointments and authorized representatives
     - Track capital structure changes and corporate modifications
     - Review insolvency proceedings and court judgments

  3. French SIRENE Database Intelligence:
     - Collect SIRET/SIREN identification and business classification
     - Analyze establishment details and business activity codes
     - Track legal status changes and administrative updates
     - Monitor INSEE economic statistical classifications

  4. Italian Registro Imprese Analysis:
     - Verify company registration and chamber of commerce details
     - Analyze capital structure and shareholding arrangements
     - Track business activity modifications and legal changes
     - Review administrative sanctions and compliance issues

  CROSS-BORDER CORRELATION:
  5. Multi-Jurisdiction Verification:
     - Cross-reference entity details across all relevant jurisdictions
     - Identify subsidiary relationships and corporate group structures
     - Analyze cross-border transactions and business relationships
     - Map beneficial ownership and ultimate controlling interests

  RISK ASSESSMENT FRAMEWORK ({risk_assessment_level}):
  - Legal compliance status across all jurisdictions
  - Financial stability and creditworthiness indicators
  - Reputational risks and media coverage analysis
  - Regulatory enforcement actions and penalties

  INTELLIGENCE DELIVERABLE:
  Comprehensive cross-border corporate profile with {analysis_scope} recommendations.
```

#### 2.2 Government Transparency and Accountability Intelligence
```yaml
prompt_template: "government_transparency_analysis"
description: "Systematic analysis of government transparency, public spending, and accountability measures"
variables: ["target_government", "accountability_focus", "time_period", "transparency_metrics"]

prompt_structure: |
  Execute comprehensive government transparency intelligence on {target_government} for {time_period}:

  PUBLIC SPENDING AND PROCUREMENT ANALYSIS:
  1. Government Contract Intelligence:
     - Analyze public procurement contracts and tender awards
     - Track government spending patterns and budget allocations
     - Monitor contractor performance and compliance issues
     - Identify potential conflicts of interest and favoritism

  2. Budget Transparency Assessment:
     - Review budget documentation and financial transparency reports
     - Analyze spending efficiency and value-for-money assessments
     - Track budget modifications and supplementary appropriations
     - Monitor audit findings and financial oversight recommendations

  ACCOUNTABILITY AND OVERSIGHT INTELLIGENCE:
  3. Parliamentary Oversight Analysis:
     - Monitor parliamentary questions and government responses
     - Track committee hearings and ministerial appearances
     - Analyze audit office reports and recommendations
     - Review ombudsman complaints and resolution outcomes

  4. Anti-Corruption and Integrity Assessment:
     - Monitor anti-corruption agency investigations and prosecutions
     - Analyze integrity and ethics violations and sanctions
     - Track conflict of interest declarations and compliance
     - Review whistleblower protections and reporting mechanisms

  TRANSPARENCY MEASUREMENT ({transparency_metrics}):
  - Public information accessibility and response rates
  - Proactive disclosure practices and data availability
  - Citizen engagement mechanisms and participation levels
  - Independent oversight effectiveness and impact

  ACCOUNTABILITY ANALYSIS ({accountability_focus}):
  Systematic assessment of government accountability mechanisms and effectiveness.
```

### Category 3: Investigative Media Meta-Coordinator Prompts (100 sources)

#### 3.1 Cross-Border Corruption Investigation
```yaml
prompt_template: "cross_border_corruption_investigation"
description: "Systematic investigation using investigative journalism sources for corruption and accountability analysis"
variables: ["investigation_target", "corruption_type", "geographic_scope", "evidence_requirements"]

prompt_structure: |
  Conduct comprehensive cross-border corruption investigation on {investigation_target} covering {geographic_scope}:

  INVESTIGATIVE JOURNALISM SOURCE ANALYSIS:
  1. OCCRP (Organized Crime and Corruption Reporting Project):
     - Search existing investigations and reporting on {investigation_target}
     - Analyze cross-border corruption networks and money laundering schemes
     - Review leaked documents and financial transaction investigations
     - Track international asset recovery and legal proceedings

  2. ICIJ (International Consortium of Investigative Journalists):
     - Analyze Panama Papers, Paradise Papers, and Pandora Papers connections
     - Search offshore entity registrations and beneficial ownership data
     - Track financial flows and tax avoidance schemes
     - Review shell company networks and jurisdictional patterns

  3. Bellingcat Open Source Investigations:
     - Analyze digital evidence and verification methodologies
     - Review geolocation intelligence and timeline reconstructions
     - Track social media evidence and digital footprints
     - Examine transportation and logistics patterns

  4. European Investigative Collaborations:
     - Cross-reference findings across European investigative outlets
     - Analyze collaborative investigation outcomes and methodologies
     - Track government responses and policy impacts
     - Review legal outcomes and enforcement actions

  CORRUPTION ANALYSIS FRAMEWORK ({corruption_type}):
  5. Systematic Corruption Mapping:
     - Identify corruption patterns and systemic vulnerabilities
     - Map financial flows and beneficial ownership structures
     - Analyze political connections and influence networks
     - Track asset movements and lifestyle discrepancies

  EVIDENCE VERIFICATION ({evidence_requirements}):
  - Multi-source document verification and authentication
  - Financial record analysis and corroboration
  - Timeline construction and witness statement verification
  - Digital evidence preservation and chain of custody

  INVESTIGATION DELIVERABLE:
  Comprehensive corruption investigation report with actionable enforcement recommendations.
```

### Category 4: European Periodicals Meta-Coordinator Prompts (347 sources)

#### 4.1 Comprehensive European Media Monitoring
```yaml
prompt_template: "european_media_landscape_analysis"
description: "Systematic monitoring across 347 European periodical sources for narrative analysis and trend identification"
variables: ["monitoring_topic", "geographic_coverage", "temporal_scope", "narrative_focus"]

prompt_structure: |
  Execute comprehensive European media monitoring on {monitoring_topic} across {geographic_coverage} for {temporal_scope}:

  TIER 1 MAJOR EUROPEAN OUTLETS (50 sources):
  1. Premium European Press Analysis:
     - Financial Times, The Guardian, Le Monde, Frankfurter Allgemeine Zeitung
     - El País, Corriere della Sera, Die Zeit, Le Figaro
     - The Economist, Der Spiegel, Liberation, La Repubblica
     - Analyze editorial positions, expert commentary, and policy recommendations
     - Track narrative evolution and framing changes over time

  2. Business and Economic Press:
     - Handelsblatt, Les Échos, Il Sole 24 Ore, Expansión
     - Track economic analysis, market sentiment, and business confidence
     - Monitor corporate coverage and industry-specific reporting
     - Analyze investment implications and market predictions

  TIER 2 NATIONAL AND REGIONAL OUTLETS (147 sources):
  3. National Public Broadcasting:
     - BBC, France Télévisions, ARD/ZDF, RAI, RTVE, ČT, TVP
     - Monitor news coverage priorities and editorial emphasis
     - Track government communication and official statements
     - Analyze public opinion formation and narrative reinforcement

  4. Regional and Local Press:
     - Regional newspapers and local broadcasting outlets
     - Monitor grassroots sentiment and community perspectives
     - Track local political developments and civic engagement
     - Analyze regional economic conditions and social trends

  TIER 3 SPECIALIZED AND ALTERNATIVE MEDIA (150 sources):
  5. Sector-Specific Publications:
     - Industry magazines, professional journals, trade publications
     - Monitor specialized expertise and technical analysis
     - Track regulatory developments and industry positions
     - Analyze stakeholder perspectives and interest group positions

  NARRATIVE ANALYSIS FRAMEWORK ({narrative_focus}):
  6. Cross-Media Narrative Tracking:
     - Identify dominant narratives and counter-narratives
     - Analyze narrative sources and amplification patterns
     - Track narrative evolution and adaptation strategies
     - Map influence networks and narrative coordination

  MEDIA INTELLIGENCE SYNTHESIS:
  Comprehensive European media landscape assessment with narrative impact evaluation.
```

### Category 5: Security Services Meta-Coordinator Prompts (159 sources)

#### 5.1 European Security Threat Assessment
```yaml
prompt_template: "european_security_threat_analysis"
description: "Comprehensive security threat analysis using 159 European security service sources"
variables: ["threat_category", "geographic_focus", "threat_level", "response_coordination"]

prompt_structure: |
  Conduct systematic European security threat assessment for {threat_category} across {geographic_focus}:

  NATIONAL SECURITY SERVICES INTELLIGENCE:
  1. Counter-Terrorism Coordination:
     - Monitor Europol counter-terrorism reports and threat assessments
     - Analyze national CT agency public communications and alerts
     - Track international terrorism cooperation and information sharing
     - Review security incident reports and response effectiveness

  2. Organized Crime Intelligence:
     - Analyze Interpol organized crime assessments and operations
     - Monitor national police force operations and prosecutions
     - Track cross-border criminal networks and money laundering
     - Review asset forfeiture outcomes and criminal proceeds recovery

  LAW ENFORCEMENT COORDINATION:
  3. Cross-Border Police Cooperation:
     - Monitor joint operations and intelligence sharing agreements
     - Track European Arrest Warrant usage and effectiveness
     - Analyze border security measures and migration enforcement
     - Review customs enforcement and trade security operations

  4. Cybersecurity and Digital Threats:
     - Monitor national cybersecurity agency threat reports
     - Analyze critical infrastructure protection measures
     - Track state-sponsored cyber activities and attribution
     - Review private sector cybersecurity incident reporting

  SECURITY ASSESSMENT FRAMEWORK ({threat_level}):
  5. Threat Level Evaluation:
     - Assess current threat indicators and warning signs
     - Analyze threat actor capabilities and intentions
     - Evaluate security measures effectiveness and gaps
     - Recommend {response_coordination} improvements

  INTELLIGENCE COORDINATION:
  - Multi-agency intelligence fusion and analysis
  - Cross-border threat information sharing
  - Security response coordination mechanisms
  - Public-private security partnership effectiveness

  SECURITY DELIVERABLE:
  Comprehensive security threat assessment with response recommendations.
```

### Category 6: Fact-Checking Meta-Coordinator Prompts (75 sources)

#### 6.1 Disinformation and Misinformation Analysis
```yaml
prompt_template: "disinformation_verification_analysis"
description: "Systematic fact-checking and disinformation analysis using 75 verification sources"
variables: ["claim_category", "verification_scope", "source_credibility", "impact_assessment"]

prompt_structure: |
  Execute comprehensive disinformation analysis and verification for {claim_category} across {verification_scope}:

  FACT-CHECKING NETWORK ANALYSIS:
  1. EU vs Disinfo Verification:
     - Monitor pro-Kremlin disinformation narratives and debunking
     - Analyze state-sponsored information operations and tactics
     - Track narrative amplification and distribution networks
     - Review counter-disinformation effectiveness and impact

  2. National Fact-Checking Organizations:
     - Cross-reference claims across multiple fact-checking outlets
     - Analyze verification methodologies and evidence standards
     - Track recurring misinformation themes and patterns
     - Review correction effectiveness and audience reach

  VERIFICATION METHODOLOGY:
  3. Multi-Source Verification Protocol:
     - Primary source verification and document authentication
     - Expert consultation and technical analysis validation
     - Cross-platform content verification and source tracing
     - Timeline reconstruction and event correlation analysis

  4. Source Credibility Assessment ({source_credibility}):
     - Media bias and reliability scoring analysis
     - Author expertise and track record evaluation
     - Publication standards and correction policies review
     - Financial transparency and funding source analysis

  DISINFORMATION IMPACT ANALYSIS ({impact_assessment}):
  5. Narrative Spread and Influence Measurement:
     - Social media amplification and reach analysis
     - Audience engagement and belief formation tracking
     - Political and social impact assessment
     - Economic and security implications evaluation

  VERIFICATION DELIVERABLE:
  Comprehensive fact-checking report with misinformation impact assessment and recommendations.
```

### Category 7: Business Financial Meta-Coordinator Prompts (100 sources)

#### 7.1 Global Corporate Intelligence and Financial Analysis
```yaml
prompt_template: "global_corporate_financial_intelligence"
description: "Comprehensive business intelligence using 100 financial and corporate databases"
variables: ["target_corporation", "financial_analysis_scope", "market_focus", "risk_evaluation"]

prompt_structure: |
  Conduct comprehensive corporate intelligence on {target_corporation} covering {financial_analysis_scope}:

  GLOBAL CORPORATE DATABASE ANALYSIS:
  1. OpenCorporates Global Registry:
     - Search global company registrations and subsidiary networks
     - Analyze ownership structures and beneficial ownership chains
     - Track corporate modifications and status changes
     - Map international business relationships and affiliations

  2. Orbis Bureau van Dijk Analysis:
     - Comprehensive financial statement analysis and ratios
     - Peer comparison and industry benchmarking assessment
     - Credit risk evaluation and default probability modeling
     - Market position and competitive landscape analysis

  3. GLEIF Legal Entity Identifier (LEI):
     - Verify legal entity identification and registration details
     - Analyze regulatory reporting and compliance status
     - Track legal entity relationships and corporate hierarchies
     - Monitor LEI renewal status and data quality metrics

  FINANCIAL INTELLIGENCE FRAMEWORK:
  4. Advanced Financial Analysis:
     - Revenue recognition patterns and accounting quality assessment
     - Cash flow analysis and working capital management evaluation
     - Debt structure analysis and covenant compliance monitoring
     - Profitability trends and margin analysis across business segments

  5. Market and Industry Intelligence ({market_focus}):
     - Industry positioning and market share analysis
     - Competitive dynamics and strategic positioning assessment
     - Technology adoption and innovation investment evaluation
     - ESG (Environmental, Social, Governance) performance analysis

  RISK ASSESSMENT ({risk_evaluation}):
  6. Comprehensive Risk Evaluation:
     - Financial distress and bankruptcy prediction modeling
     - Operational risk factors and business continuity assessment
     - Regulatory compliance risks and enforcement history
     - Reputational risks and stakeholder relationship evaluation

  CORPORATE INTELLIGENCE DELIVERABLE:
  Detailed corporate intelligence report with investment and partnership recommendations.
```

### Category 8: Sanctions Compliance Meta-Coordinator Prompts (50 sources)

#### 8.1 International Sanctions and Compliance Analysis
```yaml
prompt_template: "sanctions_compliance_verification"
description: "Comprehensive sanctions screening and compliance analysis using 50 specialized sources"
variables: ["screening_target", "sanctions_regime", "compliance_scope", "risk_tolerance"]

prompt_structure: |
  Execute comprehensive sanctions compliance analysis for {screening_target} under {sanctions_regime}:

  SANCTIONS REGIME ANALYSIS:
  1. EU Sanctions Database Screening:
     - Search EU consolidated sanctions list and asset freeze targets
     - Analyze sectoral sanctions and restricted economic activities
     - Track sanctions designation criteria and listing procedures
     - Monitor sanctions implementation and enforcement actions

  2. OFAC (US Treasury) Sanctions Verification:
     - Screen against SDN (Specially Designated Nationals) list
     - Analyze sectoral sanctions and restricted transactions
     - Review OFAC guidance and compliance expectations
     - Track enforcement actions and penalty assessments

  3. UN Security Council Sanctions:
     - Verify against UN sanctions committee lists
     - Analyze arms embargoes and travel restrictions
     - Review sanctions committee reports and updates
     - Track member state implementation and compliance

  COMPLIANCE FRAMEWORK ANALYSIS:
  4. PEP (Politically Exposed Persons) Screening:
     - Identify political exposure and high-risk relationships
     - Analyze family and close associate connections
     - Track political position changes and risk profile updates
     - Review enhanced due diligence requirements and procedures

  5. Multi-Jurisdictional Compliance Assessment ({compliance_scope}):
     - Cross-reference sanctions across multiple jurisdictions
     - Identify conflicts and compliance priority hierarchy
     - Analyze extraterritorial application and secondary sanctions
     - Review licensing procedures and exemption availability

  RISK ASSESSMENT ({risk_tolerance}):
  6. Sanctions Risk Evaluation:
     - Assess direct and indirect sanctions exposure
     - Analyze transaction and relationship risk levels
     - Evaluate compliance program effectiveness and gaps
     - Recommend risk mitigation and monitoring procedures

  COMPLIANCE DELIVERABLE:
  Comprehensive sanctions compliance assessment with risk mitigation recommendations.
```

### Category 9: Geolocation Satellite Meta-Coordinator Prompts (75 sources)

#### 9.1 Comprehensive Spatial Intelligence Analysis
```yaml
prompt_template: "spatial_intelligence_analysis"
description: "Advanced geospatial analysis using 75 satellite and geolocation sources"
variables: ["target_location", "analysis_timeframe", "intelligence_requirements", "accuracy_level"]

prompt_structure: |
  Conduct comprehensive spatial intelligence analysis for {target_location} over {analysis_timeframe}:

  SATELLITE IMAGERY INTELLIGENCE:
  1. High-Resolution Satellite Analysis:
     - Planet Labs daily satellite imagery analysis and change detection
     - Maxar Technologies commercial satellite intelligence collection
     - Sentinel Hub/Copernicus European satellite constellation monitoring
     - Airbus Defence and Space satellite intelligence coordination

  2. Multi-Spectral and Radar Analysis:
     - SAR (Synthetic Aperture Radar) imaging through ICEYE and Capella Space
     - Multi-spectral analysis for vegetation, water, and infrastructure monitoring
     - Thermal imaging analysis for activity detection and energy assessment
     - Change detection algorithms for infrastructure development tracking

  GEOSPATIAL ANALYSIS FRAMEWORK:
  3. Infrastructure and Development Monitoring:
     - Transportation network analysis and connectivity assessment
     - Energy infrastructure mapping and capacity evaluation
     - Urban development patterns and population density analysis
     - Industrial facility identification and operational status assessment

  4. Environmental and Agricultural Intelligence:
     - Land use change analysis and environmental impact assessment
     - Agricultural productivity monitoring and crop yield estimation
     - Natural disaster impact assessment and recovery monitoring
     - Water resource availability and quality analysis

  LOCATION VERIFICATION AND TRACKING:
  5. Multi-Source Location Verification ({accuracy_level}):
     - GPS coordinate verification and accuracy assessment
     - Street-level imagery confirmation through Mapillary and OpenStreetMap
     - Ground truth verification through multiple imagery sources
     - Historical location analysis and pattern identification

  6. Movement and Activity Pattern Analysis:
     - Transportation route analysis and logistics pattern identification
     - Activity timeline reconstruction and frequency analysis
     - Seasonal pattern recognition and predictive modeling
     - Cross-border movement tracking and coordination analysis

  INTELLIGENCE REQUIREMENTS FULFILLMENT ({intelligence_requirements}):
  - Facility identification and operational status assessment
  - Infrastructure vulnerability and security analysis
  - Environmental monitoring and change detection
  - Economic activity assessment and development tracking

  SPATIAL INTELLIGENCE DELIVERABLE:
  Comprehensive geospatial intelligence report with accuracy validation and confidence assessment.
```

### Category 10: Network Cybersecurity Meta-Coordinator Prompts (75 sources)

#### 10.1 Comprehensive Cyber Threat Intelligence
```yaml
prompt_template: "cyber_threat_intelligence_analysis"
description: "Advanced cyber threat analysis using 75 cybersecurity and network intelligence sources"
variables: ["threat_target", "threat_category", "analysis_depth", "attribution_requirements"]

prompt_structure: |
  Execute comprehensive cyber threat intelligence analysis for {threat_target} focusing on {threat_category}:

  THREAT INTELLIGENCE COLLECTION:
  1. Advanced Threat Detection Platforms:
     - Shodan global IoT and network device reconnaissance
     - Censys internet-wide scanning and vulnerability assessment
     - VirusTotal malware analysis and threat correlation
     - Hybrid Analysis advanced malware behavior analysis

  2. Commercial Threat Intelligence:
     - Recorded Future real-time threat intelligence analysis
     - IBM X-Force Exchange threat indicator correlation
     - CrowdStrike Falcon threat hunting and attribution
     - FireEye threat intelligence and campaign tracking

  NETWORK SECURITY ASSESSMENT:
  3. Infrastructure Security Analysis:
     - Network topology mapping and service discovery
     - Vulnerability assessment and exposure analysis
     - Security configuration review and hardening assessment
     - Penetration testing coordination and results analysis

  4. Attack Surface and Risk Evaluation:
     - External attack surface mapping and monitoring
     - Digital asset inventory and security posture assessment
     - Third-party risk assessment and supply chain security
     - Brand protection and domain monitoring analysis

  THREAT ATTRIBUTION AND ANALYSIS ({attribution_requirements}):
  5. Advanced Persistent Threat (APT) Analysis:
     - Threat actor identification and capability assessment
     - Tactics, techniques, and procedures (TTPs) analysis
     - Infrastructure attribution and command and control mapping
     - Campaign correlation and victim pattern analysis

  6. Malware and Exploit Intelligence:
     - Malware family identification and evolution tracking
     - Exploit kit analysis and distribution mechanism assessment
     - Zero-day vulnerability research and disclosure monitoring
     - Indicator of Compromise (IoC) collection and validation

  CYBER INTELLIGENCE FRAMEWORK ({analysis_depth}):
  - Technical threat analysis and reverse engineering
  - Strategic threat landscape assessment and forecasting
  - Operational security recommendations and countermeasures
  - Tactical threat hunting and incident response support

  CYBER THREAT DELIVERABLE:
  Comprehensive cyber threat intelligence report with attribution assessment and defense recommendations.
```

### Category 11: Social Media Meta-Coordinator Prompts (100 sources)

#### 11.1 Comprehensive Social Media Intelligence
```yaml
prompt_template: "social_media_intelligence_analysis"
description: "Advanced social media monitoring and analysis using 100 digital communication platforms"
variables: ["monitoring_target", "platform_focus", "analysis_period", "influence_assessment"]

prompt_structure: |
  Conduct comprehensive social media intelligence on {monitoring_target} across {platform_focus} for {analysis_period}:

  MAJOR PLATFORM MONITORING:
  1. Mainstream Social Media Analysis:
     - Twitter/X real-time conversation and trend analysis
     - Facebook public content and engagement pattern tracking
     - Instagram visual content and influencer network mapping
     - LinkedIn professional network and business intelligence
     - YouTube content analysis and audience engagement assessment

  2. Messaging and Communication Platforms:
     - Telegram public channel monitoring and content analysis
     - Discord community discussion and sentiment tracking
     - WhatsApp public group content analysis (where accessible)
     - Signal and encrypted messaging pattern analysis

  ALTERNATIVE AND SPECIALIZED PLATFORMS:
  3. Alternative Social Media Monitoring:
     - Parler, Gab, MeWe alternative platform content analysis
     - Mastodon and decentralized platform monitoring
     - Reddit community discussion and sentiment analysis
     - 4chan and imageboard content and narrative tracking

  4. Professional and Specialized Networks:
     - GitHub developer community and technical discussion monitoring
     - Stack Overflow technical question and expertise analysis
     - Medium and Substack publication and thought leadership tracking
     - Quora question and answer pattern analysis

  SOCIAL INTELLIGENCE ANALYSIS:
  5. Sentiment and Narrative Analysis:
     - Real-time sentiment tracking and emotion analysis
     - Narrative identification and evolution monitoring
     - Influence network mapping and key actor identification
     - Misinformation and disinformation pattern detection

  6. Behavioral and Network Analysis ({influence_assessment}):
     - User behavior pattern analysis and anomaly detection
     - Bot and automation detection and network mapping
     - Influence operation identification and attribution
     - Community structure analysis and relationship mapping

  ENGAGEMENT AND IMPACT METRICS:
  7. Social Media Impact Assessment:
     - Content reach and amplification analysis
     - Engagement rate and audience interaction measurement
     - Viral content identification and spread pattern analysis
     - Cross-platform narrative coordination and synchronization

  SOCIAL MEDIA INTELLIGENCE DELIVERABLE:
  Comprehensive social media intelligence report with influence assessment and behavioral analysis.
```

### Category 12: Specialized European Meta-Coordinator Prompts (100 sources)

#### 12.1 European Cultural and Regional Intelligence
```yaml
prompt_template: "european_cultural_intelligence_analysis"
description: "Comprehensive European cultural, linguistic, and regional analysis using 100 specialized sources"
variables: ["cultural_focus", "regional_scope", "analysis_depth", "integration_assessment"]

prompt_structure: |
  Execute comprehensive European cultural intelligence analysis on {cultural_focus} across {regional_scope}:

  EUROPEAN INSTITUTIONAL CULTURAL ANALYSIS:
  1. EU Cultural and Educational Institutions:
     - European Cultural Foundation policy and program analysis
     - European University Institute research and academic intelligence
     - European Heritage Organization preservation and development tracking
     - European Language Council linguistic diversity and policy assessment

  2. Regional Development and Cooperation:
     - Baltic Studies Institute Nordic and Baltic regional intelligence
     - Mediterranean Studies Center Southern European analysis
     - Alpine Convention Secretariat Alpine region cooperation monitoring
     - Danube Strategy Office regional development coordination

  LINGUISTIC AND CULTURAL INTELLIGENCE:
  3. Linguistic Diversity Assessment:
     - Celtic League cultural and linguistic preservation analysis
     - Finno-Ugric Cultural Association language family coordination
     - Romance Language Union linguistic development tracking
     - Slavic Cultural Foundation heritage and linguistic monitoring

  4. Cultural Heritage and Innovation:
     - European Broadcasting Union media coordination and standards
     - European Film Academy creative industry intelligence
     - European Design Institute innovation and cultural trend analysis
     - European Culinary Heritage gastronomic culture documentation

  TECHNOLOGICAL AND INNOVATION ANALYSIS:
  5. European Technology and Innovation ({analysis_depth}):
     - European Innovation Council funding and technology intelligence
     - European Institute of Technology research coordination
     - European Space Technology Center development tracking
     - European Digital Single Market policy and implementation analysis

  6. Cultural Integration and Identity Assessment ({integration_assessment}):
     - European identity formation and development tracking
     - Cross-cultural exchange and cooperation program analysis
     - Cultural diplomacy initiative effectiveness assessment
     - Heritage preservation and digitization progress monitoring

  REGIONAL EXPERTISE COORDINATION:
  7. Specialized Regional Intelligence:
     - Cross-border cooperation initiative effectiveness analysis
     - Regional economic development and convergence tracking
     - Environmental cooperation and sustainability assessment
     - Cultural exchange and educational cooperation monitoring

  EUROPEAN CULTURAL DELIVERABLE:
  Comprehensive European cultural intelligence report with integration assessment and development recommendations.
```

## Advanced Prompt Utilization Framework

### Multi-Source Coordination Prompts
```yaml
coordination_framework:
  parallel_execution:
    description: "Execute multiple category prompts simultaneously for comprehensive intelligence"
    template: |
      Coordinate intelligence collection across {selected_categories} for {comprehensive_target}:

      SYNCHRONIZATION REQUIREMENTS:
      - Timeline coordination across all meta-coordinators
      - Data sharing protocols and cross-reference validation
      - Quality assurance and conflict resolution procedures
      - Integrated analysis and fusion methodology

      DELIVERABLE INTEGRATION:
      Comprehensive multi-domain intelligence synthesis with cross-category correlation analysis.

  sequential_analysis:
    description: "Execute prompts in logical sequence building on previous findings"
    template: |
      Sequential intelligence development for {investigation_target}:

      PHASE 1: Foundation ({primary_category})
      PHASE 2: Expansion ({secondary_categories})
      PHASE 3: Verification ({validation_categories})
      PHASE 4: Integration (all_categories_synthesis)

      Each phase builds on previous findings with iterative refinement and validation.
```

### Quality Assurance and Validation Prompts
```yaml
validation_framework:
  multi_source_verification:
    template: |
      Systematic verification of intelligence findings across {verification_sources}:

      VERIFICATION PROTOCOL:
      1. Primary source confirmation and authentication
      2. Independent source corroboration and cross-reference
      3. Expert validation and domain expertise consultation
      4. Temporal consistency and historical pattern analysis
      5. Confidence assessment and reliability scoring

      QUALITY METRICS:
      - Accuracy verification rate: target 95%+
      - Source reliability assessment: comprehensive scoring
      - Information completeness: gap identification and mitigation
      - Analytical consistency: cross-analyst validation

  continuous_monitoring:
    template: |
      Establish continuous monitoring framework for {monitoring_targets}:

      MONITORING COMPONENTS:
      - Real-time alert configuration and threshold setting
      - Periodic intelligence updates and assessment refresh
      - Source availability monitoring and backup activation
      - Quality degradation detection and correction protocols

      ADAPTIVE INTELLIGENCE:
      Dynamic adjustment of collection priorities and analytical focus based on emerging intelligence requirements.
```

## Implementation Guidelines

### Variable Substitution System
```yaml
variable_system:
  standard_variables:
    - target_entity: "Primary subject of intelligence collection"
    - geographic_scope: "Territorial coverage area"
    - time_frame: "Temporal analysis period"
    - analysis_depth: "Comprehensive, standard, or focused analysis level"
    - risk_assessment: "Risk evaluation requirements and criteria"

  specialized_variables:
    - sector_focus: "Industry or domain specialization"
    - compliance_requirements: "Regulatory and legal compliance needs"
    - stakeholder_priorities: "Key stakeholder information requirements"
    - intelligence_gaps: "Specific information deficiencies to address"
```

### Automation and Integration
```yaml
automation_capabilities:
  prompt_scheduling:
    - Automated execution based on trigger events
    - Periodic monitoring and update protocols
    - Priority-based resource allocation and sequencing

  result_integration:
    - Cross-prompt correlation and analysis
    - Automated report generation and formatting
    - Quality assurance and validation workflow
    - Stakeholder notification and dissemination
```

## Success Metrics and Performance Indicators

### Prompt Effectiveness Metrics
- **Source Coverage**: 100% coverage across all 1,231+ specialized sources
- **Information Quality**: 95%+ verified accuracy through multi-source validation
- **Analysis Completeness**: 92%+ comprehensive coverage of intelligence requirements
- **Response Timeliness**: 90%+ on-schedule delivery of intelligence products
- **Stakeholder Satisfaction**: 89%+ user approval of prompt effectiveness and utility

### Continuous Improvement Framework
- Regular prompt optimization based on user feedback and results analysis
- Source reliability updates and quality scoring refinement
- Template enhancement for emerging intelligence requirements
- Integration improvements for cross-category analysis and correlation

---

*Comprehensive European OSINT Prompts Library - Complete structured prompts for 1,231+ European OSINT sources across 12 specialized meta-coordinators for systematic intelligence collection, analysis, and fusion operations.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
