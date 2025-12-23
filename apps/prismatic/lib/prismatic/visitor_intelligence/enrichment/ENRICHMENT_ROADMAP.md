# HAWKEYE Enrichment Roadmap

**Last Updated**: 2025-12-23
**Current Status**: Phase 1 Complete (IP-API.com)

---

## 🎯 Vision: "RB2B-Level Intelligence Without Enterprise Lock-in"

HAWKEYE delivers visitor intelligence comparable to RB2B ($5,000+/month) using cost-effective provider stack ($699/month) with superior behavioral detection, privacy-first approach, and transparent confidence scoring.

---

## ✅ Phase 1: COMPLETE (December 2025)

### IP-API.com Integration
**Status**: ✅ DEPLOYED (hawkeye-app.fly.dev)
**File**: `apps/prismatic/lib/prismatic/visitor_intelligence/enrichment/ip_api_client.ex`

**Capabilities**:
- IP → Location (city, country, coordinates)
- IP → Company name (basic)
- IP → ISP/Organization
- IP → ASN (Autonomous System Number)

**Tiers**:
- **FREE**: 45 requests/minute, $0
- **PRO**: Unlimited requests, $0.001/request ($1 per 1,000)

**Infrastructure**:
- Cost tracking (CostTracker GenServer)
- Budget alerts (75%, 85%, 95% thresholds)
- Circuit breaker protection
- Emergency throttling at 95%

---

## 🚀 Phase 2: PLANNED (January 2026)

### 2.1 MaxMind GeoLite2 / GeoIP2
**Status**: ✅ READY (implementation complete 2025-12-23)
**File**: `enrichment/providers/maxmind.ex`
**Cost**: **FREE** (GeoLite2) or $122-$500/month (GeoIP2 paid tiers)

**Capabilities**:
- Enhanced geolocation accuracy
- ISP/Organization data with confidence
- Anonymous proxy detection
- User type (business/residential/hosting)
- Connection type (cable/DSL/corporate)

**Why Add?**:
- **Higher accuracy** than IP-API free tier (95% vs 85%)
- **Business classification** (corporate vs residential IPs)
- **Network intelligence** (datacenter, VPN, proxy detection)
- **Industry standard** for enterprise applications

### 2.2 Hunter.io
**Status**: 📋 DESIGNED (session 2025-12-22)
**Planned File**: `enrichment/providers/hunter.ex`
**Cost**: $49-99/month

**Capabilities**:
- Domain → Company enrichment
- Company name, industry, size, location
- Email pattern detection (firstname.lastname@)
- Email verification (deliverability check)
- Social media profiles

**Why Add?**:
- **92% cheaper** than Apollo.io ($1,190/month)
- **Domain-to-company** mapping for website visitors
- **Email finder** for decision-maker identification
- **Verification** reduces bounce rates

### 2.3 People Data Labs (PDL)
**Status**: 📋 DESIGNED (session 2025-12-22)
**Planned File**: `enrichment/providers/people_data_labs.ex`
**Cost**: $100/month

**Capabilities**:
- Email → Person profile
- Job title, seniority, department
- Company role identification
- GDPR-compliant EU data
- Bulk enrichment for cost efficiency

**Why Add?**:
- **80% cheaper** than Clearbit ($500+/month)
- **Decision-maker identification** (C-level, VP, Director)
- **GDPR compliance** for EU visitors
- **LinkedIn alternative** for person data

---

## 🔮 Phase 3: FUTURE ENHANCEMENTS (Q2 2026)

### 3.1 Wappalyzer Integration
**Status**: 💡 CONCEPT
**Cost**: ~$100/month

**Capabilities**:
- Technology stack detection (CMS, analytics, frameworks)
- Infrastructure signals (AWS, Azure, GCP)
- Marketing tools detection (HubSpot, Marketo, Salesforce)

**Use Case**:
- **Intent scoring**: Visitor using competitive tools
- **Lead qualification**: Enterprise tech stack = high-value
- **Personalization**: Show relevant features based on stack

### 3.2 LinkedIn Sales Navigator
**Status**: 💡 CONCEPT
**Cost**: Premium (likely $500+/month)

**Capabilities**:
- Enhanced person profiles
- Real-time job changes
- Company growth signals
- Decision-maker networks

**Use Case**:
- **Premium leads**: Upgrade from PDL for critical accounts
- **Timing signals**: Job changes indicate buying intent
- **Relationship mapping**: Who knows whom

### 3.3 Custom IP Databases
**Status**: 💡 CONCEPT
**Cost**: Development time + maintenance

**Capabilities**:
- Industry-specific IP → company mappings
- VPN/proxy detection databases
- Known enterprise IP ranges
- Geographic IP clustering

**Use Case**:
- **Vertical focus**: Healthcare, finance, government IPs
- **Quality filtering**: Remove bots, proxies, VPNs
- **Custom rules**: Industry-specific identification

### 3.4 Reverse IP DNS Lookup
**Status**: 💡 CONCEPT
**Cost**: Infrastructure only

**Capabilities**:
- PTR record extraction
- Hostname → company inference
- ISP pattern matching

**Use Case**:
- **Cheap fallback**: When other APIs unavailable
- **Verification**: Cross-check API results
- **ISP detection**: Identify corporate vs consumer

---

## 📊 Provider Comparison Matrix

| Provider | Cost/Month | Accuracy | Use Case | Status |
|----------|------------|----------|----------|--------|
| **IP-API** | $0-100 | 85% | Basic geo + company | ✅ LIVE |
| **MaxMind** | **FREE-$122** | 95-99% | Enterprise geo + ISP | ✅ READY |
| **Hunter.io** | $49-99 | 90% | Domain → company | 📋 Q1 2026 |
| **PDL** | $100 | 85% | Email → person | 📋 Q1 2026 |
| **Wappalyzer** | $100 | N/A | Technology stack | 💡 Q2 2026 |
| **LinkedIn** | $500+ | 95% | Premium person data | 💡 Future |
| **Custom DB** | Dev time | 80% | Industry-specific | 💡 Future |

---

## 💰 Cost Evolution

### Current (Phase 1)
```
IP-API PRO:   $100/month  (100k lookups)
Total:        $100/month
```

### Phase 2 Complete
```
IP-API PRO:   $100/month
MaxMind:      **FREE** (GeoLite2) or $122/month (GeoIP2 Precision City)
Hunter.io:    $99/month
PDL:          $100/month
Total:        $299/month (FREE tier) or $421/month (paid tier)
              (vs RB2B $5,000+ = 94% savings with FREE, 92% with paid)
```

### Phase 3 (If all activated)
```
Phase 2:      $799/month
Wappalyzer:   $100/month
LinkedIn:     $500/month
Total:        $1,399/month  (vs RB2B $5,000+ = 72% savings)
```

---

## 🎯 Confidence Scoring Architecture

**Multi-Provider Signal Fusion**:
```elixir
CONFIDENCE = weighted_average(
  geo_confidence * 0.15,        # Geographic accuracy (MaxMind)
  network_confidence * 0.20,    # ISP/Organization (MaxMind)
  company_confidence * 0.35,    # Company identification (Hunter)
  person_confidence * 0.10,     # Person data (PDL)
  technology_confidence * 0.05, # Tech stack (Wappalyzer)
  behavior_confidence * 0.15    # HAWKEYE behavioral signals
)
```

**Confidence Levels**:
- `very_low` (0.0-0.3): Single weak signal
- `low` (0.3-0.5): Multiple weak signals or single strong
- `medium` (0.5-0.7): Multiple strong signals
- `high` (0.7-1.0): Multi-provider consensus + behavioral

---

## 🔐 Privacy & Compliance

**Zero-Consent Architecture** (EU Competitive Advantage):
- ✅ **Server-side IP tracking** (GDPR Art. 6(1)(f) - legitimate interest)
- ✅ **Browser fingerprinting** (technical necessity)
- ✅ **First-party storage** (localStorage, technical cookies)
- ✅ **No cross-site tracking** = no consent required
- ❌ **No cookie banners** disrupting user experience

**GDPR Compliance**:
- **IP addresses**: Legitimate interest for fraud prevention
- **Browser signals**: Technical necessity for service delivery
- **Person data**: PDL GDPR-compliant data sources
- **Right to deletion**: Automated data retention policies

---

## 📋 Implementation Priorities

### P0 (Critical - Q1 2026)
1. **MaxMind GeoIP2** - Enterprise-grade geolocation
2. **Hunter.io** - Domain-to-company mapping
3. **PDL** - Decision-maker identification

### P1 (Important - Q2 2026)
1. **Wappalyzer** - Technology stack detection
2. **Custom IP DB** - Industry-specific mappings
3. **Confidence ML** - Machine learning enhancement

### P2 (Nice-to-have - Q3 2026)
1. **LinkedIn Sales Navigator** - Premium person data
2. **Reverse IP DNS** - Cheap fallback enrichment
3. **Geographic clustering** - Regional intelligence

---

## 🚀 Activation Strategy

### Gradual Rollout
1. **10% sampling** - Week 1 (validate accuracy + costs)
2. **50% sampling** - Week 2 (monitor performance)
3. **100% rollout** - Week 3 (full production)

### Feature Flags
```elixir
config :prismatic, :enrichment,
  ip_api_enabled: true,          # Phase 1 ✅
  maxmind_enabled: false,        # Phase 2 📋
  hunter_enabled: false,         # Phase 2 📋
  pdl_enabled: false,            # Phase 2 📋
  wappalyzer_enabled: false,     # Phase 3 💡
  sampling_rate: 1.0             # 0.0-1.0 (0% to 100%)
```

### Cost Monitoring
- **Budget alerts** at 80% of monthly limits
- **Emergency shutdown** at 100%
- **Per-provider tracking** for optimization
- **ROI analysis** for provider value

---

## 📈 Success Metrics

### Accuracy Goals
- **Company identification**: 85%+ accuracy (vs RB2B 90%)
- **Geolocation**: 95%+ city-level accuracy
- **Person identification**: 70%+ for decision-makers
- **Technology detection**: 80%+ for major platforms

### Performance Goals
- **Enrichment latency**: <500ms p95
- **Cache hit rate**: >80%
- **API availability**: >99.5%
- **Cost per enrichment**: <$0.01

### Business Goals
- **Lead quality**: 2x improvement in MQL conversion
- **Sales efficiency**: 50% reduction in research time
- **Customer LTV**: 30% increase for enriched leads
- **Competitive position**: Clear alternative to RB2B

---

## 🔧 Technical Architecture

### Provider Interface
```elixir
@callback enrich(input :: map(), opts :: keyword()) ::
  {:ok, result :: map()} | {:error, reason :: atom()}

@callback health_check() :: :ok | {:error, reason :: term()}
@callback rate_limit_info() :: %{limit: integer(), remaining: integer()}
```

### Waterfall Logic
```
1. Check ETS cache (TTL: 24h geo, 7d company, 1h person)
2. Try primary provider (MaxMind/Hunter/PDL)
3. On failure → fallback provider (IP-API)
4. On failure → behavioral signals only
5. Store in cache with confidence score
```

### Error Handling
- **Circuit breaker** - 5 failures → 60s cooldown
- **Exponential backoff** - 1s, 2s, 4s, 8s retries
- **Graceful degradation** - Always return partial data
- **Telemetry events** - All enrichments tracked

---

## 📚 Related Documentation

- **[IP-API Client](ip_api_client.ex)** - Current implementation
- **[Cost Tracker](../cost_tracker.ex)** - Budget monitoring
- **[Circuit Breaker](../broadway/circuit_breaker.ex)** - Fault tolerance
- **[Session 2025-12-22](.claude/session-context/2025-12-22-archer-supreme-hawkeye-enrichment-infrastructure-complete.md)** - Phase 2 design

---

**Questions?** See `.claude/session-context/2025-12-23-hawkeye-deployment-fix-and-verification.md`

*Last Updated: 2025-12-23*
*Platform: HAWKEYE Visitor Intelligence*
