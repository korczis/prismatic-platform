# CLAUDE.md - Social FB

## Overview

`social_fb` provides Facebook and Meta platform integration for social intelligence and monitoring.

## Purpose

- **Page Monitoring** - Track Facebook pages
- **Group Analysis** - Monitor group activity
- **Ad Intelligence** - Analyze ad campaigns
- **Event Tracking** - Monitor events
- **Marketplace Monitoring** - Track listings

## Key Modules

| Module | Purpose |
|--------|---------|
| `SocialFb` | Main API |
| `SocialFb.Pages` | Page monitoring |
| `SocialFb.Groups` | Group analysis |
| `SocialFb.Ads` | Ad library access |
| `SocialFb.Events` | Event tracking |

## Usage

```elixir
# Monitor page
{:ok, posts} = SocialFb.get_page_posts("page_id")

# Search ad library
{:ok, ads} = SocialFb.search_ads(%{
  search_terms: "competitor",
  country: "US"
})

# Monitor group
{:ok, activity} = SocialFb.monitor_group("group_id")

# Get page insights
{:ok, insights} = SocialFb.get_insights("page_id")
```

## API Access

- Graph API (authenticated)
- Ad Library API (public)
- Browser automation (fallback)

## Dependencies

- `social_core` - Core social utilities
- `social_driver` - Browser automation

## Configuration

```elixir
config :social_fb,
  app_id: System.get_env("FB_APP_ID"),
  app_secret: System.get_env("FB_APP_SECRET"),
  access_token: System.get_env("FB_ACCESS_TOKEN")
```

## Testing

```bash
cd apps/social_fb
mix test
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
