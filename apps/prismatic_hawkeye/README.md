# PrismaticHawkeye

**Hawkeye Visitor Intelligence Domain Application**

## Overview

`prismatic_hawkeye` is the dedicated OTP application for Hawkeye's domain logic and business rules. This application is deliberately isolated from `prismatic_web` to enable independent deployment, scaling, and product-focused architecture.

## Purpose

This application contains:
- Visitor tracking and analytics domain logic
- Session management
- Billing and subscription management
- Feature extraction and scoring
- Privacy-compliant visitor intelligence

## Architecture

**Status**: Foundation (v0.1.0)

This is a minimal OTP application skeleton created as the foundation for Hawkeye isolation. Future issues will add:
- `PrismaticHawkeye.Repo` for database access
- Domain contexts (Billing, Analytics, Sessions)
- Business logic currently in `apps/prismatic/lib/hawkeye/`

## NO Refactoring Yet

**IMPORTANT**: This app currently contains NO business logic. It exists solely to establish the OTP application boundary. Code migration will occur in subsequent issues.

## Dependencies

Minimal dependencies:
- `jason` for JSON handling

To be added:
- `ecto_sql` and `postgrex` when Repo is created
- Domain-specific dependencies as logic is migrated

## Usage

This app starts automatically as part of the umbrella application. No manual interaction required.

## Related Apps

- `prismatic_hawkeye_web` - Web layer (to be created)
- `prismatic` - Main application (currently contains Hawkeye logic)
- `prismatic_web` - Main web application (currently serves Hawkeye routes)
