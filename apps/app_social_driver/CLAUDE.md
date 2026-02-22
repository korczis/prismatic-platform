# CLAUDE.md - Social Driver

## Overview

`social_driver` provides browser-based automation for social media platforms that lack official APIs or require authenticated access.

## Purpose

- **Browser Automation** - Headless browser control
- **Login Management** - Session and credential handling
- **Data Extraction** - Scrape social content
- **Action Automation** - Like, follow, post automation
- **Anti-Detection** - Avoid platform detection

## Key Modules

| Module | Purpose |
|--------|---------|
| `SocialDriver` | Main API |
| `SocialDriver.Session` | Browser session management |
| `SocialDriver.Actions` | Automated actions |
| `SocialDriver.Extractor` | Data extraction |

## Usage

```elixir
# Start browser session
{:ok, session} = SocialDriver.start_session(:instagram)

# Login
:ok = SocialDriver.login(session, credentials)

# Extract profile data
{:ok, profile} = SocialDriver.extract_profile(session, "username")

# Perform action
:ok = SocialDriver.follow(session, "username")

# Close session
:ok = SocialDriver.close_session(session)
```

## Anti-Detection Features

- Human-like delays
- Mouse movement simulation
- Random scroll patterns
- Fingerprint randomization

## Dependencies

- `social_core` - Core social utilities
- `prismatic_browser` - Browser automation

## Configuration

```elixir
config :social_driver,
  browser: :chromium,
  headless: true,
  human_delay: {500, 2000}
```

## Testing

```bash
cd apps/social_driver
mix test
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
