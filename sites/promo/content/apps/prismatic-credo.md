+++
title = "Prismatic Credo"
weight = 77
[extra]
icon = "check-circle"
color = "green"
description = "Enhanced Credo integration with custom checks and quality rule management"
category = "DevOps"
files = "70"
status = "Production"
+++

## Overview

Prismatic Credo provides enhanced Credo integration with custom quality checks specific to the Prismatic Platform. It extends the standard Credo linter with platform-specific rules, enforces coding standards across all 90 applications, and manages the evolution of quality rules as the platform grows.

## Key Features

### Custom Checks
- Prismatic naming convention enforcement
- OTP pattern compliance checking
- Storage adapter protocol compliance
- NABLA axiom annotation verification

### Rule Management
- Priority-based check ordering
- Per-application rule customization
- Rule evolution tracking
- Exception management with expiry

### Reporting
- Platform-wide quality dashboard
- Per-application quality breakdown
- Trend analysis and regression alerts
- Integration with Quality Intelligence module

## Usage

```bash
# Run full Credo analysis
mix credo --strict

# Platform-specific checks only
mix credo --checks PrismaticCredo

# Quality report
mix credo --format json > quality_report.json
```
