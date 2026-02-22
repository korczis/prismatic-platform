+++
title = "🇨🇿 CZECH REPUBLIC PUBLIC DATA SOURCES DATABASE"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "czech", "investigation", "agent"]
source = ".claude/fragments"
source_file = ".claude/fragments/czech-public-data-sources.md"
provider = "any"
variables = ["company_name", "compliance_standard", "customization_notes", "czech_entity_ico", "integration_target", "ip_address", "person_name", "risk_threshold", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 2398
use_cases = ["Code snippet integration", "Reusable component", "Czech entity investigation", "Risk assessment", "Compliance verification"]
related_prompts = ["investigation-patterns", "investigation-methodology-detailed", "osint-prompts-library", "czech-registry-patterns", "advanced-osint-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Official Government Registries (Tier 1 Sources)

### Business & Commercial
1. **ARES** - ares.gov.cz - Administrative Register of Economic Subjects
2. **Justice.cz** - justice.cz - Commercial Register & Court Records
3. **ISIR** - isir.justice.cz - Insolvency Register
4. **Kurzy.cz Business Registry** - firmy.kurzy.cz - Company Database
5. **Czech Statistical Office** - czso.cz - Economic Statistics
6. **Financial Administration** - financnasprava.cz - Tax Information
7. **Czech National Bank** - cnb.cz - Financial Institution Register
8. **Czech Securities Commission** - cnb.cz/dohled-financni-trh - Securities Oversight

### Property & Real Estate
9. **ČÚZK Cadastre** - cuzk.gov.cz - Land Registry
10. **Nahlížení do KN** - nahlizenidokn.cuzk.cz - Cadastral Viewing
11. **ČÚZK Maps** - geoportal.cuzk.cz - Geographic Information
12. **Building Authority Register** - rsd.cz - Construction Permits
13. **Monument Care** - npu.cz - Protected Buildings Registry
14. **Environmental Information** - cenia.cz - Environmental Registry

### Legal & Court Systems
15. **Ministry of Justice** - justice.cz - Court Decisions
16. **Supreme Court** - nsoud.cz - Supreme Court Decisions
17. **Constitutional Court** - usoud.cz - Constitutional Decisions
18. **Supreme Administrative Court** - nssoud.cz - Administrative Law
19. **Enforcement Registry** - cepr.cz - Enforcement Proceedings
20. **Lawyer Registry** - cak.cz - Czech Bar Association
21. **Notary Registry** - nkcr.cz - Notary Chamber

### Public Procurement
22. **Public Procurement Register** - ves.gov.cz - Tender Information
23. **Economic Impact Register** - ehi.gov.cz - Economic Information
24. **Public Contract Register** - smlouvy.gov.cz - Government Contracts
25. **Subsidies Register** - cedr.mfcr.cz - EU Funds Database

## Regional & Municipal Sources (Tier 2)

### Prague (Praha)
26. **Prague.eu** - praha.eu - Municipal Information
27. **Prague Building Authority** - stavebni-urady.praha.eu
28. **Prague Transport** - pid.cz - Transport Information
29. **Prague Development** - iprpraha.cz - Urban Planning

### Brno
30. **Brno.cz** - brno.cz - Municipal Information
31. **Brno Building Permits** - brno.cz/stavebni-urady
32. **Brno Business** - businessbrno.cz - Economic Development

### Other Major Cities
33. **Ostrava.cz** - ostrava.cz - Municipal Information
34. **Plzen.eu** - plzen.eu - Municipal Information
35. **Liberec.cz** - liberec.cz - Municipal Information
36. **Hradec Kralove** - hradeckralove.org
37. **Ceske Budejovice** - c-budejovice.cz
38. **Pardubice** - pardubice.eu

## Professional & Industry Organizations

### Business Associations
39. **Chamber of Commerce** - komora.cz - Business Chamber
40. **Confederation of Industry** - spcr.cz - Industrial Association
41. **Association of Small Businesses** - amsp.cz - SME Association
42. **Czech Startup** - czechstartup.org - Startup Ecosystem
43. **Technology Platform** - tc.cz - Technology Companies

### Professional Bodies
44. **Engineering Chamber** - ckait.cz - Engineers Registry
45. **Architects Chamber** - cka.cz - Architects Registry
46. **Auditors Chamber** - kacr.cz - Auditors Registry
47. **Tax Advisors** - kdpcr.cz - Tax Advisor Registry
48. **Real Estate Agents** - rkkcr.cz - Real Estate Registry

## Financial & Banking

### Banking Sector
49. **Czech Banking Association** - cba.cz - Banking Information
50. **Bank Ratings** - cnb.cz/banky - Bank Supervision
51. **Credit Registry** - cbcb.cz - Credit Bureau
52. **Payment Systems** - cnb.cz/platebni-styk - Payment Information

### Investment & Securities
53. **Prague Stock Exchange** - pse.cz - Securities Trading
54. **Investment Companies** - akatcr.cz - Asset Management
55. **Pension Funds** - cnb.cz/penzijni-fondy - Pension Information
56. **Insurance Register** - cnb.cz/pojistovny - Insurance Companies

## Media & Information Services

### Business Media
57. **Hospodářské noviny** - hn.cz - Business News
58. **E15.cz** - e15.cz - Economic News
59. **Euro.cz** - euro.cz - Business Magazine
60. **Týden.cz** - tyden.cz - Weekly Magazine
61. **Lidové noviny** - lidovky.cz - National Newspaper
62. **Mladá fronta DNES** - idnes.cz - Daily News

### Specialized Databases
63. **Firmy.cz** - firmy.cz - Company Directory
64. **Zlaté stránky** - zlatestranky.cz - Business Directory
65. **Najisto.cz** - najisto.cz - Business Information
66. **Panorama.cz** - panorama.cz - Company Database
67. **Business Magazín** - businessmagazin.cz - Business Intelligence

## Academic & Research

### Universities
68. **Charles University** - cuni.cz - Academic Research
69. **Czech Technical University** - cvut.cz - Technical Research
70. **Masaryk University** - muni.cz - Social Research
71. **Brno University of Technology** - vutbr.cz - Engineering Research
72. **University of Economics** - vse.cz - Economic Research

### Research Institutes
73. **Czech Academy of Sciences** - cas.cz - Scientific Research
74. **Institute of Economics** - cerge-ei.cz - Economic Analysis
75. **Technology Agency** - tacr.cz - Innovation Research
76. **Industrial Property Office** - upv.cz - Patent Information

## International & EU Sources

### EU Integration
77. **EU Structural Funds** - strukturalni-fondy.cz - EU Funding
78. **European Investment Bank** - eib.org/czech - EIB Projects
79. **European Central Bank** - ecb.europa.eu - Monetary Policy
80. **Eurostat** - ec.europa.eu/eurostat - EU Statistics

### International Organizations
81. **OECD Czech** - oecd.org/czech - Economic Analysis
82. **World Bank Czech** - worldbank.org/czech - Development Data
83. **IMF Czech** - imf.org/czech - Financial Statistics
84. **UN Czech** - un.org/czech - UN Programs

## Sector-Specific Sources

### Technology
85. **IT Cluster** - czechict.cz - Technology Sector
86. **Software Association** - spis.cz - Software Industry
87. **Game Developers** - herniasociace.cz - Gaming Industry
88. **Fintech Association** - fintech.cz - Financial Technology

### Manufacturing
89. **Automotive Industry** - autosap.cz - Car Manufacturing
90. **Engineering Industry** - tsp-czech.cz - Mechanical Engineering
91. **Chemical Industry** - schp.cz - Chemical Sector
92. **Textile Industry** - textil.cz - Textile Manufacturing

### Services
93. **Tourism Board** - czechtourism.cz - Tourism Industry
94. **Restaurant Association** - zarh.cz - Hospitality Sector
95. **Retail Association** - socr.cz - Retail Industry
96. **Logistics Association** - sdl.cz - Transport & Logistics

## Alternative Intelligence Sources

### Social Media Intelligence
97. **LinkedIn Czech** - linkedin.com/company/czech - Professional Networks
98. **Facebook Business** - facebook.com/business/czech - Social Commerce
99. **Twitter Czech** - twitter.com/hashtag/czech - Real-time Information
100. **Instagram Business** - instagram.com/business/czech - Visual Marketing

### Additional Resources
101. **Czech Radio** - radio.cz - Media Coverage
102. **Czech Television** - ceskatelevize.cz - News Archives
103. **Seznam.cz** - seznam.cz - Search Engine Data
104. **Centrum.cz** - centrum.cz - Portal Information
105. **Atlas.cz** - atlas.cz - Geographic Data

## Search Strategy Matrix

### Primary Investigation Path
```
1. ARES (basic identification)
2. Justice.cz (detailed structure)
3. ISIR (risk assessment)
4. ČÚZK (property holdings)
5. Media search (reputation)
```

### Secondary Verification Path
```
1. Professional registries
2. Industry associations
3. Municipal records
4. Academic sources
5. Social media presence
```

### Tertiary Intelligence Path
```
1. International databases
2. Sector-specific sources
3. Historical archives
4. Patent databases
5. Research publications
```

## Quality Assessment Framework

### Source Reliability Scale
- **A+**: Official government registry
- **A**: Regulated professional body
- **B**: Established media outlet
- **C**: Industry association
- **D**: Commercial database
- **E**: Social media/informal

### Information Freshness
- **Real-time**: Updated continuously
- **Daily**: Updated within 24 hours
- **Weekly**: Updated within 7 days
- **Monthly**: Updated within 30 days
- **Quarterly**: Updated within 90 days
- **Annual**: Updated yearly

### Coverage Assessment
- **Comprehensive**: Full population coverage
- **Extensive**: 80%+ coverage
- **Good**: 60-80% coverage
- **Limited**: 40-60% coverage
- **Partial**: <40% coverage

## Access Methods

### Free Public Access
- Government registries
- Academic databases
- Basic media archives
- Professional directories

### Subscription Required
- Premium business databases
- Detailed financial reports
- Historical archives
- Specialized industry data

### Request-Based Access
- Detailed court records
- Classified government data
- Personal information requests
- Archive materials

## Legal Compliance Notes

### GDPR Compliance
- Personal data protection
- Legitimate business purpose
- Data minimization principle
- Retention period limits

### Professional Standards
- Ethical investigation practices
- Source attribution requirements
- Confidentiality obligations
- Quality assurance standards

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
