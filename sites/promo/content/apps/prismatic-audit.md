+++
title = "Prismatic Audit"
weight = 24
[extra]
icon = "clipboard-document-check"
color = "amber"
description = "Comprehensive audit trail system with tamper-proof event logging"
category = "Compliance"
files = "120"
status = "Production"
+++

## Overview

Prismatic Audit provides tamper-proof audit logging across the entire platform. Every significant action, data access, and system event is recorded with full context including actor identity, timestamp, affected resources, and change details. The audit system is designed for regulatory compliance (NIS2, GDPR) and forensic investigation support.

## Key Features

### Immutable Audit Trail
- Append-only event storage with cryptographic chaining
- Hash-linked entries preventing retrospective tampering
- Timestamp verification with trusted time sources
- Event integrity verification on demand

### Comprehensive Coverage
- User authentication and authorization events
- Data access and modification tracking
- System configuration changes
- API call logging with parameters and results
- Background job execution and outcomes

### Compliance Support
- NIS2 incident reporting data collection
- GDPR data access logging for subject requests
- SOC 2 evidence generation
- Custom compliance framework mapping

## Architecture

```
Event Source → Audit Writer → Immutable Store → Query Engine
                   ↓                               ↓
            Hash Chain           Search / Filter / Export
            Verification         Compliance Reports
```

## Usage

```elixir
# Log an audit event
PrismaticAudit.log(:data_access, %{
  actor: current_user,
  resource: "entity:12345",
  action: :read,
  context: %{source: :api, ip: "1.2.3.4"}
})

# Query audit trail
{:ok, events} = PrismaticAudit.query(
  resource: "entity:12345",
  from: ~U[2026-01-01 00:00:00Z],
  to: ~U[2026-01-31 23:59:59Z]
)

# Verify chain integrity
{:ok, :verified} = PrismaticAudit.verify_chain(from: 1, to: :latest)
```
