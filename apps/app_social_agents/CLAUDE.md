# CLAUDE.md - Social Agents

## Overview

`social_agents` provides specialized agents for social media monitoring, analysis, and automation across multiple platforms.

## Purpose

- **Platform Agents** - Specialized agents per social network
- **Content Analysis** - Analyze posts and engagement
- **Sentiment Analysis** - Track sentiment trends
- **Influencer Tracking** - Monitor key accounts
- **Automation** - Scheduled social actions

## Key Modules

| Module | Purpose |
|--------|---------|
| `SocialAgents` | Main API |
| `SocialAgents.Twitter` | Twitter/X agent |
| `SocialAgents.LinkedIn` | LinkedIn agent |
| `SocialAgents.Facebook` | Facebook agent |
| `SocialAgents.Instagram` | Instagram agent |

## Usage

```elixir
# Start monitoring agent
{:ok, agent} = SocialAgents.start_agent(:twitter, %{
  keywords: ["elixir", "phoenix"],
  callback: &handle_tweet/1
})

# Analyze profile
{:ok, profile} = SocialAgents.analyze_profile(:linkedin, "john-doe")

# Track sentiment
{:ok, sentiment} = SocialAgents.track_sentiment(:twitter, "brand_name")
```

## Supported Platforms

- Twitter/X
- LinkedIn
- Facebook
- Instagram
- Reddit
- TikTok

## Dependencies

- `social_core` - Core social utilities
- `prismatic_agents` - Agent runtime

## Configuration

```elixir
config :social_agents,
  twitter_api_key: System.get_env("TWITTER_API_KEY"),
  linkedin_api_key: System.get_env("LINKEDIN_API_KEY"),
  rate_limit: {100, :minute}
```

## Testing

```bash
cd apps/social_agents
mix test
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
