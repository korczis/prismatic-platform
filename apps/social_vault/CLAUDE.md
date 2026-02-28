# CLAUDE.md - Social Vault

## Overview

`social_vault` provides secure storage and management for social media credentials, tokens, and sensitive configuration.

## Purpose

- **Credential Storage** - Encrypted credential management
- **Token Management** - OAuth token lifecycle
- **Secret Rotation** - Automatic credential rotation
- **Access Control** - Role-based access to secrets
- **Audit Logging** - Track credential access

## Key Modules

| Module | Purpose |
|--------|---------|
| `SocialVault` | Main API |
| `SocialVault.Credentials` | Credential storage |
| `SocialVault.Tokens` | Token management |
| `SocialVault.Rotation` | Secret rotation |
| `SocialVault.Audit` | Access logging |

## Usage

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

## Dependencies

- `social_core` - Core social utilities
- `cloak` - Encryption library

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

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
