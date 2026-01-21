# Social Vault

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Secure storage and management for social media credentials, tokens, and sensitive configuration.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Social Core](../social_core/README.md)** - Core social utilities

---

## Overview

`social_vault` provides secure credential management for social media integrations, including encrypted storage, token lifecycle management, and access control for sensitive social platform configurations.

## Key Features

- **Credential Storage** - Encrypted credential management
- **Token Management** - OAuth token lifecycle
- **Secret Rotation** - Automatic credential rotation
- **Access Control** - Role-based access to secrets
- **Audit Logging** - Track credential access

## Quick Start

### Installation

```elixir
# In mix.exs
{:social_vault, in_umbrella: true}
```

### Basic Usage

```elixir
# Store credentials
:ok = SocialVault.store(:twitter, %{
  api_key: "xxx",
  api_secret: "yyy",
  access_token: "zzz"
})

# Retrieve credentials
{:ok, creds} = SocialVault.get(:twitter)

# Rotate token
{:ok, new_token} = SocialVault.rotate_token(:twitter)

# Check access
:ok = SocialVault.audit_access(:twitter, :read, user_id)
```

## Security Features

- AES-256 encryption at rest
- Encrypted transit
- Key derivation with PBKDF2
- Automatic token refresh
- Access audit trail

## Configuration

```elixir
config :social_vault,
  encryption_key: System.get_env("VAULT_KEY"),
  rotation_interval: 86_400,
  audit_enabled: true
```

## Testing

```bash
cd apps/social_vault
mix test
```

## AIAD Integration

### Related Agents
- **[security-vault-specialist](.aiad/agents/)** - Security management expertise
- **[credential-rotation-agent](.aiad/agents/)** - Credential lifecycle management

### Related Commands
- **/security-audit** - Security audit

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **AIAD Standard** - Full compliance

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[Social Core](../social_core/README.md)** - Core utilities
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*