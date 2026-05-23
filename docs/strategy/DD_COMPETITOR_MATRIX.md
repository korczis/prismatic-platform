# DD Competitor Matrix: Market Landscape Analysis

**Date**: 2026-05-23  
**Analysis Type**: Competitive Intelligence  
**Scope**: DD/OSINT/Graph Intelligence Market

## Executive Summary

DD/OSINT/graph intelligence market is fragmented across four main categories: **Corporate Data Giants** (Moody's, D&B), **Government Investigation Platforms** (Palantir), **Graph Visualization Specialists** (Maltego, Linkurious), and **Compliance/AML Providers** (LexisNexis). Prismatic Platform has significant opportunities for breakthrough due to graph-native approach, Czech/EU legal specialization, and bring-your-own-data flexibility.

## COMPREHENSIVE COMPETITOR MATRIX

| Competitor | Type | Data Moat | Tech Strengths | Tech Weaknesses | Pricing | Customer | Exploitable Weakness |
|------------|------|-----------|----------------|-----------------|---------|----------|----------------------|
| **Moody's Orbis** | Corporate DB | 625M+ companies, 170+ sources | Comprehensive global coverage, financial data depth | Legacy UI, expensive enterprise-only | $50K-$200K+ annually | F500, PE, banks | **No real-time graph traversal, weak beneficial ownership resolution** |
| **Dun & Bradstreet** | Corporate DB | 400M+ businesses, D-U-N-S system | Data quality, credit intelligence | Expensive, limited investigation workflows | $10K-$50K annually | Enterprise sales | **No graph visualization, weak OSINT integration, US-centric** |
| **LexisNexis WorldCompliance** | Sanctions/AML | 8M+ risk profiles, 180 sanctions lists | Sanctions authority, PEP coverage | Complex deployment, screening-focused | Enterprise pricing | Banks, compliance | **Point-in-time screening, no network analysis, weak corporate chains** |
| **Sayari Graph** | Beneficial Ownership | 500M+ companies, 11.7B+ records | Graph-native, beneficial ownership focus | Limited OSINT breadth, US-focused | Undisclosed enterprise | Financial services | **Weak EU/Czech coverage, no compliance frameworks** |
| **Palantir Gotham** | Investigation Platform | Integrated gov/intel data | Sophisticated investigation workflows | Government-focused, complex deployment | $1M-$10M+ | Government, intel | **No open-source data, extremely expensive, overkill for commercial** |
| **Maltego** | OSINT/Link Analysis | OSINT transforms ecosystem | Data enrichment, visualization | ~$30K annually, steep learning curve | $30K annually | Law enforcement, analysts | **No Czech legal data, expensive per-seat licensing, technical complexity** |
| **Linkurious Enterprise** | Graph Visualization | Native graph database integration | Neo4j integration, enterprise controls | Visualization-only, no data sourcing | €990-€30K per user/year | Graph database users | **No built-in OSINT, requires external data pipelines** |
| **OpenCorporates** | Corporate Transparency | 200M+ company records | Open data approach, API access | Limited depth, basic investigation tools | Freemium + API fees | Journalists, NGOs, SMBs | **Basic relationship mapping, weak financial data** |
| **ChatGPT + Web Browsing** | Generic AI | Web search access | Accessible, conversational | No structured data, hallucination risk | $20/month | General users | **No data persistence, poor source verification, manual process** |

## Prismatic Attack Vectors

### 1. Czech/EU Legal Specialization
- **Weakness Exploited**: Global platforms weak on Czech legal ecosystem
- **Prismatic Advantage**: Native ARES/Justice.cz/ISIR integration, NIS2/ZKB compliance
- **Attack Strategy**: "Complete Czech DD in minutes vs. weeks of manual research"
- **Evidence**: 28 Czech legal adapters vs 0 for most competitors

### 2. Graph-Native Approach
- **Weakness Exploited**: Traditional databases linear, Maltego technical complexity
- **Prismatic Advantage**: Native graph with 3-degree relationship traversal
- **Attack Strategy**: "See ownership chains that others miss"
- **Evidence**: KuzuDB integration with sub-second traversal

### 3. Bring-Your-Own-Data Architecture
- **Weakness Exploited**: Vendor lock-in, limited data sources
- **Prismatic Advantage**: 127+ self-registering OSINT adapters, open architecture
- **Attack Strategy**: "Use any data source, no vendor lock-in"
- **Evidence**: Self-registering adapter pattern with customer extensibility

### 4. Local Deployment Capability
- **Weakness Exploited**: Cloud-only SaaS restrictions
- **Prismatic Advantage**: On-premise deployment option
- **Attack Strategy**: "Keep sensitive data in your infrastructure"
- **Evidence**: Storage abstraction layer supports local deployment

### 5. Cost/Accessibility Model
- **Weakness Exploited**: Enterprise-only pricing ($30K-$200K+)
- **Prismatic Advantage**: Open source + commercial tiers
- **Attack Strategy**: "Enterprise capabilities at SMB prices"
- **Evidence**: Flexible pricing model vs fixed enterprise licensing

### 6. Real-Time Intelligence Fusion
- **Weakness Exploited**: Batch updates, stale data
- **Prismatic Advantage**: Real-time PubSub streaming, live updates
- **Attack Strategy**: "Intelligence that updates in real-time"
- **Evidence**: Event-driven architecture with Phoenix LiveView

## Detailed Competitor Analysis

### Corporate Data Giants

**Moody's Orbis**
- Market Cap: ~$111B
- Strength: 625M companies, 170+ data sources, financial depth
- Weakness: Legacy architecture, expensive ($50K-$200K annually), weak real-time capabilities
- Customer: F500, PE firms, investment banks
- Prismatic Opportunity: Real-time graph analysis at 1/10th the cost

**Dun & Bradstreet**
- Market Cap: ~$7B
- Strength: D-U-N-S numbering system, credit intelligence, data quality
- Weakness: US-centric, limited investigation workflows, expensive
- Customer: Enterprise sales teams, credit departments
- Prismatic Opportunity: International focus with Czech/EU specialization

### Government/Enterprise Investigation

**Palantir Gotham**
- Market Cap: ~$60B
- Strength: Sophisticated workflows, government integration, large-scale analytics
- Weakness: Extremely expensive ($1M-$10M+), government-focused, complex deployment
- Customer: Government agencies, defense contractors
- Prismatic Opportunity: Commercial market with accessible pricing

### Graph Visualization

**Maltego**
- Revenue: ~$50M (estimated)
- Strength: OSINT transforms, link analysis visualization, investigation methodology
- Weakness: Technical complexity, expensive licensing ($30K/year), steep learning curve
- Customer: Law enforcement, corporate investigators, analysts
- Prismatic Opportunity: User-friendly interface with integrated data sources

**Linkurious Enterprise**
- Revenue: ~$20M (estimated)
- Strength: Graph visualization, Neo4j integration, enterprise features
- Weakness: Visualization-only, requires external data pipelines, limited OSINT
- Customer: Graph database users, fraud investigators
- Prismatic Opportunity: Complete investigation platform vs visualization-only tool

### Compliance/AML

**LexisNexis Risk Solutions**
- Revenue: ~$4.8B (Reed Elsevier Risk division)
- Strength: Regulatory authority, comprehensive sanctions lists, PEP coverage
- Weakness: Point-in-time screening, weak network analysis, complex deployment
- Customer: Banks, compliance teams, financial institutions
- Prismatic Opportunity: Real-time network analysis with compliance integration

## Market Positioning Recommendations

### Primary Target: Mid-Market Financial Services
- Pain: Enterprise tools too expensive and complex
- Solution: Professional DD capabilities at accessible pricing
- Pricing: $5K-$15K annually vs $30K-$200K competitors

### Secondary Target: Czech/EU Compliance Teams
- Pain: Global tools weak on local regulations
- Solution: Native NIS2/ZKB compliance with Czech legal integration
- Pricing: Compliance tier with regulatory reporting premium

### Tertiary Target: OSINT Investigators
- Pain: Maltego complexity and high licensing costs
- Solution: User-friendly graph investigation with flexible pricing
- Pricing: Professional tier $1K-$5K annually

## Go-To-Market Strategy

### Phase 1: Czech Market Domination
- Target Czech banks, law firms, compliance teams
- Leverage ARES/Justice.cz native integration advantage
- Partner with Czech legal/compliance consultancies

### Phase 2: EU Expansion  
- NIS2 compliance positioning for regulatory market
- Partner with EU graph database consultancies
- Target mid-market financial services expansion

### Phase 3: Global Graph Intelligence
- Position against Maltego in mid-market segment
- Build open source community ecosystem
- Develop API-first partnership platform

## Competitive Intelligence Summary

### Where Prismatic Wins
- ✅ Czech/EU legal specialization (unique advantage)
- ✅ Graph-native architecture (technical differentiation) 
- ✅ Flexible deployment options (on-premise capability)
- ✅ Cost accessibility (10x cheaper than enterprise tools)
- ✅ Real-time intelligence fusion (event-driven architecture)
- ✅ Open ecosystem (127+ adapters, extensible)
- ✅ Explainable evidence chains (audit-grade provenance)

### Where Competitors Win
- ❌ Global data breadth (Moody's 625M vs focused approach)
- ❌ Sales/marketing reach (established enterprise channels)
- ❌ Brand recognition (Palantir, LexisNexis authority)
- ❌ Integration ecosystem (existing enterprise workflows)

### Strategic Recommendation
Focus on Czech/EU legal intelligence as market entry wedge, then expand to general graph investigation market with cost and flexibility advantages. Avoid head-to-head competition with data giants on breadth; compete on specialization, flexibility, and accessibility.

## Sources & References
- [Moody's Analytics](https://www.moodys.com/web/en/us/capabilities/company-reference-data/orbis.html)
- [Dun & Bradstreet Pricing Analysis](https://www.pricelevel.com/vendors/dun-bradstreet)
- [LexisNexis WorldCompliance](https://risk.lexisnexis.com/global/en/products/worldcompliance-data)
- [Sayari Graph Platform](https://sayari.com/platform/graph/)
- [Maltego Alternative Analysis](https://technicalustad.com/maltego-alternatives/)
- [Linkurious Enterprise Pricing](https://us.fitgap.com/products/020782/linkurious)

---

*Competitive intelligence analysis | Evidence-backed positioning | 2026-05-23*