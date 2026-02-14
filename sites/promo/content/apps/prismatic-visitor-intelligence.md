+++
title = "Prismatic Visitor Intelligence"
weight = 19
[extra]
icon = "eye"
color = "amber"
description = "HAWKEYE - Advanced visitor analysis with behavioral profiling and threat detection"
category = "Intelligence"
files = "423"
status = "Production"
port = "4000"
+++

## Overview

Prismatic Visitor Intelligence (codename: [HAWKEYE](@/glossary/hawkeye.md)) is the platform's advanced visitor analysis system. It goes beyond basic web analytics to provide behavioral profiling, threat detection, risk scoring, and real-time intelligence about every visitor interacting with monitored web properties.

HAWKEYE combines signals from browser fingerprinting, geolocation, behavioral analysis, and external [threat intelligence](@/glossary/threat-intelligence.md) feeds ([AbuseIPDB](/osint/abuseipdb/), [GreyNoise](/osint/greynoise/), [Shodan](/osint/shodan/)) to build a comprehensive visitor profile and assign a dynamic [risk score](@/glossary/risk-score.md).

## Key Features

### Visitor Profiling

```elixir
# Get comprehensive visitor profile
{:ok, profile} = PrismaticVisitorIntelligence.profile(session_id)
# => %{
#   session_id: "sess_abc123",
#   visitor_id: "vis_xyz789",  # Cross-session identification
#   fingerprint: %{
#     browser: "Chrome 122",
#     os: "macOS 14.3",
#     device: "desktop",
#     screen: "2560x1440",
#     timezone: "Europe/Prague",
#     languages: ["cs", "en"],
#     canvas_hash: "a1b2c3d4",
#     webgl_hash: "e5f6g7h8"
#   },
#   geolocation: %{
#     ip: "1.2.3.4",
#     country: "CZ",
#     city: "Prague",
#     asn: 47232,
#     isp: "CESNET",
#     is_vpn: false,
#     is_tor: false,
#     is_proxy: false
#   },
#   behavior: %{
#     pages_viewed: 12,
#     session_duration: 847,
#     click_patterns: :normal,
#     scroll_behavior: :human,
#     navigation_pattern: :organic,
#     form_interactions: 3
#   },
#   risk_score: 15,  # 0-100 scale
#   risk_level: :low,
#   classification: :legitimate_user
# }
```

### Threat Detection

```elixir
# Real-time threat assessment
{:ok, threat} = PrismaticVisitorIntelligence.assess_threat(request)
# => %{
#   risk_score: 85,
#   risk_level: :high,
#   threat_indicators: [
#     %{type: :known_malicious_ip, source: :abuseipdb, confidence: 0.92},
#     %{type: :automated_behavior, source: :behavioral_analysis, confidence: 0.88},
#     %{type: :mass_scanner, source: :greynoise, confidence: 0.95}
#   ],
#   classification: :automated_scanner,
#   recommended_action: :rate_limit,
#   details: "IP identified as mass scanner by GreyNoise, high abuse score on AbuseIPDB"
# }
```

### Intelligence Enrichment

HAWKEYE enriches visitor data by querying external intelligence sources.

```elixir
defmodule PrismaticVisitorIntelligence.Enrichment do
  @moduledoc """
  Enriches visitor profiles with external intelligence.
  """

  def enrich(visitor_ip) do
    # Parallel queries to intelligence sources
    tasks = [
      Task.async(fn -> AbuseIpdb.check(visitor_ip) end),
      Task.async(fn -> GreyNoise.quick(visitor_ip) end),
      Task.async(fn -> Shodan.host(visitor_ip) end)
    ]

    [abuse, greynoise, shodan] = Task.await_many(tasks, 10_000)

    {:ok, %{
      abuse_confidence: extract_score(abuse),
      is_noise: extract_noise(greynoise),
      noise_classification: extract_classification(greynoise),
      open_ports: extract_ports(shodan),
      services: extract_services(shodan),
      overall_threat_level: calculate_threat(abuse, greynoise, shodan)
    }}
  end
end
```

### Behavioral Analysis

```elixir
# Bot detection through behavioral analysis
{:ok, analysis} = PrismaticVisitorIntelligence.analyze_behavior(session_id)
# => %{
#   is_bot: false,
#   bot_confidence: 0.12,
#   human_indicators: [
#     :natural_mouse_movement,
#     :variable_typing_speed,
#     :scroll_with_pauses,
#     :non_linear_navigation
#   ],
#   bot_indicators: [],
#   behavioral_score: 92  # Higher = more human-like
# }

# Anomaly detection across visitor population
{:ok, anomalies} = PrismaticVisitorIntelligence.detect_anomalies(
  timeframe: :last_hour,
  threshold: 2.0  # Standard deviations from baseline
)
```

### Dashboard

The HAWKEYE dashboard is accessible at `/visitors` within the [Prismatic Web](/apps/prismatic-web/) interface.

```
Dashboard Features:
- Live visitor feed with real-time risk scores
- Geographic distribution heat map
- Behavioral pattern timeline
- Threat indicator breakdown
- Bot vs. human traffic ratio
- Top risk indicators
- Session replay capability
```

## Architecture

```
PrismaticVisitorIntelligence (HAWKEYE)
├── Collector          # Browser-side data collection (JS)
├── Fingerprinter      # Device fingerprinting engine
├── Geolocator         # IP geolocation and network analysis
├── BehavioralEngine   # Behavioral pattern analysis
│   ├── MouseAnalyzer  # Mouse movement patterns
│   ├── ScrollAnalyzer # Scroll behavior analysis
│   ├── ClickAnalyzer  # Click pattern analysis
│   └── BotDetector    # Automated behavior detection
├── Enrichment         # External intelligence integration
│   ├── AbuseIPDB      # IP reputation
│   ├── GreyNoise      # Scanner identification
│   └── Shodan         # Infrastructure intelligence
├── RiskEngine         # Dynamic risk scoring
├── Classification     # Visitor classification
└── Dashboard          # LiveView real-time monitoring
```

### Processing Pipeline

```
Browser → JS Collector → WebSocket → Collector GenServer
                                         ↓
                                   Fingerprinting
                                         ↓
                                   Geolocation + Enrichment (parallel)
                                         ↓
                                   Behavioral Analysis
                                         ↓
                                   Risk Scoring → Classification
                                         ↓
                                   Dashboard Update (PubSub)
```

## Dependencies

| Application | Relationship |
|-------------|-------------|
| [Prismatic Web](/apps/prismatic-web/) | Dashboard hosting and [LiveView](@/glossary/liveview.md) |
| [Prismatic Perimeter](/apps/prismatic-perimeter/) | Threat intelligence sharing |
| [Prismatic Cache](/apps/prismatic-cache/) | Intelligence query caching |
| [Prismatic Telemetry](/apps/prismatic-telemetry/) | Visitor [metrics](@/glossary/metrics.md) |
| [Prismatic Storage](/apps/prismatic-storage/) | Visitor data persistence |
| [Prismatic Auth](/apps/prismatic-auth/) | Dashboard access control |

## Related OSINT Sources

- [AbuseIPDB](/osint/abuseipdb/) - IP reputation scoring
- [GreyNoise](/osint/greynoise/) - Mass scanner identification
- [Shodan](/osint/shodan/) - Infrastructure fingerprinting

## Related Agents

- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Manages visitor threat alerts with severity-based routing
- [GitLab Security Specialist](@/agents/gitlab-security-specialist-agent.md) -- Security posture assessment for visitor threat detection validation
- [DX Brutalist Analyst](@/agents/dx-brutalist-analyst.md) -- Evaluates HAWKEYE dashboard usability and analyst workflow efficiency

## Related Capabilities

- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Sub-100ms visitor analysis with live dashboard updates via PubSub
- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Multi-source threat intelligence fusion from AbuseIPDB, GreyNoise, and Shodan
- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Visitor processing metrics and bot detection accuracy monitoring

## Production Status

**Status**: Production Active
**Visitor Processing**: Sub-100ms analysis per request
**Intelligence Sources**: 3 real-time feeds (AbuseIPDB, GreyNoise, Shodan)
**Bot Detection**: 98.5% accuracy
**Dashboard**: Real-time LiveView at `/visitors`
**Risk Scoring**: Dynamic 0-100 scale with 5 classification levels
