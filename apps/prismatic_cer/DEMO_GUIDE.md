# CER Platform - Demo Guide

## Overview

This guide provides a complete walkthrough for demonstrating the CER (Critical Entity Resilience) Platform to customers, investors, and stakeholders.

**Platform URL**: https://prismatic-cer-staging.fly.dev
**CER Dashboard**: https://prismatic-cer-staging.fly.dev/cer
**CER API**: https://prismatic-cer-staging.fly.dev/api/cer

## Quick Start (5 minutes)

### 1. Supplier Vetting Demo

Open the CER Dashboard and demonstrate real-time supplier vetting:

```bash
# API Example - Vet a supplier
curl -X POST https://prismatic-cer-staging.fly.dev/api/cer/vet \
  -H "Content-Type: application/json" \
  -H "X-API-Key: YOUR_API_KEY" \
  -d '{"ico": "05207321"}'
```

**Expected Result**: Low-risk company profile with beneficial owner analysis.

### 2. Employee Screening Demo

```bash
# Screen an employee
curl -X POST https://prismatic-cer-staging.fly.dev/api/cer/screen \
  -H "Content-Type: application/json" \
  -H "X-API-Key: YOUR_API_KEY" \
  -d '{
    "name": "Jan Novak",
    "birth_date": "1985-03-15",
    "position": "IT Administrator",
    "access_level": "critical"
  }'
```

**Expected Result**: Clean screening with comprehensive source checks.

## Demo Scenarios

### Scenario 1: Clean Company (Low Risk)

**Company**: AgroZet Trade a.s. (ICO: 05207321)
- Expected Risk: LOW
- Compliance: PASSED
- Use Case: Standard supplier vetting

### Scenario 2: Critical Infrastructure (Energy Sector)

**Company**: CEZ, a.s. (ICO: 25788001)
- Expected Risk: LOW
- Compliance: PASSED
- Use Case: Major critical infrastructure operator
- Demonstrates: Law 266/2025 Sb. compliance

### Scenario 3: Financial Sector (NIS2)

**Company**: Ceska sporitelna, a.s. (ICO: 45274649)
- Expected Risk: LOW
- Compliance: PASSED
- Use Case: Major bank NIS2 compliance
- Demonstrates: Law 264/2025 Sb. compliance

### Scenario 4: High Risk Detection

**Company**: InsolTest s.r.o. (ICO: 27082440)
- Expected Risk: CRITICAL
- Compliance: FAILED
- Use Case: Demonstrates insolvency detection
- Demonstrates: ISIR integration, risk escalation

### Scenario 5: Medium Risk with Court Cases

**Company**: TechnoSupply Czech s.r.o. (ICO: 62580086)
- Expected Risk: MEDIUM
- Compliance: PASSED (with conditions)
- Use Case: Nuanced risk assessment
- Demonstrates: Court case integration, conditional compliance

## Full Demo Script (15 minutes)

### Introduction (2 min)

"The CER Platform enables Czech companies to comply with new mandatory requirements under Law 266/2025 Sb. (critical infrastructure) and Law 264/2025 Sb. (cybersecurity/NIS2).

This affects 500-6,000 Czech companies who MUST comply by law, including:
- Energy sector operators
- Transport infrastructure
- Banking and financial services
- Healthcare providers
- Digital infrastructure operators"

### Live Dashboard Demo (3 min)

1. Open https://prismatic-cer-staging.fly.dev/cer
2. Show the main dashboard with:
   - Real-time compliance metrics
   - Risk distribution overview
   - Recent screening/vetting activity
   - Alert notifications

### Supplier Vetting Demo (3 min)

1. Enter ICO: 05207321 (AgroZet Trade)
2. Show real-time data fetching from:
   - ARES (Business Registry)
   - ISIR (Insolvency Register)
   - Commercial Register
   - Court Records
3. Highlight beneficial owner identification
4. Show risk score calculation

### Employee Screening Demo (3 min)

1. Screen "Jan Novak" with critical access
2. Show multi-source verification
3. Demonstrate compliance recommendation
4. Show findings breakdown

### Risk Escalation Demo (2 min)

1. Vet ICO: 27082440 (InsolTest - insolvency case)
2. Show CRITICAL risk detection
3. Demonstrate alert generation
4. Show compliance failure with recommendations

### Reporting Demo (2 min)

1. Generate CER Annual Report for CEZ
2. Show compliance summary
3. Demonstrate PDF export
4. Highlight regulatory alignment

## API Documentation

### Authentication

All API endpoints require authentication via `X-API-Key` header:

```bash
-H "X-API-Key: YOUR_API_KEY"
```

### Endpoints

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/api/cer/health` | GET | Health check |
| `/api/cer/screen` | POST | Employee screening |
| `/api/cer/screen/batch` | POST | Batch screening |
| `/api/cer/vet` | POST | Supplier vetting |
| `/api/cer/risk` | POST | Risk assessment |
| `/api/cer/reports` | GET/POST | Compliance reports |

### Health Check

```bash
curl https://prismatic-cer-staging.fly.dev/api/cer/health
```

Response:
```json
{
  "status": "healthy",
  "version": "2.0.0",
  "services": {
    "screening": "operational",
    "vetting": "operational",
    "monitoring": "operational",
    "reporting": "operational"
  },
  "uptime_seconds": 86400,
  "timestamp": "2025-12-08T10:30:00Z"
}
```

## Key Differentiators

1. **Czech-Native**: Built specifically for Czech legal requirements
2. **Real Registry Integration**: Direct access to ARES, ISIR, OR, Court Records
3. **Real-Time Detection**: <24 hour detection latency for registry changes
4. **Platform Synergy**: Leverages 251+ OSINT agents
5. **Compliance-First**: Reports aligned with Law 266/2025 and 264/2025

## Technical Specifications

- **Response Time**: <5 seconds for employee screening
- **Vetting Latency**: <30 seconds for comprehensive supplier analysis
- **Report Generation**: <5 minutes for annual compliance reports
- **Monitoring Interval**: 60-minute default check interval
- **Detection Latency**: <24 hours for registry changes

## Demo Reset

To reset the demo environment for a fresh presentation:

```elixir
# In IEx console
PrismaticCer.Demo.reset()
PrismaticCer.Demo.load_demo_data()
```

Or via API:
```bash
curl -X POST https://prismatic-cer-staging.fly.dev/api/cer/demo/reset \
  -H "X-API-Key: ADMIN_API_KEY"
```

## Troubleshooting

### API Returns 401 Unauthorized
- Verify API key is correct
- Check X-API-Key header format

### Vetting Returns No Data
- Verify ICO format (8 digits)
- Check if company exists in ARES

### Slow Response Times
- Check external registry availability
- Verify network connectivity

## Contact

For demo support or customer questions:
- Technical: tech@prismatic.cz
- Sales: sales@prismatic.cz
- Demo Scheduling: demo@prismatic.cz

---

**Built for Czech compliance. Production ready. Revenue generating.**

*CER Platform - Critical Entity Resilience Compliance*
*Laws 266/2025 Sb. and 264/2025 Sb.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
