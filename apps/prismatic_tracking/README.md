# Prismatic Tracking — Pasivní web tracking a analytika

## 🇨🇿 Manažerské shrnutí

Tato aplikace poskytuje pasivní web visitor tracking a analytiku přes browser fingerprinting techniky. Identifikuje návštěvníky **bez cookies** — používá kombinaci browser/UA string, screen resolution, timezone/language, installed fonts, canvas fingerprint, WebGL renderer a audio context pro vytvoření jedinečného fingerprintu. GDPR-aware tracking s anonymizací IP a konfigurovatelným session TTL.

V praxi: aplikace generuje fingerprint z incoming HTTP requestu, trackuje events (page_view, click, scroll, dwell), rekonstruuje sessions na základě fingerprint matching, a provádí marketing attribution analysis (jaká kampaň přivedla konkrétního návštěvníka k conversion). Doplňuje prismatic_visitor_intelligence (low-level processing) a prismatic_hawkeye (B2B doménová vrstva).

Klíčové features: privacy-compliant passive fingerprinting, behavioral analytics (page sequences, dwell time, scroll depth), session reconstruction across devices, attribution modeling (first-touch, last-touch, multi-touch), GDPR compliance (anonymize_ip, consent management). Cross-pillar s prismatic_visitor_intelligence (processing), prismatic_hawkeye (domain), prismatic_telemetry (events).

Z hlediska privacy a souladu s GDPR aplikace neukládá žádné osobní identifikátory ve formě, která by mohla vést k re-identifikaci jednotlivců. Všechny fingerprint hashes jsou jednosměrné, IP adresy jsou anonymizovány na úrovni /24 (IPv4) nebo /48 (IPv6), session TTL je konfigurovatelný (default 30 minut). Aplikace je vázána legitimate-interest legal basis pro B2B kontext a vyžaduje explicit consent pro kontext B2C podle preferencí uživatele platformy. Operativně aplikace vyhodnocuje, zda návštěvník je company representative (pro B2B) nebo consumer (pro B2C), a podle toho aplikuje různé tracking limits.

Architektonicky aplikace běží jako stateless service s Phoenix.PubSub pro real-time event distribution a ETS pro session cache. Sessions s životností delší než 30 minut se persistují do prismatic_storage (Postgres adapter). Performance targets: fingerprint generation pod 5 ms, session lookup pod 1 ms (ETS hit), session create pod 10 ms (Postgres write). Throughput target: 10 000+ events/second, P99 latency pod 100 ms. Implementačně používá Erlang erlang_phash2 pro rychlé hashování + crypto:hash pro cryptographic hash kde je třeba (canvas fingerprint).

## Original English content

## Abstract

Request tracking and tracing infrastructure for distributed request tracking, performance monitoring, and debugging.



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

**Passive Tracking Detection System - Intelligence-grade analysis of browser fingerprinting exposure**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Telemetry](../prismatic_telemetry/README.md)** - Metrics system

---

**Version**: 1.0.0 | **Authority**: ARCHER SUPREME | **Inspired by**: EFF Panopticlick

## 🎯 Overview

PrismaticTracking is a comprehensive passive tracking detection system inspired by the Electronic Frontier Foundation's Panopticlick project. It provides intelligence-grade analysis of browser fingerprinting exposure, tracking vulnerabilities, and privacy protection effectiveness for OSINT operations and cybersecurity assessment.

### Key Capabilities

- **30+ Fingerprinting Vectors**: Canvas, WebGL, Audio, Fonts, Hardware, Network analysis
- **Real-time Tracking Detection**: Active tracker identification with low false positive rate
- **Privacy Protection Assessment**: VPN leak detection, proxy validation, anonymization evaluation
- **OSINT Risk Analysis**: Operational security scoring for intelligence operations
- **Live Dashboard**: Real-time monitoring with interactive visualizations
- **Privacy-by-Design**: GDPR/CCPA compliant with user consent management

### Strategic Value

- **Intelligence Operations**: Assess OSINT operator privacy exposure before missions
- **Corporate Security**: Evaluate organizational browser privacy posture
- **Research Platform**: Generate privacy intelligence and research data
- **Education Tool**: Train security teams on fingerprinting and tracking techniques

---

## 🏗️ Architecture

### System Components

```elixir
┌─────────────────────────────────────────────────────────────┐
│                    Web Interface Layer                      │
│                 (LiveView Dashboard)                        │
├─────────────────────────────────────────────────────────────┤
│                  Detection Engine Layer                     │
│  ┌─────────────┐ ┌─────────────┐ ┌─────────────┐ ┌────────┐ │
│  │ Fingerprint │ │   Tracker   │ │   Privacy   │ │  OSINT │ │
│  │  Detection  │ │  Detection  │ │  Protection │ │  Risk  │ │
│  │             │ │             │ │  Analysis   │ │Analysis│ │
│  └─────────────┘ └─────────────┘ └─────────────┘ └────────┘ │
├─────────────────────────────────────────────────────────────┤
│                    Analytics Engine                         │
├─────────────────────────────────────────────────────────────┤
│                     Storage Layer                           │
│  ┌─────────────┐ ┌─────────────┐ ┌─────────────────────────┐ │
│  │    ETS      │ │ PostgreSQL  │ │      Meilisearch       │ │
│  │  (Real-time)│ │(Historical) │ │    (Search/Index)      │ │
│  └─────────────┘ └─────────────┘ └─────────────────────────┘ │
└─────────────────────────────────────────────────────────────┘
```elixir

### Technology Stack

- **Backend**: Elixir 1.19+, GenServer architecture, OTP supervision
- **Frontend**: Phoenix LiveView, TailwindCSS, Chart.js
- **Storage**: PostgreSQL, ETS (real-time), Meilisearch (indexing)
- **Client-side**: Modern JavaScript ES6+, Canvas/WebGL APIs
- **Privacy**: Built-in anonymization, consent management, retention policies

---

## 🚀 Quick Start

### Prerequisites

- Elixir 1.19+ and Erlang/OTP 27+
- PostgreSQL 16+
- Node.js 20+ (for frontend assets)
- Modern web browser with JavaScript enabled

### Installation

1. **Add to Umbrella Dependencies**

```elixir
# In your umbrella app's mix.exs
def deps do
  [
    {:prismatic_tracking, in_umbrella: true}
  ]
end
```elixir

2. **Configure Database**

```elixir
# config/runtime.exs
config :prismatic_tracking, PrismaticTracking.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "prismatic_tracking_#{config_env()}",
  pool_size: 10
```text

3. **Run Migrations**

```bash
cd apps/prismatic_tracking
mix ecto.create
mix ecto.migrate
```elixir

4. **Start Application**

```bash
# From umbrella root
mix phx.server
```text

### First Analysis

1. Navigate to `/tracking` in your browser
2. Click "Start New Analysis"
3. Allow JavaScript execution for fingerprint collection
4. Review comprehensive privacy and tracking analysis

---

## 📖 API Usage

### Basic Session Management

```elixir
# Start a new tracking analysis session
{:ok, session_id} = PrismaticTracking.start_analysis()

# Analyze browser fingerprint
browser_data = %{
  user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)...",
  ip_address: "192.168.1.100"
}

{:ok, fingerprint} = PrismaticTracking.analyze_fingerprint(session_id, browser_data)

# Detect active trackers
{:ok, trackers} = PrismaticTracking.detect_trackers(session_id, "https://example.com")

# Calculate privacy score
privacy_score = PrismaticTracking.calculate_privacy_score(session_id)

# Assess OSINT risk
{:ok, osint_risk} = PrismaticTracking.assess_osint_risk(session_id)

# Get comprehensive results
{:ok, results} = PrismaticTracking.get_session_results(session_id)

# Cleanup session
:ok = PrismaticTracking.stop_analysis(session_id)
```elixir

### Comprehensive Analysis

```elixir
# Perform complete analysis in one call
{:ok, session_id} = PrismaticTracking.start_analysis()

{:ok, results} = PrismaticTracking.DetectionEngine.comprehensive_analysis(
  session_id,
  browser_data,
  "https://target-website.com"
)

# Results include:
# - fingerprint_analysis: %{vectors: %{}, uniqueness_score: 0.73, entropy_bits: 15.4}
# - tracking_detection: %{detected_trackers: [], blocked_trackers: []}
# - privacy_assessment: %{overall_score: 85, leak_detected: false}
# - osint_risk: %{risk_level: :medium, attribution_risk: 0.45}
```text

### Individual Vector Collection

```elixir
# Collect specific fingerprinting vectors
{:ok, canvas_data} = PrismaticTracking.Fingerprint.Collector.collect_vector(
  session_id,
  :canvas,
  browser_data
)

{:ok, webrtc_data} = PrismaticTracking.Fingerprint.Collector.collect_vector(
  session_id,
  :network,
  browser_data
)

# Calculate uniqueness for specific vectors
uniqueness = PrismaticTracking.Fingerprint.Collector.calculate_uniqueness_score(%{
  canvas: canvas_data,
  webrtc: webrtc_data
})
```text

---

## 🔍 Detection Vectors

### Browser Fingerprinting (12 Primary Vectors)

| Vector | Description | Risk Level | Entropy Bits |
|--------|-------------|------------|--------------|
| **Canvas** | HTML5 Canvas rendering differences | HIGH | 6-8 bits |
| **WebGL** | GPU rendering characteristics | HIGH | 5-7 bits |
| **Audio Context** | Audio processing variations | MEDIUM | 3-4 bits |
| **Font Enumeration** | Installed font detection | MEDIUM | 4-6 bits |
| **Hardware Info** | CPU, GPU, memory characteristics | HIGH | 4-5 bits |
| **Plugin Detection** | Browser plugins/extensions | MEDIUM | 2-4 bits |
| **Screen Analysis** | Resolution, color depth | LOW | 2-3 bits |
| **Timezone** | Timezone and locale detection | MEDIUM | 3-4 bits |
| **Language** | Preferred languages | LOW | 1-2 bits |
| **WebRTC Leak** | Real IP address exposure | CRITICAL | Variable |
| **Battery API** | Battery status fingerprinting | LOW | 1-2 bits |
| **Device Orientation** | Accelerometer data | MEDIUM | 2-3 bits |

### Advanced Detection Vectors (18 Additional)

- Network Information API
- Permissions API fingerprinting
- Storage Quota estimation
- Media Devices enumeration
- Bluetooth/USB device detection
- Geolocation approximation
- Performance timing analysis
- Mouse/keyboard behavioral patterns
- Scroll pattern analysis
- Click timing fingerprinting

### Tracking Detection Categories

| Tracker Type | Detection Method | Examples |
|--------------|------------------|----------|
| **Advertising** | Script analysis, domain matching | Google Ads, Facebook Pixel |
| **Analytics** | JavaScript pattern recognition | Google Analytics, Adobe Analytics |
| **Social Media** | Widget and button detection | Facebook Like, Twitter embeds |
| **Cross-site** | Third-party domain analysis | Data brokers, tracking pixels |
| **Fingerprinting** | Canvas/WebGL script detection | FingerprintJS, Canvas blockers |
| **Cryptomining** | WebAssembly analysis | Coinhive, browser miners |

---

## 🔒 Privacy & Security

### Privacy-by-Design Implementation

#### Data Minimization
- Only collect data necessary for analysis
- Configurable vector selection
- Automatic data expiration
- User-controlled retention periods

#### Consent Management
```elixir
# Configure consent requirements
config :prismatic_tracking, privacy: [
  require_consent: true,
  consent_timeout_minutes: 60,
  track_consent_history: true
]

# Check consent before analysis
case PrismaticTracking.Privacy.check_consent(session_id) do
  {:ok, :granted} -> proceed_with_analysis()
  {:ok, :denied} -> show_consent_request()
  {:error, :expired} -> request_new_consent()
end
```text

#### Data Anonymization
```elixir
# Automatic IP address anonymization
config :prismatic_tracking, privacy: [
  anonymize_ip: true,          # 192.168.1.100 -> 192.168.x.x
  hash_fingerprints: true,     # SHA-256 hash all fingerprint data
  salt_hashes: true,           # Add random salt to hashes
  mask_user_agents: true       # Remove version numbers
]
```elixir

### Security Features

#### Input Validation
- All browser data sanitized and validated
- XSS prevention in fingerprint collection
- SQL injection protection in storage layer
- Rate limiting on analysis endpoints

#### Access Control
- Session-based access control
- API key authentication for programmatic access
- Role-based permissions (admin, analyst, viewer)
- Audit logging for all analysis activities

#### Data Protection
- Encryption at rest for sensitive fingerprint data
- TLS 1.3 for all communications
- Secure random session ID generation
- Regular security vulnerability scanning

---

## 🎯 OSINT Risk Assessment

### Risk Scoring Model

The OSINT risk calculator uses a multi-factor model to assess operational security:

```elixir
defmodule PrismaticTracking.OSINTRisk.Model do
  @risk_factors %{
    fingerprint_uniqueness: 0.35,    # How unique is the browser fingerprint?
    tracking_exposure: 0.25,         # How many trackers can identify the user?
    ip_leak_risk: 0.20,             # VPN/proxy leak probability
    behavioral_patterns: 0.15,       # Behavioral fingerprinting exposure
    attribution_vectors: 0.05        # Cross-platform correlation risk
  }

  def calculate_risk(session_data) do
    # Weighted risk calculation with operational context
    # Returns risk score 0.0-1.0 with operational recommendations
  end
end
```text

### Risk Levels & Operational Guidance

| Risk Level | Score Range | Operational Impact | Recommendations |
|------------|-------------|-------------------|------------------|
| **LOW** | 0.0-0.2 | Safe for extended operations | Continue with current protection |
| **MEDIUM** | 0.2-0.5 | Limited operation exposure | Enhanced operational security |
| **HIGH** | 0.5-0.8 | Significant attribution risk | Change operational environment |
| **CRITICAL** | 0.8-1.0 | Mission compromise likely | Abort/change all parameters |

### Attribution Risk Factors

#### Cross-Platform Fingerprinting
- Device hardware correlation across services
- Behavioral pattern consistency
- Network timing analysis
- Geographic correlation

#### Operational Security Scoring
```elixir
# Example OSINT risk assessment
%{
  overall_risk: :medium,
  risk_score: 0.45,
  attribution_probability: 0.32,
  operational_exposure: :moderate,
  recommendations: [
    "Enable additional canvas fingerprint protection",
    "Rotate VPN endpoint",
    "Clear browser state between operations",
    "Consider different hardware profile"
  ],
  risk_factors: %{
    browser_uniqueness: 0.73,
    vpn_leak_detected: false,
    behavioral_patterns: 0.28,
    cross_platform_correlation: 0.41
  }
}
```elixir

---

## 📊 Dashboard & Visualization

### LiveView Dashboard Features

#### Real-time Monitoring
- WebSocket-based live updates
- Active session monitoring
- Real-time risk level changes
- Instant privacy score updates

#### Interactive Visualizations
- Privacy protection radar chart
- Fingerprint vector entropy display
- Historical trend analysis
- OSINT risk heat map

#### Export & Reporting
```elixir
# Export analysis data
PrismaticTracking.Analytics.export_data(session_id, format: :pdf)
PrismaticTracking.Analytics.export_data(session_id, format: :csv)
PrismaticTracking.Analytics.export_data(session_id, format: :json)

# Generate compliance reports
PrismaticTracking.Reports.generate_privacy_assessment_report(date_range)
PrismaticTracking.Reports.generate_osint_risk_summary(organization_id)
```elixir

### Dashboard Navigation

```elixir
/tracking                    # Main dashboard overview
/tracking?view=fingerprint   # Fingerprint analysis view
/tracking?view=privacy       # Privacy assessment view
/tracking?view=osint         # OSINT risk analysis view
/tracking?view=history       # Historical data analysis
/tracking/analysis/:session  # Individual session details
```text

---

## 🧪 Testing

### Running Tests

```bash
# Run all tests
mix test

# Run with coverage
mix test --cover

# Run specific test suites
mix test test/fingerprint/
mix test test/privacy/
mix test test/osint_risk/
```text

### Test Categories

#### Unit Tests
- Individual vector collection testing
- Fingerprint uniqueness calculation
- Privacy score algorithms
- Risk assessment models

#### Integration Tests
- End-to-end analysis workflows
- Database integration
- LiveView dashboard functionality
- API endpoint testing

#### Property-Based Testing
```elixir
# Example property test for fingerprint uniqueness
property "fingerprint uniqueness score is always between 0 and 1" do
  check all vectors <- fingerprint_vector_generator() do
    score = PrismaticTracking.Fingerprint.Collector.calculate_uniqueness_score(vectors)
    assert score >= 0.0 and score <= 1.0
  end
end
```elixir

### Performance Testing
- Session creation/cleanup benchmarks
- Fingerprint collection timing
- Dashboard rendering performance
- Database query optimization

---

## 🔧 Configuration

### Application Configuration

```elixir
# config/runtime.exs
config :prismatic_tracking,
  # Privacy settings
  privacy: [
    require_consent: true,
    anonymize_ip: true,
    hash_fingerprints: true,
    retention_days: 30,
    enable_deletion: true
  ],

  # Detection settings
  detection: [
    enabled_vectors: [:canvas, :webgl, :audio, :fonts, :hardware],
    max_session_duration: 3600,  # 1 hour
    collection_timeout: 30_000,  # 30 seconds
    enable_spoofing_detection: true
  ],

  # Analytics settings
  analytics: [
    enable_historical_analysis: true,
    aggregation_interval: 300,  # 5 minutes
    export_formats: [:pdf, :csv, :json]
  ],

  # OSINT risk settings
  osint: [
    risk_model_version: "1.0",
    enable_behavioral_analysis: true,
    attribution_threshold: 0.7,
    operational_context_weights: %{
      intelligence_gathering: 1.0,
      corporate_research: 0.8,
      academic_research: 0.5
    }
  ]
```text

### Environment Variables

```bash
# Required
export POSTGRES_URL="ecto://user:pass@localhost/prismatic_tracking"

# Optional
export TRACKING_REQUIRE_CONSENT="true"
export TRACKING_RETENTION_DAYS="30"
export TRACKING_ANONYMIZE_IP="true"
export OSINT_RISK_MODEL="enhanced"
```elixir

### Database Configuration

```elixir
# Configure database pools for performance
config :prismatic_tracking, PrismaticTracking.Repo,
  pool_size: 20,
  queue_target: 5000,
  queue_interval: 10_000,
  timeout: 30_000
```text

---

## 🚀 Deployment

### Production Deployment

#### Docker Configuration
```dockerfile
# Dockerfile excerpt for tracking system
FROM elixir:1.19-alpine

# Install system dependencies
RUN apk add --no-cache postgresql-client

# Copy application
COPY . .

# Build release
RUN mix deps.get --only prod
RUN mix compile
RUN mix assets.deploy
RUN mix release

CMD ["_build/prod/rel/prismatic/bin/prismatic", "start"]
```elixir

#### Health Checks
```elixir
# Health check endpoint
defmodule PrismaticTracking.HealthCheck do
  def check do
    %{
      status: :healthy,
      version: Application.spec(:prismatic_tracking, :vsn),
      uptime: :erlang.statistics(:wall_clock) |> elem(0),
      active_sessions: PrismaticTracking.DetectionEngine.session_count(),
      database: check_database(),
      privacy_compliance: check_privacy_compliance()
    }
  end
end
```text

#### Performance Monitoring
- Telemetry events for all operations
- Prometheus metrics export
- Real-time performance dashboards
- Automated alerting for anomalies

### Scaling Considerations

#### Horizontal Scaling
- Stateless session management
- Database connection pooling
- Load balancer configuration
- Distributed cache support

#### Performance Optimization
- ETS caching for frequent queries
- GenStage pipelines for analysis
- Concurrent fingerprint collection
- Optimized database indexes

---

## 🤝 Contributing

### Development Setup

1. Fork the repository
2. Create feature branch: `git checkout -b feature/amazing-feature`
3. Run tests: `mix test`
4. Run quality gates: `mix quality.gates`
5. Commit changes: `git commit -m 'Add amazing feature'`
6. Push branch: `git push origin feature/amazing-feature`
7. Open Pull Request

### Code Quality Standards

- **100% Test Coverage**: All new code must have comprehensive tests
- **Zero Warnings**: Code must compile without warnings
- **Credo Compliance**: All Credo checks must pass
- **Documentation**: All public functions must be documented
- **Privacy Review**: Privacy impact assessment required

### Adding New Detection Vectors

```elixir
# Implement the vector behavior
defmodule PrismaticTracking.Fingerprint.NewVector do
  @behaviour PrismaticTracking.Fingerprint.VectorBehaviour

  @impl true
  def collect(session_id, browser_data) do
    # Implement vector collection logic
    {:ok, vector_data}
  end

  @impl true
  def calculate_entropy(vector_data) do
    # Calculate entropy for this vector
    entropy_bits
  end
end

# Register in collector
@fingerprint_vectors %{
  # existing vectors...
  new_vector: NewVector
}
```

---

## 📋 Roadmap

### Version 1.1 (Q2 2024)
- [ ] Machine learning-based spoofing detection
- [ ] Advanced behavioral fingerprinting
- [ ] Cross-platform correlation analysis
- [ ] Enhanced OSINT risk modeling

### Version 1.2 (Q3 2024)
- [ ] Mobile device fingerprinting
- [ ] IoT device detection
- [ ] Blockchain-based privacy verification
- [ ] Zero-knowledge proof integration

### Version 2.0 (Q4 2024)
- [ ] Federated learning for privacy preservation
- [ ] Quantum-resistant fingerprinting
- [ ] Multi-agent system for distributed analysis
- [ ] Advanced counter-surveillance features

---

## 📞 Support

### Documentation
- **API Reference**: `/docs/api/`
- **Architecture Guide**: `/docs/architecture/`
- **Privacy Guide**: `/docs/privacy/`
- **OSINT Guide**: `/docs/osint/`

### Community
- **Issues**: Report bugs and feature requests
- **Discussions**: Community discussion forum
- **Security**: Security vulnerability reporting
- **Research**: Academic research collaboration

### Professional Support
For enterprise deployments and custom development:
- Technical consultation
- Custom vector development
- Privacy compliance assessment
- OSINT operational training

---

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

### Privacy Compliance
- GDPR compliant by design
- CCPA privacy rights support
- PIPEDA compliance (Canada)
- Data sovereignty considerations

### Research Ethics
This tool is designed for:
- ✅ Privacy research and education
- ✅ Defensive cybersecurity assessment
- ✅ OSINT operational security
- ✅ Corporate privacy auditing
- ❌ Malicious tracking or profiling
- ❌ Unauthorized data collection
- ❌ Privacy violation activities

---

**Built with precision. Designed for privacy. Ready for intelligence operations.** 🎯

*PrismaticTracking - Advancing privacy through comprehensive tracking detection and analysis.*

**Version**: 1.0.0
**Authority**: ARCHER SUPREME
**Generated**: 2025-12-16
**Classification**: Strategic Intelligence Platform Enhancement

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`bench/`](./bench/README.md)

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_storage_core`](../prismatic_storage_core/README.md)
- [`prismatic_storage_ecto`](../prismatic_storage_ecto/README.md)
- [`prismatic_storage_ets`](../prismatic_storage_ets/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_web`](../prismatic_web/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticTracking`
- `PrismaticTracking.Analytics.Engine`
- `PrismaticTracking.Application`
- `PrismaticTracking.DetectionEngine`
- `PrismaticTracking.Fingerprint.Audio`
- `PrismaticTracking.Fingerprint.Behavioral`
- `PrismaticTracking.Fingerprint.Canvas`
- `PrismaticTracking.Fingerprint.Collector`
- `PrismaticTracking.Fingerprint.Fonts`
- `PrismaticTracking.Fingerprint.Hardware`
- `PrismaticTracking.Fingerprint.Network`
- `PrismaticTracking.Fingerprint.Plugins`
- `PrismaticTracking.Fingerprint.WebGL`
- `PrismaticTracking.OSINTRisk.Calculator`
- `PrismaticTracking.Privacy.Analyzer`
- `PrismaticTracking.Storage.Manager`
- `PrismaticTracking.Telemetry`
- `PrismaticTracking.Tracking.Detector`
<!-- /RDME:MODULE-INDEX -->
