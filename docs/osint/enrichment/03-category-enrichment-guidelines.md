# Category-Specific Enrichment Guidelines

**Classification**: COMPREHENSIVE INTELLIGENCE FRAMEWORK
**Operation**: EU OSINT SOURCE ENRICHMENT
**Authority**: OSINT Intelligence Operative
**Version**: 1.0.0
**Date**: 2025-10-01

## Executive Summary

This document provides specialized enrichment guidelines for each of the 10 OSINT categories, defining category-specific characteristics, common query patterns, data quality indicators, cross-reference validation methods, and category-specific legal considerations.

---

## Category 1: Government & Public Records

### Category Characteristics

**Source Types**:
- National government registries
- Regional/state government databases
- Municipal/local authority records
- Electoral registers
- Statistical offices
- Public procurement systems
- Government gazettes/official journals
- Freedom of information portals

**Primary Use Cases**:
- Verify official entity status
- Track government relationships
- Monitor regulatory compliance
- Identify public sector exposure
- Background verification

### Common Query Patterns

**Pattern 1: Entity Verification**
```
Query: Verify company registration status
Steps:
1. Search national business register by ID/name
2. Retrieve official extract with registration date
3. Verify current status (active, dissolved, liquidation)
4. Cross-check with tax authority registration
5. Confirm address with postal service database

Expected Result Format:
- Registration number (format varies by country)
- Legal status (active/inactive)
- Registration date
- Registered office address
- Legal form
```

**Pattern 2: Government Relationship Mapping**
```
Query: Identify government contracts for entity
Steps:
1. Search national procurement portal by contractor ID
2. Filter by date range (e.g., last 3 years)
3. Retrieve contract details (amounts, contracting authority)
4. Cross-reference with published financial statements
5. Calculate public sector revenue percentage

Expected Result Format:
- Contract list (date, authority, amount, description)
- Total contract value
- Contracting authority relationships
- Tender success rate
```

**Pattern 3: Regulatory Compliance Check**
```
Query: Verify industry-specific licenses/permits
Steps:
1. Identify required licenses for business activity
2. Search relevant regulatory authority database
3. Verify license status and validity dates
4. Check for violations or sanctions
5. Monitor license renewal status

Expected Result Format:
- License numbers and types
- Validity periods
- Issuing authority
- Compliance history
- Sanction records
```

### Data Quality Indicators

**High Quality Signals**:
- Digital-native data (not scanned documents)
- Real-time or daily updates
- Legally mandated publication
- Government authority verification
- Consistent cross-source data
- Machine-readable formats (JSON, XML, structured CSV)
- Official API availability
- Digital signatures or verification mechanisms

**Quality Warning Flags**:
- Scanned paper documents only
- Update frequency unclear or irregular
- Multiple conflicting versions
- No verification mechanism
- Significant data gaps or "Not available" fields
- Inconsistent formats across entries
- No contact information for data provider

### Cross-Reference Validation Methods

**Validation Method 1: Multi-Register Cross-Check**
```
Process:
1. Obtain entity ID from primary register (e.g., business register)
2. Search secondary registers using same ID:
   - Tax authority registry
   - Social security registration
   - Industry-specific licenses
3. Compare:
   - Legal name consistency
   - Address consistency
   - Activity description consistency
   - Status consistency (active/inactive)
4. Document discrepancies for investigation

Confidence Level:
- All sources match: High confidence (A1)
- Minor discrepancies (e.g., address format): Medium-high (A2)
- Significant discrepancies: Low confidence (C3), investigate further
```

**Validation Method 2: Temporal Consistency Check**
```
Process:
1. Identify registration/establishment date
2. Check for financial statements before this date (should not exist)
3. Verify first license/permit issuance after registration
4. Check government contract awards after registration
5. Validate chronological sequence of corporate events

Confidence Level:
- Logical temporal sequence: High confidence
- Temporal anomalies (e.g., contract before registration): Investigation required
```

**Validation Method 3: Geographic Verification**
```
Process:
1. Extract registered address from official register
2. Verify address exists in postal database
3. Check property ownership records (if accessible)
4. Validate with street view imagery (if available)
5. Cross-check with utility provider databases (if accessible)

Confidence Level:
- Address verified across multiple sources: High confidence
- Address not found in geographic databases: Medium-low confidence
```

### Category-Specific Legal Considerations

**Data Protection**:
- **Personal Data**: Government registers increasingly redact personal data (birth dates, personal addresses)
- **GDPR Compliance**: EU member states must balance transparency with privacy
- **Access Rights**: May require authentication (eID) for detailed information
- **Data Retention**: Government data typically retained indefinitely, but older records may not be digitized

**Terms of Use**:
- **Public Domain**: Most government data considered public domain or open data
- **Attribution**: May require source attribution
- **Commercial Use**: Generally permitted for government open data
- **Scraping**: May be technically prohibited even if data is public; check ToS
- **Bulk Download**: Often restricted; official data exports preferred

**Jurisdiction-Specific**:
- **Freedom of Information**: Strong FoI rights in Nordic countries, limited in some Eastern European countries
- **State Secrets**: Some government data classified as confidential (national security, commercial sensitivity)
- **Historical Records**: Archival laws may restrict access to older documents (30-100 year rules in some countries)

**Compliance Requirements**:
- **Legitimate Purpose**: Some jurisdictions require stating purpose for official extract requests
- **Data Minimization**: Only request data necessary for stated purpose
- **Onward Transfer**: Restrictions on sharing official extracts with third parties
- **Retention Limits**: May be required to delete data after investigation concludes

### Typical Source Metadata

**Essential Fields**:
```json
{
  "source_type": "government_register",
  "register_name": "Commercial Register",
  "register_authority": "Ministry of Justice",
  "coverage_scope": "National",
  "legal_basis": "Business Corporations Act 2012",
  "update_frequency": "real_time",
  "data_retention": "indefinite",
  "access_method": "web_interface_and_api",
  "authentication_required": false,
  "cost": "free_basic_paid_extracts",
  "api_documentation": "https://example.gov.cz/api-docs",
  "data_format": ["json", "xml", "pdf"],
  "language": "Czech",
  "temporal_coverage": "2000-present"
}
```

### Enrichment Checklist

Government & Public Records sources should document:

- [ ] Governing legislation (specific law, statute, regulation)
- [ ] Issuing authority (ministry, agency, department)
- [ ] Legal mandate for data publication
- [ ] Update frequency and mechanism
- [ ] Data verification procedures
- [ ] Appeal/correction process for erroneous data
- [ ] Access authentication requirements
- [ ] Cost structure (free/paid, extract fees)
- [ ] API availability and documentation
- [ ] Bulk download options
- [ ] Historical data availability
- [ ] Planned system upgrades or replacements
- [ ] Contact information for data quality issues
- [ ] Integration with EU-wide systems (BRIS, TED, etc.)

---

## Category 2: Business & Corporate Intelligence

### Category Characteristics

**Source Types**:
- Company registers (commercial, trade)
- Credit bureaus and risk databases
- Stock exchanges and securities regulators
- Industry associations
- Chambers of commerce
- Business directories
- Import/export databases
- Corporate filing systems
- Beneficial ownership registers

**Primary Use Cases**:
- Corporate due diligence
- Competitor analysis
- Supply chain mapping
- M&A target identification
- Credit risk assessment
- Beneficial ownership investigation

### Common Query Patterns

**Pattern 1: Corporate Due Diligence**
```
Query: Comprehensive company background check
Steps:
1. Obtain basic company information (register extract)
   - Legal name, ID number, status
   - Registered address
   - Date of incorporation
   - Legal form, registered capital
2. Analyze ownership structure
   - Shareholders (direct ownership)
   - Ultimate beneficial owners (UBO)
   - Parent company relationships
   - Subsidiary holdings
3. Identify key personnel
   - Directors, board members
   - Management team
   - Authorized signatories
4. Assess financial health
   - Latest financial statements
   - Revenue trends
   - Profitability ratios
   - Debt levels
5. Review legal history
   - Litigation records
   - Regulatory sanctions
   - Insolvency proceedings
   - Criminal records (company)
6. Evaluate market position
   - Industry classification
   - Competitive positioning
   - Market share estimates
   - Customer/supplier relationships

Expected Result: Comprehensive due diligence report (15-30 pages)
```

**Pattern 2: Beneficial Ownership Investigation**
```
Query: Identify ultimate beneficial owners (UBO)
Steps:
1. Search UBO register (if available, registration may be required)
2. Cross-reference with company register ownership data
3. Follow ownership chain through multiple layers:
   - Company A owns Company B (80%)
   - Company B owns Company C (60%)
   - Company C is target (effective control: 80% × 60% = 48%)
4. Identify natural persons with >25% ownership/control
5. Verify individual identities (name, birth date, address)
6. Check for nominee shareholders or complex structures
7. Cross-border ownership investigation (if applicable)

Expected Result: Ownership chain diagram with UBO identification
```

**Pattern 3: Supply Chain Intelligence**
```
Query: Map supplier/customer relationships
Steps:
1. Analyze import/export databases (if accessible)
2. Review public procurement contracts (as supplier)
3. Check company financial statement notes (major customers/suppliers)
4. Industry association membership analysis
5. Social media / LinkedIn relationship mapping
6. Trade show participation records
7. Patent/trademark co-ownership

Expected Result: Network diagram of business relationships
```

### Data Quality Indicators

**High Quality Signals (Business Data)**:
- Official register extracts with verification stamps
- Audited financial statements (certified by recognized auditors)
- Real-time stock exchange data (for listed companies)
- Credit bureau reports from major agencies (Dun & Bradstreet, Creditreform)
- Government-verified beneficial ownership data
- Court-confirmed ownership changes

**Quality Warning Flags**:
- Self-reported data without verification
- Significant delays in financial statement filing (>12 months)
- Unaudited or "compiled" financial statements (for large companies)
- Nominee directors/shareholders (indicating hidden ownership)
- Frequent company name or address changes
- Multiple dissolved companies with same directors/owners
- Circular ownership structures (Company A owns B, B owns A)

### Cross-Reference Validation Methods

**Validation Method 1: Multi-Source Ownership Verification**
```
Process:
1. Company Register: Official ownership structure
2. UBO Register: Ultimate beneficial owners
3. Financial Statements: Shareholder notes section
4. Stock Exchange: For listed companies
5. Media: Ownership change announcements
6. Chambers of Commerce: Registered ownership
7. Cross-border: Foreign company registers (for foreign owners)

Comparison Matrix:
| Source            | Owner A (%) | Owner B (%) | Match? |
|-------------------|-------------|-------------|--------|
| Company Register  | 60%         | 40%         | -      |
| Financial Statement | 60%       | 40%         | ✓      |
| UBO Register      | UBO-1       | UBO-2       | ✓      |

Confidence Assessment:
- All sources agree: A1 (high confidence)
- Minor discrepancies: A2 (usually reliable)
- Significant discrepancies: C3 (requires investigation)
```

**Validation Method 2: Financial Statement Consistency Check**
```
Process:
1. Compare reported revenue with:
   - Government tax filings (if accessible)
   - Public procurement revenue (if supplier)
   - Stock exchange disclosures (if listed)
   - Industry association statistics
2. Analyze financial ratios against industry benchmarks
3. Check revenue-to-employee ratio consistency
4. Verify asset values against property register (for real estate assets)
5. Cross-check debt levels with credit bureau data

Red Flags:
- Revenue discrepancies >10% between sources
- Impossible financial ratios (e.g., negative equity for years)
- Sudden unexplained revenue spikes or drops
- Asset values inconsistent with market reality
```

**Validation Method 3: Director/Management Verification**
```
Process:
1. Company Register: Official directors
2. LinkedIn: Professional profiles
3. Corporate website: "About Us" / "Management Team"
4. Media: Press releases, interviews
5. Industry events: Conference speaker listings
6. Academic: University affiliations, degrees
7. Government: Political connections, lobbying registration

Verification Checklist:
- Name consistency across sources
- Professional history logical (no time gaps)
- Educational credentials verifiable
- Multiple directorships (indicates experience or potential conflict)
- Criminal/insolvency history check (personal, if accessible)
```

### Category-Specific Legal Considerations

**Beneficial Ownership Transparency**:
- **EU 4th Anti-Money Laundering Directive**: Requires UBO registers
- **Access Restrictions**: Some countries limit UBO register access (post-ECJ ruling)
- **Verification Standards**: Self-reported UBO data, variable verification
- **Cross-Border**: UBO register interconnection systems developing

**Financial Statement Disclosure**:
- **EU Accounting Directive**: Defines disclosure requirements by company size
- **Exemptions**: Micro-entities may have limited disclosure requirements
- **Consolidated Statements**: Required for groups, but often only at parent level
- **Audit Requirements**: Vary by company size and country

**Credit Bureau Regulations**:
- **Consent Requirements**: May need consent for credit reports (varies by jurisdiction)
- **Data Accuracy**: Legal requirements for correcting inaccurate credit data
- **Retention Limits**: Negative information retention limits (e.g., 5-7 years)

**Competitive Intelligence Ethics**:
- **Legal**: Public data collection generally legal
- **Illegal**: Trade secret theft, trespass, misrepresentation
- **Ethical Gray Areas**: Pretexting, social engineering, dumpster diving

**Cross-Border M&A**:
- **CFIUS (US)**: Foreign investment restrictions for certain sectors
- **EU FDI Screening**: National security review mechanisms
- **Antitrust**: Pre-merger notifications required for large transactions

### Typical Source Metadata

**Essential Fields (Business Sources)**:
```json
{
  "source_type": "business_register",
  "register_name": "Commercial Register",
  "coverage_scope": "national_all_legal_entities",
  "entity_types": ["limited_liability", "joint_stock", "partnerships", "branches"],
  "data_fields": [
    "company_id", "legal_name", "legal_form", "registered_address",
    "registration_date", "status", "registered_capital",
    "ownership_structure", "directors", "authorized_signatories"
  ],
  "ubo_data_available": true,
  "ubo_access_restrictions": "registration_required",
  "financial_statements_available": true,
  "financial_statements_disclosure_rules": "size_based_exemptions",
  "historical_depth": "1991-present",
  "update_frequency": "real_time_5_day_legal_deadline",
  "api_available": true,
  "bulk_download": "paid_subscription",
  "verification_status": "government_verified",
  "cross_border_integration": "BRIS_participant"
}
```

### Enrichment Checklist

Business & Corporate Intelligence sources should document:

- [ ] Entity types covered (LLC, JSC, partnerships, sole traders, branches)
- [ ] Ownership data availability and depth (direct, indirect, UBO)
- [ ] Financial statement availability and disclosure requirements
- [ ] Historical data availability (how far back)
- [ ] Update frequency and data freshness guarantees
- [ ] Verification mechanisms (how is data validated)
- [ ] Cross-border entity tracking (branches, subsidiaries)
- [ ] Insolvency/bankruptcy data integration
- [ ] Credit risk data availability
- [ ] Industry classification system used (NACE, SIC, NAICS)
- [ ] Director/management data (current, historical)
- [ ] Shareholder change tracking
- [ ] API capabilities and documentation
- [ ] Bulk data access options
- [ ] Integration with other business intelligence platforms

---

## Category 3-10: Templates

(Similar detailed guidelines for remaining categories)

### Category 3: Legal & Court Systems

**Focus**: Court records, case law, litigation intelligence, legal precedents

### Category 4: Financial & Banking

**Focus**: Financial institutions, banking data, securities, investment intelligence

### Category 5: Property & Real Estate

**Focus**: Land registers, cadastres, property ownership, real estate transactions

### Category 6: Social Media & Online Presence

**Focus**: Social networks, professional platforms, online profiles, digital footprints

### Category 7: News & Media

**Focus**: News sources, media monitoring, press releases, journalistic investigations

### Category 8: Academic & Research

**Focus**: Universities, research institutions, scientific publications, patents

### Category 9: Technology & Infrastructure

**Focus**: Domain registration, IT infrastructure, cybersecurity, technology patents

### Category 10: Security & Defense

**Focus**: Defense databases, security clearances, export controls, sanctions lists

---

## Cross-Category Intelligence Fusion

### Multi-Category Investigation Patterns

**Pattern 1: Complete Corporate Investigation**
```
Categories Involved:
1. Business Register → Company structure
2. Government Records → Licenses, permits
3. Court Records → Litigation history
4. Property Register → Real estate assets
5. Media → Reputation intelligence
6. Social Media → Key personnel profiling

Fusion Process:
1. Start with business register (authoritative entity ID)
2. Use entity ID to search all other categories
3. Cross-reference dates, names, addresses across categories
4. Build comprehensive intelligence picture
5. Identify discrepancies or anomalies
6. Generate fusion report with confidence levels
```

**Pattern 2: Individual Background Investigation (Compliance with Privacy Laws)**
```
Categories Involved (Public Data Only):
1. Business Register → Ownership, directorships
2. Professional Networks (LinkedIn) → Career history
3. Academic → Educational credentials
4. Media → Public appearances, statements
5. Court Records → Legal proceedings (if public)
6. Social Media → Public posts only

Ethical Boundaries:
- Only public, legally accessible data
- No pretexting or social engineering
- Respect privacy settings
- No personal data scraping
- Compliance with GDPR data minimization
```

### Category Integration Matrix

| Primary Category | Complementary Categories | Integration Method | Use Case |
|------------------|--------------------------|-------------------|----------|
| Business Register | Financial, Court, Property, Government | Entity ID cross-reference | Due diligence |
| Court Records | Business Register, Media, Professional Networks | Name + case number | Litigation intelligence |
| Property Register | Business Register, Court (mortgages), Financial | Property ID + owner name | Asset investigation |
| Media | All categories | Named entity recognition (NER) | Reputation analysis |
| Social Media | Professional Networks, Media, Academic | Person name + organization | Personnel profiling |

---

## Enrichment Workflow Optimization

### Progressive Enrichment Strategy

**Level 1: Minimal Viable Enrichment** (30 min per source)
- Basic identification fields
- Primary access methods
- Basic legal framework
- Sample queries

**Level 2: Professional Enrichment** (2-3 hours per source)
- All Level 1 fields
- Comprehensive data coverage analysis
- Quality indicators
- Cross-reference methods
- Category-specific legal considerations
- Integration patterns

**Level 3: Comprehensive Enrichment** (5-8 hours per source)
- All Level 2 fields
- Detailed use case documentation
- Extensive practical examples
- Troubleshooting guides
- Advanced integration patterns
- Historical evolution analysis
- Future development tracking

### Quality Assurance Process

**Stage 1: Data Collection**
- Analyst completes enrichment template
- Documents all sources used for enrichment
- Captures screenshots/evidence where appropriate

**Stage 2: Technical Validation**
- URL validation (all links live and accessible)
- API testing (if API available)
- Query pattern verification (test sample queries)
- Data format validation

**Stage 3: Peer Review**
- Second analyst reviews enrichment
- Cross-checks facts against primary sources
- Validates legal/regulatory information
- Confirms use case practicality

**Stage 4: Quality Scoring**
- Calculate completeness score
- Assess accuracy (spot checks)
- Evaluate actionability
- Generate quality report

**Stage 5: Publication**
- Final review by senior analyst
- Integration into knowledge base
- Tagging and categorization
- Search index update

---

## Maintenance & Update Protocol

### Continuous Validation

**Automated Checks** (Daily):
- URL validation (broken link detection)
- API endpoint health checks
- Update frequency verification (last update date)

**Semi-Automated Checks** (Weekly):
- Sample query execution (verify results still valid)
- Data format consistency
- Authentication method validation

**Manual Checks** (Quarterly):
- Legal/regulatory framework review
- Access method verification
- Cost structure updates
- Quality re-assessment

**Comprehensive Review** (Annual):
- Full re-enrichment if significant changes
- User feedback incorporation
- Comparative analysis with alternative sources
- Strategic value re-assessment

### Change Management

**Trigger Events for Immediate Update**:
- Legal framework changes (new laws, regulations)
- Source system migration/upgrade
- Access method changes (authentication, payment)
- Data breach or security incident
- Source discontinuation announcement

**Update Process**:
1. Identify change trigger
2. Assess impact (minor correction vs. major update)
3. Update affected fields
4. Increment version number
5. Document change in change log
6. Notify affected users/systems

---

## Next Steps

**Immediate**:
- Complete enrichment guidelines for categories 3-10
- Develop prompt engineering framework for Claude API enrichment
- Create validation rubric with scoring matrix

**Short-term** (1-3 months):
- Train analyst team on enrichment methodology
- Begin systematic enrichment of high-priority sources
- Establish quality assurance workflow

**Medium-term** (3-6 months):
- Enrich 500-1000 sources to Level 2 (professional)
- Develop automated validation tools
- Build intelligence fusion workflows

**Long-term** (6-12 months):
- Complete enrichment of all 27,000 sources (Level 1 minimum)
- Achieve 5,000+ sources at Level 2 (professional)
- Achieve 1,000+ sources at Level 3 (comprehensive)

---

**Classification**: Comprehensive Intelligence Framework - Category Enrichment Guidelines
**Maintenance**: Quarterly updates, annual comprehensive review
**Owner**: OSINT Intelligence Operative

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
