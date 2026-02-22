# CLAUDE.md - Social Core

## Overview

`social_core` provides core utilities and abstractions for social media integration across the Prismatic Platform.

## Purpose

- **Common Abstractions** - Shared types and protocols
- **Rate Limiting** - Unified rate limit handling
- **Authentication** - OAuth and API key management
- **Data Models** - Common social data structures
- **Utilities** - Shared helper functions

## Key Modules

| Module | Purpose |
|--------|---------|
| `SocialCore` | Main API |
| `SocialCore.Auth` | Authentication handling |
| `SocialCore.RateLimiter` | Rate limit management |
| `SocialCore.Types` | Common data types |
| `SocialCore.Normalizer` | Data normalization |

## Usage

```elixir
# Authenticate with platform
{:ok, auth} = SocialCore.Auth.authenticate(:twitter, credentials)

# Check rate limits
{:ok, remaining} = SocialCore.RateLimiter.check(:twitter, :search)

# Normalize post data
normalized = SocialCore.Normalizer.normalize_post(platform, raw_post)
```

## Common Types

```elixir
# Social post
%SocialCore.Types.Post{
  id: "123",
  platform: :twitter,
  content: "Hello world",
  author: %SocialCore.Types.Author{},
  engagement: %{likes: 10, shares: 5}
}
```

## Dependencies

- `prismatic_core` - Core utilities
- `oauth2` - OAuth support

## Configuration

```elixir
config :social_core,
  default_timeout: 30_000,
  retry_attempts: 3
```

## Testing

```bash
cd apps/social_core
mix test
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
