# OSINT Investigation Workflow for Zed Editor

**Version**: 1.0.0
**Authority**: Cross-Domain Intelligence
**Integration**: Zed AI Panel + Investigation Specialists
**Mycelial Source**: `.claude/workflows/investigation/` → Zed adaptation

## Overview

Comprehensive OSINT investigation workflow optimized for Zed editor environment, providing real-time intelligence gathering and analysis capabilities directly within the development interface.

## Workflow Architecture

### Zed Integration Points
```json
{
  "investigation_panel": {
    "ai_integration": true,
    "context_sharing": "bidirectional",
    "real_time_updates": true,
    "evidence_tracking": true
  },
  "specialist_agents": {
    "ghost-recon": "stealth_reconnaissance",
    "delta-force": "precision_operations",
    "navy-seal": "deep_water_osint",
    "green-beret": "unconventional_tactics",
    "intelligence-fusion": "data_correlation"
  }
}
```

### Workflow Phases

#### Phase 1: Target Identification & Context Extraction
```markdown
# In Zed AI Panel:
> /investigate [target] --depth [surface|deep|comprehensive]

# Context extraction from current buffer/selection:
- Email addresses → Email intelligence specialist
- Domain names → Technical infrastructure analysis
- Names/entities → Identity verification specialist
- Financial data → Asset discovery specialist
```

#### Phase 2: Multi-Vector Intelligence Collection
```elixir
# Parallel agent deployment optimized for Zed
InvestigationOrchestrator.deploy_specialists([
  {:email_intelligence, target_emails},
  {:technical_osint, target_domains},
  {:social_media_analysis, target_entities},
  {:financial_forensics, target_assets}
], coordination_mode: :parallel, ui_mode: :zed_investigation_panel)
```

#### Phase 3: Real-Time Evidence Correlation
```json
{
  "evidence_stream": {
    "email_findings": "real_time",
    "domain_analysis": "real_time",
    "social_connections": "real_time",
    "financial_patterns": "real_time",
    "correlation_engine": "active"
  }
}
```

## Zed-Specific Commands

### Investigation Commands
```bash
# Via Zed AI Panel
> /investigate email user@example.com --depth comprehensive
> /investigate domain example.com --technical-analysis
> /investigate entity "John Doe" --social-networks
> /investigate financial BTC:1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa

# Via Command Palette (Cmd+Shift+P)
"OSINT: Email Investigation"
"OSINT: Domain Analysis"
"OSINT: Entity Research"
"OSINT: Financial Forensics"
"OSINT: Comprehensive Investigation"
```

### Context-Aware Investigation
```markdown
# Select text in buffer, then:
> /investigate selection --auto-detect

# System automatically detects:
- Email patterns → Email OSINT workflow
- Domain patterns → Technical analysis workflow
- Entity patterns → Identity investigation workflow
- Hash patterns → Blockchain analysis workflow
```

## Specialist Agent Integration

### 1. Email Intelligence Specialist
```json
{
  "capabilities": [
    "email_validation_comprehensive",
    "domain_reputation_analysis",
    "breach_database_correlation",
    "social_media_discovery",
    "professional_network_mapping"
  ],
  "zed_integration": {
    "inline_results": true,
    "evidence_panel": true,
    "export_formats": ["json", "markdown", "evidence_report"]
  }
}
```

### 2. Technical Infrastructure Specialist
```json
{
  "capabilities": [
    "dns_enumeration",
    "subdomain_discovery",
    "certificate_analysis",
    "hosting_infrastructure",
    "security_assessment"
  ],
  "tools": [
    "shodan_integration",
    "censys_integration",
    "virustotal_integration",
    "passive_dns_analysis"
  ]
}
```

### 3. Identity Intelligence Specialist
```json
{
  "capabilities": [
    "cross_platform_correlation",
    "identity_verification",
    "background_synthesis",
    "network_analysis",
    "risk_assessment"
  ],
  "platforms": [
    "linkedin", "twitter", "facebook", "instagram",
    "reddit", "discord", "telegram", "tiktok"
  ]
}
```

## Real-Time Investigation Dashboard

### Evidence Collection Panel
```markdown
# Zed Investigation Panel Layout:
┌─────────────────────────────────────────┐
│ Investigation: user@example.com         │
├─────────────────────────────────────────┤
│ 📧 Email Analysis                       │
│   ✅ Valid format                       │
│   ✅ Domain exists                      │
│   ⚠️  Found in 2 breaches              │
│                                         │
│ 🌐 Domain Intelligence                  │
│   📍 Hosting: Cloudflare               │
│   🔒 Certificate: Valid (2024-2026)    │
│   📊 Reputation: Clean                  │
│                                         │
│ 👤 Identity Correlation                │
│   🔍 LinkedIn: Match found             │
│   🐦 Twitter: @username_found          │
│   📱 Phone: +1-XXX-XXX-XXXX           │
│                                         │
│ 💰 Financial Footprint                 │
│   🏦 No crypto wallets found          │
│   💳 No leaked financial data         │
└─────────────────────────────────────────┘
```

### Progress Tracking
```json
{
  "investigation_progress": {
    "target": "user@example.com",
    "completion": "78%",
    "evidence_points": 23,
    "confidence_score": 0.94,
    "active_agents": [
      "email-intelligence-specialist",
      "social-media-network-analyst",
      "identity-verification-commander"
    ],
    "estimated_completion": "3 minutes"
  }
}
```

## Evidence Export & Reporting

### Auto-Generated Reports
```markdown
# .zed/investigation-reports/2025-11-27-email-investigation.md

## Investigation Report: user@example.com

**Date**: 2025-11-27
**Investigator**: Zed OSINT Workflow
**Target**: user@example.com
**Confidence**: 94%

### Email Intelligence
- **Validation**: ✅ Valid format and deliverable
- **Domain**: example.com (Cloudflare hosting)
- **Breaches**: Found in 2 data breaches (2019, 2021)
- **Risk Level**: Medium

### Identity Correlation
- **LinkedIn**: John Doe, Software Engineer at Tech Corp
- **Social Media**: @johndoe (Twitter), active profile
- **Phone**: +1-555-XXX-XXXX (verified)
- **Location**: San Francisco, CA

### Risk Assessment
- **Overall Risk**: Low-Medium
- **Verification**: High confidence (94%)
- **Red Flags**: Historical data breaches
- **Recommendation**: Standard verification procedures

### Evidence Chain
1. Email validation → Valid
2. Domain analysis → Clean reputation
3. Breach correlation → Historical exposure
4. Social media mapping → Professional profile
5. Identity verification → High confidence match
```

### Export Formats
```json
{
  "export_options": {
    "markdown": ".zed/investigation-reports/",
    "json": ".zed/evidence-exports/",
    "csv": ".zed/data-exports/",
    "evidence_package": ".zed/evidence-packages/"
  }
}
```

## Integration with Platform Intelligence

### Cross-Domain Correlation
```elixir
# Correlation with platform data
PlatformIntelligence.correlate_investigation(investigation_id) # => %{
  platform_users: [%{email: "user@example.com", verified: true}],
  security_events: [],
  audit_trail: [%{action: "login", timestamp: ~N[2025-11-27 10:30:00]}],
  risk_indicators: []
}
```

### Security Integration
```json
{
  "security_correlation": {
    "threat_indicators": false,
    "known_bad_actors": false,
    "platform_security_events": [],
    "risk_score": 2.3,
    "recommended_actions": []
  }
}
```

## Performance Characteristics

### Real-Time Performance
- **Initial Results**: <5 seconds
- **Comprehensive Analysis**: <60 seconds
- **Evidence Correlation**: Real-time updates
- **Export Generation**: <10 seconds

### Resource Usage
```json
{
  "resource_usage": {
    "memory_overhead": "<10MB",
    "network_requests": "batched_efficient",
    "api_calls": "rate_limited",
    "storage_temp": "minimal_footprint"
  }
}
```

## Security & Privacy

### Privacy Protection
```markdown
- **No Logging**: Investigation targets not logged on disk
- **Encrypted Transport**: All API communications encrypted
- **Temporary Storage**: Evidence cleared after export
- **Access Control**: Requires explicit user authorization
```

### Compliance Framework
```json
{
  "compliance": {
    "gdpr": "privacy_by_design",
    "ccpa": "data_minimization",
    "ethical_osint": "white_hat_only",
    "legal_framework": "defensive_research"
  }
}
```

## Configuration

### Workflow Settings
```json
{
  "investigation_settings": {
    "default_depth": "moderate",
    "auto_correlation": true,
    "real_time_updates": true,
    "export_format": "markdown",
    "evidence_retention": "session_only"
  }
}
```

### Agent Configuration
```json
{
  "agent_preferences": {
    "parallel_execution": 4,
    "timeout_seconds": 300,
    "confidence_threshold": 0.8,
    "auto_export": true
  }
}
```

---

**Workflow Status**: ✅ Production Ready
**Zed Integration**: ✅ Full AI Panel Support
**Security**: ✅ Privacy-Protected
**Performance**: ✅ Real-Time Capable

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
