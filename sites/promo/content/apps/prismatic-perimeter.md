+++
title = "Prismatic Perimeter"
weight = 1
[extra]
icon = "shield"
color = "red"
description = "External Attack Surface Management (EASM) with security ratings A-F"
category = "Security"
files = "847"
status = "Production"
port = "4003"
+++

## Overview

Prismatic Perimeter is the platform's External Attack Surface Management (EASM) solution, competing directly with BitSight, Black Kite, and SecurityScorecard. Delivers comprehensive security ratings, asset discovery, and compliance assessment.

## Key Features

### Security Ratings
- **A-F Grading System** with numeric scores (300-900)
- Industry percentile benchmarking
- Evidence-based scoring with confidence levels
- Trend analysis and historical tracking

### Asset Discovery
- Domain and subdomain enumeration
- IP address and port scanning
- SSL certificate monitoring
- Cloud resource identification
- Service fingerprinting

### Compliance Assessment
- **NIS2 Directive** (EU 2022/2555)
- **ZKB 264/2025 Sb.** (Czech Republic)
- Custom compliance frameworks
- Automated evidence collection

## Architecture

```
PrismaticPerimeter.discover/1 → Asset Discovery
PrismaticPerimeter.security_rating/1 → A-F Grading
PrismaticPerimeter.assess_compliance/2 → NIS2/ZKB
```

### Routes
- `/perimeter` - Main dashboard with overview metrics
- `/perimeter/assets` - Asset inventory with filtering
- `/perimeter/compliance` - Detailed compliance assessment
- `/perimeter/easm` - Advanced EASM dashboard

## Usage

```elixir
# Discover external attack surface
{:ok, surface} = PrismaticPerimeter.discover("example.com")

# Get security rating
{:ok, rating} = PrismaticPerimeter.security_rating("example.com")
# => %{grade: :B, score: 780, industry_percentile: 72}

# Assess compliance
{:ok, assessment} = PrismaticPerimeter.assess_compliance("example.com", [:nis2, :zkb])
```

## Production Status

**Status**: MVP Complete (M46)
**Deployment**: `/perimeter` route active
**Integration**: HAWKEYE, OSINT sources, compliance engines
**Competitive Position**: Positioned against established EASM vendors