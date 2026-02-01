+++
title = "Prismatic Core"
weight = 3
[extra]
icon = "cpu-chip"
color = "purple"
description = "Foundation module providing core abstractions, protocols, and shared utilities"
category = "Foundation"
files = "180"
status = "Production"
+++

## Overview

Prismatic Core is the foundational module of the entire platform. It defines core abstractions, shared protocols, base behaviors, and utility functions used by all other applications. Every Prismatic application depends on Core for its fundamental building blocks.

## Key Features

### Core Abstractions
- Base entity definitions and identity management
- Platform-wide configuration management
- Shared error types and error handling patterns
- Common data transformation utilities

### Protocol Definitions
- Entity protocols for consistent data access
- Serialization protocols for storage adapter compatibility
- Validation protocols for data integrity
- Comparison and ordering protocols

### Utility Libraries
- String manipulation and normalization
- Date/time handling with timezone awareness
- Cryptographic helpers (hashing, HMAC, encryption)
- Collection utilities and pipeline helpers

## Architecture

```
Prismatic Core
├── Protocols      # Shared behavior contracts
├── Entities       # Base entity definitions
├── Config         # Platform configuration
├── Crypto         # Cryptographic utilities
├── Utils          # General-purpose helpers
└── Errors         # Structured error types
```

## Usage

```elixir
# Entity protocol usage
defimpl PrismaticCore.Entity, for: MyStruct do
  def id(entity), do: entity.uuid
  def type(entity), do: :my_entity
end

# Configuration access
config = PrismaticCore.Config.get(:prismatic, :feature_flags)

# Error handling
{:error, PrismaticCore.Error.not_found("User", id)}
```

## Dependencies

Every Prismatic application depends on Core. It has zero external dependencies beyond the Elixir standard library and OTP.
