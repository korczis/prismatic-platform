# PrismaticHawkeye

**Hawkeye Visitor Intelligence Domain Application**

---

## ⚠️ FEATURE FREEZE NOTICE

**EFFECTIVE IMMEDIATELY (2025-12-28)**

This codebase is under **MANDATORY FEATURE FREEZE** for backend productionization.

- **NO new features allowed**
- **NO UI/UX changes permitted**
- **NO schema modifications**
- **ONLY bug fixes and stability improvements**

See [HAWKEYE_SCOPE.md](/HAWKEYE_SCOPE.md) for complete governance rules and change control process.

**All changes must reference a GitLab issue and follow the established change control process.**

---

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

This is a minimal OTP application skeleton created as the foundation for Hawkeye isolation.

## NO Refactoring Yet

**IMPORTANT**: This app currently contains NO business logic. It exists solely to establish the OTP application boundary. Code migration will occur in subsequent issues.

## Dependencies

Minimal dependencies:
- `jason` for JSON handling

## Usage

This app starts automatically as part of the umbrella application. No manual interaction required.

## Related Apps

- `prismatic_hawkeye_web` - Web layer
- `prismatic` - Main application (currently contains Hawkeye logic)
- `prismatic_web` - Main web application (currently serves Hawkeye routes)
