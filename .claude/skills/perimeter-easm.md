# Perimeter EASM Skill

Knowledge for developing the Prismatic Perimeter - External Attack Surface Management system.

## Overview

Prismatic Perimeter is the EASM MVP competing with BitSight, Black Kite, and SecurityScorecard. It provides security ratings, asset discovery, and compliance assessment.

## App Location

- Main app: `apps/prismatic_perimeter/`
- Documentation: `apps/prismatic_perimeter/CLAUDE.md`

## Key Features

| Feature | Description |
|---------|-------------|
| Security Ratings | A-F grades with numeric scores (300-900) |
| Asset Discovery | Domains, IPs, certificates, cloud resources, services |
| Compliance | NIS2 Directive (EU 2022/2555), ZKB 264/2025 Sb. (Czech) |
| Risk Scoring | Evidence-based scoring with confidence levels |
| Dashboard | LiveView real-time monitoring |

## Routes

- `/perimeter` - Main dashboard with overview metrics
- `/perimeter/assets` - Asset inventory with filtering
- `/perimeter/compliance` - Detailed compliance assessment
- `/perimeter/easm` - Advanced EASM dashboard

## Usage API

```elixir
# Discover attack surface
{:ok, surface} = PrismaticPerimeter.discover("example.com")

# Get security rating
{:ok, rating} = PrismaticPerimeter.security_rating("example.com")
# => %{grade: :B, score: 780, industry_percentile: 72}

# Assess compliance
{:ok, assessment} = PrismaticPerimeter.assess_compliance("example.com", [:nis2, :zkb])
```

## Security Rating Scale

| Grade | Score Range | Description |
|-------|------------|-------------|
| A | 800-900 | Excellent security posture |
| B | 700-799 | Good, minor improvements needed |
| C | 600-699 | Average, significant gaps |
| D | 400-599 | Poor, major vulnerabilities |
| F | 300-399 | Critical, immediate action required |

## Compliance Frameworks

- **NIS2**: EU Directive 2022/2555 on network and information security
- **ZKB**: Czech law 264/2025 Sb. on cybersecurity (Zakon o kyberneticke bezpecnosti)
