+++
title = "Systematic Global OSINT Collection Prompts"
description = "Platform prompt from .claude/prompts"
weight = 100

[extra]
category = "osint"
prompt_type = "system"
tags = ["investigation", "security", "osint"]
source = ".claude/prompts"
source_file = ".claude/prompts/systematic-global-osint-collection.md"
provider = "any"
variables = ["company_name", "compliance_standard", "domain_name", "email_address", "geographic_focus", "ip_address", "output_format", "person_name", "risk_threshold", "search_scope"]
complexity = "advanced"
stability = "stable"
token_estimate = 7008
use_cases = ["OSINT intelligence collection", "Threat analysis", "Email intelligence gathering", "Risk assessment", "Compliance verification"]
related_prompts = ["comprehensive-european-osint-prompts-library", "osint-intelligence-development", "ultimate-claude-code-prompt", "global-osint-operational-patterns", "monetization-roi-calculation-fragment"]
output_type = "object"
output_properties = {"confidence_score": "number", "findings": "array", "risk_assessment": "object", "sources_used": "array"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Prompt Library Metadata
```yaml
name: "Systematic Global OSINT Collection Prompts"
type: "comprehensive-prompts-library"
category: "OSINT Intelligence"
domain: "Global Intelligence Collection"
version: "1.0.0"
created: "2025-09-27"
updated: "2025-09-27"
author: "Claude (Anthropic)"
description: "Comprehensive prompts library for systematic intelligence collection across 1000+ global OSINT sources, integrated with European OSINT ecosystem for complete global coverage"
tags: ["OSINT", "global-intelligence", "systematic-collection", "comprehensive-prompts", "multi-source-analysis", "intelligence-fusion"]
complexity: "supreme"
priority: "critical"
status: "operational"
classification: "professional-osint"
target_audience: ["OSINT analysts", "intelligence coordinators", "global investigators", "research specialists", "intelligence operations"]
source_integration:
  - "european_osint_ecosystem: 1,231 sources"
  - "global_essential_tools: 500 sources"
  - "hidden_gems_collection: 500 sources"
  - "specialized_platforms: 300+ additional sources"
total_coverage: "2,500+ specialized OSINT sources"
automation_level: "fully-structured with AI coordination"
customization_support: "dynamic variable injection and adaptation"
quality_assurance: "multi-layer validation and verification protocols"
integration_points: ["European OSINT Supreme Command", "Global OSINT Source Coordinator", "PrismaticPlatform.IntelligenceFusion"]
```

## Library Overview

This comprehensive prompts library provides structured, systematic approaches for conducting intelligence operations across 2,500+ OSINT sources, combining the European OSINT ecosystem (1,231 sources) with global essential tools (500 sources) and hidden gems collection (500+ sources) for unprecedented global intelligence coverage.

## Tier 1: Comprehensive Entity Intelligence Collection

### 1.1 Global Corporate Intelligence Prompt
```yaml
prompt_template: "global_corporate_intelligence_comprehensive"
description: "Complete corporate intelligence across global and European sources"
variables: ["target_corporation", "geographic_scope", "analysis_depth", "compliance_requirements"]

prompt_structure: |
  Execute comprehensive global corporate intelligence on {target_corporation} across {geographic_scope}:

  TIER 1: FOUNDATION CORPORATE SOURCES
  1. Global Corporate Databases:
     - OpenCorporates: Global company registration and ownership structure analysis
     - Crunchbase: Startup ecosystem, funding rounds, investor relationships
     - Companies House (UK): Official UK corporate registry and filing analysis
     - SEC EDGAR (US): Public company filings, insider trading, beneficial ownership
     - Orbis Bureau van Dijk: Global company intelligence and financial analysis

  2. European Corporate Integration:
     - Business Financial Meta-Coordinator: European corporate network analysis
     - National Sources Meta-Coordinator: European registry cross-reference
     - EU Institutions Meta-Coordinator: EU regulatory and policy implications

  TIER 2: FINANCIAL INTELLIGENCE PLATFORMS
  3. Financial Market Analysis:
     - Bloomberg Terminal: Real-time financial data and market intelligence
     - Yahoo Finance: Stock data, financial news, company profiles
     - Morningstar: Investment research and fund analysis
     - Seeking Alpha: Investment analysis and earnings transcripts
     - Google Finance: Financial data aggregation and analysis

  4. European Financial Intelligence:
     - European Central Bank: Monetary policy and financial stability data
     - Eurostat: Economic indicators and statistical analysis
     - National financial authorities: Country-specific financial intelligence

  TIER 3: INTELLECTUAL PROPERTY ANALYSIS
  5. Patent and IP Intelligence:
     - Google Patents: Global patent search and analysis
     - USPTO: US patent and trademark database
     - Espacenet: European patent database
     - WIPO Global Brand Database: International trademark registrations
     - Lens.org: Patent analytics and innovation landscape

  TIER 4: PROFESSIONAL NETWORKS AND RELATIONSHIPS
  6. Professional Network Analysis:
     - LinkedIn: Professional networking and company insights
     - XING: European professional networking
     - AngelList: Startup ecosystem and investor database
     - GitHub: Developer portfolios and technical contributions
     - Behance: Creative portfolios and design networks

  TIER 5: INDUSTRY AND MARKET INTELLIGENCE
  7. Industry Analysis Platforms:
     - IBISWorld: Industry research and market analysis
     - Euromonitor: Market research and consumer analysis
     - Statista: Market data and industry statistics
     - Grand View Research: Market research reports
     - Technavio: Technology market research

  ANALYTICAL FRAMEWORK ({analysis_depth}):
  8. Multi-Source Intelligence Fusion:
     - Corporate structure and ownership analysis
     - Financial health and performance assessment
     - Market position and competitive landscape
     - Regulatory compliance and risk evaluation
     - Innovation capabilities and IP portfolio analysis
     - Key personnel and management assessment
     - Business relationships and network mapping

  QUALITY ASSURANCE PROTOCOL:
  9. Verification and Validation:
     - Cross-platform entity resolution and verification
     - Financial data consistency validation across sources
     - Regulatory filing accuracy confirmation
     - Expert analyst review and validation
     - Confidence scoring and reliability assessment

  COMPLIANCE CONSIDERATIONS ({compliance_requirements}):
  10. Regulatory and Privacy Compliance:
      - Data privacy regulation compliance (GDPR, CCPA)
      - Corporate information usage compliance
      - Financial data protection protocols
      - Cross-border data transfer compliance

  DELIVERABLE REQUIREMENTS:
  Generate comprehensive corporate intelligence report with:
  - Executive summary with key findings and risk assessment
  - Detailed corporate profile and structure analysis
  - Financial intelligence and performance evaluation
  - Market position and competitive analysis
  - Regulatory compliance and risk assessment
  - Relationship network and business intelligence
  - Intellectual property and innovation analysis
  - Recommendations and monitoring requirements
```

### 1.2 Global Person Intelligence Prompt
```yaml
prompt_template: "global_person_intelligence_comprehensive"
description: "Complete person intelligence across social media, professional, and public sources"
variables: ["target_person", "investigation_scope", "privacy_compliance", "verification_level"]

prompt_structure: |
  Conduct comprehensive global person intelligence on {target_person} with {investigation_scope}:

  TIER 1: SOCIAL MEDIA AND DIGITAL FOOTPRINT
  1. Major Social Platforms:
     - Facebook: Social networking, personal connections, activity patterns
     - Instagram: Photo sharing, location data, lifestyle analysis
     - Twitter/X: Microblogging, opinions, network connections
     - LinkedIn: Professional networking, career history, business connections
     - YouTube: Video content, interests, subscriber networks
     - TikTok: Short video content, trends, demographic analysis

  2. Social Media Intelligence Coordination:
     - Social Media Meta-Coordinator: European social platform monitoring
     - Alternative platforms: Regional and specialized social networks
     - Messaging platforms: Telegram, WhatsApp, Signal (public channels)

  TIER 2: PEOPLE SEARCH AND CONTACT DISCOVERY
  3. People Search Engines:
     - Pipl: Deep web people search and aggregation
     - Spokeo: Social network aggregator and contact information
     - WhitePages: Phone and address directory services
     - TruePeopleSearch: Free people finder and background information
     - FastPeopleSearch: People search and location services

  4. Email and Contact Intelligence:
     - Hunter.io: Email finder and verification
     - RocketReach: Contact discovery and professional information
     - EmailRep: Email reputation and breach analysis
     - Have I Been Pwned: Data breach notification and verification
     - DeHashed: Comprehensive breach database search

  TIER 3: PROFESSIONAL AND CAREER INTELLIGENCE
  5. Professional Networks:
     - LinkedIn: Career history, professional connections, endorsements
     - XING: European professional networking
     - AngelList: Startup ecosystem involvement
     - GitHub: Technical contributions and coding activity
     - Stack Overflow: Programming expertise and community participation

  6. Academic and Research Networks:
     - Google Scholar: Academic publications and citations
     - ResearchGate: Academic networking and research collaboration
     - ORCID: Researcher identification and publication tracking
     - Academia.edu: Academic platform and paper sharing

  TIER 4: PUBLIC RECORDS AND GOVERNMENT SOURCES
  7. Government and Legal Records:
     - PACER: Federal court records (US)
     - Property records: Real estate ownership and transactions
     - Business registrations: Corporate officer appointments
     - Professional licensing: Industry-specific license verification
     - Voter registration: Electoral participation records

  8. European Public Records Integration:
     - National Sources Meta-Coordinator: European government records
     - EU Institutions Meta-Coordinator: EU-related positions and roles
     - European legal databases: Court records and legal proceedings

  TIER 5: SPECIALIZED INTELLIGENCE SOURCES
  9. Financial and Business Intelligence:
     - SEC filings: Corporate officer and insider information
     - Patent databases: Inventor and applicant records
     - Trademark registrations: Business and IP ownership
     - Corporate databases: Executive and board positions

  10. Geographic and Location Intelligence:
      - Geolocation Satellite Meta-Coordinator: Location pattern analysis
      - Property records: Real estate ownership and history
      - Vehicle registrations: Transportation asset ownership
      - Travel and logistics: Transportation pattern analysis

  ANALYTICAL FRAMEWORK ({verification_level}):
  11. Cross-Platform Person Verification:
      - Identity verification across multiple platforms
      - Timeline consistency analysis
      - Location pattern verification
      - Social network validation
      - Professional history confirmation
      - Contact information verification

  PRIVACY COMPLIANCE ({privacy_compliance}):
  12. Privacy and Legal Compliance:
      - Data protection regulation compliance
      - Personal information usage limitations
      - Consent and lawful basis verification
      - Data retention and deletion protocols
      - Cross-border data transfer compliance

  INTELLIGENCE DELIVERABLE:
  Comprehensive person intelligence profile including:
  - Identity verification and confirmation
  - Digital footprint and online presence analysis
  - Professional and career intelligence
  - Social network and relationship mapping
  - Financial and business intelligence
  - Geographic and location patterns
  - Risk assessment and verification confidence
  - Privacy compliance documentation
```

## Tier 2: Specialized Domain Intelligence Collection

### 2.1 Cybersecurity Threat Intelligence Prompt
```yaml
prompt_template: "cybersecurity_threat_intelligence_comprehensive"
description: "Complete cybersecurity threat analysis across global and European sources"
variables: ["threat_target", "threat_category", "attribution_requirements", "technical_depth"]

prompt_structure: |
  Execute comprehensive cybersecurity threat intelligence for {threat_target} focusing on {threat_category}:

  TIER 1: THREAT INTELLIGENCE PLATFORMS
  1. Primary Threat Intelligence Sources:
     - VirusTotal: Multi-engine malware analysis and file reputation
     - Hybrid Analysis: Advanced malware sandbox analysis
     - Shodan: Internet device search and vulnerability scanning
     - Censys: Internet scanning and certificate analysis
     - ZoomEye: Cybersecurity search and device discovery

  2. European Cybersecurity Coordination:
     - Network Cybersecurity Meta-Coordinator: European cyber threat landscape
     - European Security Services Meta-Coordinator: Law enforcement cyber intelligence
     - EU cybersecurity agencies: ENISA, CERT-EU threat intelligence

  TIER 2: MALWARE AND EXPLOIT ANALYSIS
  3. Malware Analysis Platforms:
     - Joe Sandbox: Automated malware analysis
     - Any.run: Interactive malware sandbox
     - Cuckoo Sandbox: Open source malware analysis
     - Intezer: Malware analysis and genetic classification
     - Cape Sandbox: Advanced malware analysis

  4. Vulnerability and Exploit Intelligence:
     - CVE Details: Common vulnerabilities and exposures database
     - NVD: National vulnerability database
     - Exploit-DB: Exploit database and security tools
     - Packet Storm: Security resources and exploits
     - Rapid7: Vulnerability management and assessment

  TIER 3: THREAT ACTOR AND INFRASTRUCTURE ANALYSIS
  5. Threat Intelligence Platforms:
     - MISP: Threat intelligence sharing platform
     - OpenCTI: Threat intelligence platform
     - ThreatCrowd: Threat intelligence search engine
     - ThreatMiner: Threat intelligence portal
     - Pulsedive: Community threat intelligence

  6. Infrastructure and Attribution Analysis:
     - SecurityTrails: DNS intelligence and passive DNS
     - DomainTools: Domain intelligence and WHOIS analysis
     - RiskIQ: Digital threat management platform
     - PassiveTotal: Infrastructure analysis and threat hunting
     - BGP analysis: Internet routing and infrastructure intelligence

  TIER 4: DARK WEB AND UNDERGROUND MONITORING
  7. Dark Web Intelligence:
     - Tor search engines: Ahmia, OnionLand, DarkSearch
     - Dark web monitoring: Underground forum analysis
     - Cryptocurrency tracking: Blockchain analysis and wallet tracking
     - Underground marketplace monitoring: Illegal service tracking

  TIER 5: SPECIALIZED CYBERSECURITY TOOLS
  8. Network Security Analysis:
     - Nmap: Network scanning and service discovery
     - Masscan: High-speed port scanning
     - Wireshark: Network protocol analysis
     - NetworkMiner: Network forensics and analysis

  9. Web Application Security:
     - Burp Suite: Web application security testing
     - OWASP ZAP: Web application scanner
     - Nikto: Web server scanner
     - SQLmap: SQL injection testing tool

  TECHNICAL ANALYSIS FRAMEWORK ({technical_depth}):
  10. Advanced Threat Analysis:
      - Malware family classification and evolution tracking
      - Tactics, techniques, and procedures (TTPs) analysis
      - Infrastructure attribution and command and control mapping
      - Campaign correlation and victim pattern analysis
      - Exploit kit analysis and distribution mechanism assessment

  ATTRIBUTION REQUIREMENTS ({attribution_requirements}):
  11. Threat Actor Attribution:
      - Technical attribution through infrastructure analysis
      - Behavioral attribution through TTP analysis
      - Linguistic attribution through communication analysis
      - Geographic attribution through infrastructure location
      - Temporal attribution through activity pattern analysis

  CYBERSECURITY DELIVERABLE:
  Comprehensive threat intelligence report including:
  - Threat overview and classification
  - Technical analysis and IOC extraction
  - Infrastructure analysis and attribution assessment
  - Campaign analysis and victim impact
  - Mitigation recommendations and countermeasures
  - Threat landscape context and future predictions
```

### 2.2 Geospatial Intelligence Comprehensive Prompt
```yaml
prompt_template: "geospatial_intelligence_comprehensive"
description: "Complete geospatial analysis across satellite, mapping, and location sources"
variables: ["target_location", "analysis_timeframe", "intelligence_requirements", "accuracy_standards"]

prompt_structure: |
  Conduct comprehensive geospatial intelligence analysis for {target_location} over {analysis_timeframe}:

  TIER 1: SATELLITE IMAGERY AND EARTH OBSERVATION
  1. High-Resolution Satellite Sources:
     - Google Earth: Historical and current satellite imagery
     - Planet Labs: Daily satellite imagery and change detection
     - Maxar: Commercial high-resolution satellite intelligence
     - Sentinel Hub: European satellite constellation data
     - NASA Worldview: Real-time Earth observation data

  2. European Geospatial Coordination:
     - Geolocation Satellite Meta-Coordinator: European satellite intelligence
     - Copernicus: EU Earth observation program
     - ESA Earth Online: European Space Agency satellite data

  TIER 2: MAPPING AND NAVIGATION PLATFORMS
  3. Mapping Services:
     - Google Maps: Street-level mapping and business information
     - OpenStreetMap: Collaborative mapping and geographic data
     - Bing Maps: Microsoft mapping with unique aerial imagery
     - HERE Maps: Professional mapping and location services
     - Yandex Maps: Russian mapping with Eastern European focus

  4. Specialized Mapping Tools:
     - Wikimapia: Collaborative geographic information
     - What3Words: Precise location addressing system
     - GeoNames: Geographic name database
     - Overpass Turbo: OpenStreetMap data extraction
     - Nominatim: Address lookup and geocoding

  TIER 3: TRANSPORTATION AND LOGISTICS INTELLIGENCE
  5. Aviation Tracking:
     - FlightRadar24: Real-time flight tracking
     - Plane Finder: Aircraft tracking and airport information
     - RadarBox: Flight tracking and aviation data
     - ADSBExchange: Community-driven aircraft tracking

  6. Maritime Intelligence:
     - MarineTraffic: Global ship tracking and port information
     - VesselFinder: Maritime vessel tracking platform
     - MyShipTracking: Ship location and voyage data
     - ShipSpotting: Vessel photography and identification

  TIER 4: ENVIRONMENTAL AND INFRASTRUCTURE MONITORING
  7. Environmental Intelligence:
     - NASA FIRMS: Fire detection and monitoring
     - Global Forest Watch: Deforestation and forest monitoring
     - AQI: Air quality monitoring and analysis
     - Windy: Weather and atmospheric visualization
     - Climate monitoring: Climate change and environmental data

  8. Infrastructure Analysis:
     - Critical infrastructure identification and monitoring
     - Transportation network analysis
     - Energy infrastructure mapping
     - Communication infrastructure assessment
     - Urban development pattern analysis

  TIER 5: SPECIALIZED GEOSPATIAL TOOLS
  9. Geolocation and Verification:
     - Image geolocation tools: EXIF analysis and location verification
     - Sun position calculators: Shadow analysis for time/location verification
     - Webcam networks: Real-time visual confirmation
     - Street view services: Ground-level imagery verification

  10. Historical and Temporal Analysis:
      - Historical satellite imagery comparison
      - Change detection algorithms and analysis
      - Temporal pattern recognition
      - Development timeline construction
      - Event chronology mapping

  ANALYTICAL FRAMEWORK ({intelligence_requirements}):
  11. Multi-Source Geospatial Analysis:
      - Location verification and coordinate validation
      - Infrastructure development and change analysis
      - Environmental impact and monitoring assessment
      - Transportation and logistics pattern analysis
      - Security and risk assessment
      - Economic activity and development tracking

  ACCURACY STANDARDS ({accuracy_standards}):
  12. Quality Assurance and Validation:
      - Multi-source location verification
      - Coordinate accuracy assessment
      - Temporal accuracy validation
      - Expert analyst verification
      - Confidence scoring and reliability assessment

  GEOSPATIAL DELIVERABLE:
  Comprehensive geospatial intelligence report including:
  - Location verification and coordinate analysis
  - Infrastructure assessment and development analysis
  - Environmental monitoring and impact evaluation
  - Transportation and logistics intelligence
  - Historical analysis and change detection
  - Risk assessment and security implications
  - Recommendations for continued monitoring
```

## Tier 3: Cross-Domain Intelligence Fusion Prompts

### 3.1 Multi-Domain Intelligence Synthesis Prompt
```yaml
prompt_template: "multi_domain_intelligence_synthesis"
description: "Comprehensive intelligence fusion across all domains and source categories"
variables: ["investigation_target", "fusion_scope", "correlation_requirements", "output_format"]

prompt_structure: |
  Execute comprehensive multi-domain intelligence synthesis for {investigation_target} across {fusion_scope}:

  DOMAIN 1: SEARCH AND DISCOVERY INTELLIGENCE
  1. Search Intelligence Platform Coordination:
     - Primary search engines: Google, Bing, Yandex, Baidu comprehensive search
     - Specialized platforms: Shodan, Censys internet intelligence
     - Academic sources: Google Scholar, JSTOR research intelligence
     - News and media: AllSides, Ground News media intelligence
     - Archive platforms: Wayback Machine historical intelligence

  DOMAIN 2: BUSINESS AND CORPORATE INTELLIGENCE
  2. Business Corporate Intelligence Coordination:
     - Global corporate databases: OpenCorporates, Crunchbase, SEC EDGAR
     - Financial platforms: Bloomberg, Yahoo Finance, Morningstar
     - Professional networks: LinkedIn, XING, AngelList
     - Industry intelligence: IBISWorld, Euromonitor, Statista
     - IP intelligence: Google Patents, USPTO, Espacenet

  DOMAIN 3: SOCIAL MEDIA AND PEOPLE INTELLIGENCE
  3. Social Media People Intelligence Coordination:
     - Major platforms: Facebook, Instagram, Twitter, LinkedIn, YouTube
     - People search: Pipl, Spokeo, WhitePages, TruePeopleSearch
     - Contact discovery: Hunter.io, RocketReach, EmailRep
     - Professional networks: GitHub, Stack Overflow, Behance
     - Messaging platforms: Telegram, Discord public channels

  DOMAIN 4: GEOSPATIAL AND LOCATION INTELLIGENCE
  4. Geospatial Location Intelligence Coordination:
     - Satellite imagery: Google Earth, Planet Labs, Maxar, Sentinel Hub
     - Mapping services: Google Maps, OpenStreetMap, Bing Maps
     - Transportation: FlightRadar24, MarineTraffic, transportation tracking
     - Environmental: NASA FIRMS, Global Forest Watch, environmental monitoring
     - Infrastructure: Critical infrastructure and development analysis

  DOMAIN 5: CYBERSECURITY AND THREAT INTELLIGENCE
  5. Cybersecurity Threat Intelligence Coordination:
     - Threat platforms: VirusTotal, Hybrid Analysis, malware analysis
     - Infrastructure: Shodan, Censys, SecurityTrails network intelligence
     - Vulnerability: CVE Details, NVD, Exploit-DB security intelligence
     - Dark web: Tor networks, underground monitoring
     - Network security: Nmap, Wireshark, network analysis tools

  EUROPEAN INTELLIGENCE INTEGRATION:
  6. European OSINT Ecosystem Coordination (1,231 sources):
     - EU Institutions Meta-Coordinator: Policy and regulatory intelligence
     - National Sources Meta-Coordinator: Government and official sources
     - European Periodicals Meta-Coordinator: Media and narrative analysis
     - European Security Services Meta-Coordinator: Law enforcement intelligence
     - All 12 European meta-coordinators: Comprehensive European coverage

  GLOBAL SPECIALIZED SOURCES:
  7. Hidden Gems and Specialized Platforms (500+ sources):
     - Regional specialists: Asian, Russian, Middle Eastern, Latin American platforms
     - Alternative search engines: Privacy-focused, specialized search
     - Dark web tools: Anonymous networks, underground monitoring
     - Mobile investigation: Mobile forensics, app analysis
     - Cryptocurrency: Blockchain analysis, wallet tracking
     - Communication analysis: Messaging, VoIP, encrypted communications

  CROSS-DOMAIN CORRELATION FRAMEWORK ({correlation_requirements}):
  8. Intelligence Fusion and Correlation:
     - Entity resolution across all domains and platforms
     - Temporal correlation and timeline construction
     - Geographic correlation and spatial analysis
     - Network relationship mapping across domains
     - Pattern recognition and anomaly detection
     - Confidence assessment and reliability scoring

  ANALYTICAL SYNTHESIS:
  9. Comprehensive Intelligence Analysis:
     - Multi-source verification and validation
     - Cross-domain pattern identification
     - Relationship network construction
     - Risk assessment and threat evaluation
     - Trend analysis and predictive assessment
     - Gap identification and additional collection requirements

  QUALITY ASSURANCE PROTOCOL:
  10. Multi-Layer Validation:
      - Source reliability and credibility assessment
      - Cross-platform verification and consistency checking
      - Expert analyst review and validation
      - Bias detection and mitigation
      - Confidence scoring and uncertainty quantification

  FUSION DELIVERABLE ({output_format}):
  Comprehensive multi-domain intelligence synthesis including:
  - Executive summary with key findings across all domains
  - Domain-specific intelligence summaries
  - Cross-domain correlation analysis and pattern identification
  - Entity relationship network mapping
  - Timeline and geographic correlation analysis
  - Risk assessment and threat evaluation
  - Intelligence gaps and collection recommendations
  - Confidence assessment and source reliability evaluation
  - Strategic implications and actionable intelligence
```

## Implementation Framework

### Prompt Execution Coordination
```yaml
execution_framework:
  parallel_execution:
    description: "Execute multiple domain prompts simultaneously for comprehensive coverage"
    coordination: "Global OSINT Source Coordinator orchestration"
    quality_assurance: "Multi-layer validation and verification protocols"

  sequential_analysis:
    description: "Build intelligence systematically from foundation to specialized analysis"
    methodology: "Tier-based approach from essential tools to hidden gems"
    validation: "Progressive verification and confidence building"

  adaptive_intelligence:
    description: "Dynamic adaptation based on emerging intelligence requirements"
    optimization: "Real-time source selection and query optimization"
    escalation: "Expert analyst integration for complex analysis"
```

### Quality Assurance Integration
```yaml
quality_framework:
  multi_source_verification:
    requirement: "Minimum 3 independent source verification for critical findings"
    methodology: "Cross-platform correlation and consistency analysis"
    validation: "Expert analyst review for complex intelligence products"

  confidence_assessment:
    scoring: "Numerical confidence scores based on source reliability and verification"
    uncertainty: "Explicit uncertainty quantification and bias identification"
    reliability: "Source credibility assessment and historical performance"

  continuous_improvement:
    feedback: "User feedback integration and prompt optimization"
    performance: "Success metrics tracking and methodology refinement"
    adaptation: "Emerging source integration and capability enhancement"
```

---

*Systematic Global OSINT Collection Prompts - Comprehensive prompts library for intelligence collection across 2,500+ OSINT sources combining European ecosystem with global essential tools and hidden gems for unprecedented global intelligence coverage.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
