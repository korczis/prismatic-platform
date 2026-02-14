+++
title = "Social Searcher"
weight = 47
[extra]
category = "global"
type = "social"
module = "SocialSearcher"
description = "Real-time social media monitoring and search engine covering major platforms and forums"
has_api = true
url = "https://www.social-searcher.com"
rate_limit = "100 searches/day (free), 3000/day (premium)"
capabilities = ["Real-Time Social Search", "Sentiment Analysis", "Trend Monitoring", "Mention Tracking", "User Profiling", "Platform-Specific Search", "Historical Archive"]
+++

## Overview

Social Searcher is a social media monitoring and search platform that enables real-time searching across major social networks including Twitter/X, Facebook, Instagram, YouTube, Reddit, Tumblr, Flickr, VKontakte, and more. Unlike platform-native search tools that only index their own content, Social Searcher provides a unified search interface across multiple platforms simultaneously.

The platform goes beyond simple keyword matching by providing sentiment analysis, trend detection, and user analytics for discovered content. Each search result is annotated with sentiment polarity (positive, neutral, negative), engagement [metrics](@/glossary/metrics.md), and temporal patterns. This makes Social Searcher valuable not just for finding content, but for understanding the context and impact of social media activity.

For [OSINT](@/glossary/osint.md) investigators, Social Searcher fills a critical gap: searching across multiple social platforms from a single interface without requiring accounts on each platform. This is particularly valuable for brand monitoring, person investigation, and tracking public discussions about specific topics, organizations, or events.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Posts/Messages** | Text content from social media posts across platforms |
| **Sentiment** | Positive/neutral/negative classification per post |
| **Authors** | Username, profile URL, follower count, platform |
| **Engagement** | Likes, shares, comments, retweets per post |
| **Timestamps** | Post creation time with timezone |
| **Media** | Images, videos, links shared in posts |
| **Hashtags** | Trending and associated hashtags |
| **Platforms** | Twitter/X, Facebook, Instagram, YouTube, Reddit, VK, Tumblr |

### Multi-Platform Search

```
Search query: "prismatic platform"
    |
    v
Social Searcher dispatches to: Twitter + Facebook + Reddit + YouTube + Instagram + VK
    |
    v
Aggregated results with sentiment, engagement, and temporal analysis
    |
    v
Prismatic ingests for entity monitoring and threat intelligence
```

## Integration with Prismatic

Social Searcher provides social media intelligence for the Prismatic platform's entity monitoring and reputation analysis pipelines.

```elixir
# Search across all platforms
{:ok, results} = SocialSearcher.search("prismatic cybersecurity")
# => %{
#   posts: [
#     %{text: "Great new OSINT platform...", network: "twitter",
#       user: %{name: "SecurityResearcher", followers: 15000},
#       sentiment: :positive, posted: ~U[2025-12-01 10:00:00Z],
#       engagement: %{likes: 45, retweets: 12, replies: 3}},
#     %{text: "Review of prismatic...", network: "reddit",
#       user: %{name: "netsec_user", subreddit: "r/netsec"},
#       sentiment: :neutral, posted: ~U[2025-11-28 15:30:00Z],
#       engagement: %{upvotes: 89, comments: 23}}
#   ],
#   total_results: 156,
#   sentiment_breakdown: %{positive: 0.45, neutral: 0.40, negative: 0.15},
#   top_platforms: [twitter: 78, reddit: 42, youtube: 21]
# }

# Platform-specific search
{:ok, tweets} = SocialSearcher.search("target query", network: :twitter)

# Search by user
{:ok, posts} = SocialSearcher.search_user("username", network: :twitter)

# Sentiment analysis for a topic
{:ok, sentiment} = SocialSearcher.analyze_sentiment("company name",
  period: :last_30_days
)

# Monitor mentions in real-time
{:ok, stream} = SocialSearcher.monitor("brand name",
  alert_on: :negative_sentiment,
  networks: [:twitter, :reddit, :facebook]
)

# Get trending topics
{:ok, trends} = SocialSearcher.trending(country: "CZ", network: :twitter)

# Historical search with date range
{:ok, archive} = SocialSearcher.search("topic",
  from: ~D[2025-01-01],
  to: ~D[2025-12-31]
)
```

### Social Media Intelligence Pipeline

```elixir
defmodule PrismaticIntelligence.Social.ReputationMonitor do
  @moduledoc """
  Monitors social media for entity mentions and sentiment shifts.
  Feeds into Perimeter security ratings and risk assessments.
  """

  def monitor_entity(entity_name) do
    with {:ok, social_data} <- SocialSearcher.search(entity_name),
         {:ok, news_data} <- NewsApi.search(entity_name),
         {:ok, pipl_data} <- get_person_social(entity_name) do
      {:ok, %{
        entity: entity_name,
        social_mentions: length(social_data.posts),
        sentiment: social_data.sentiment_breakdown,
        sentiment_trend: calculate_trend(social_data),
        platforms: social_data.top_platforms,
        news_mentions: length(news_data.articles),
        risk_indicators: identify_risk_signals(social_data),
        monitored_at: DateTime.utc_now()
      }}
    end
  end

  defp identify_risk_signals(social_data) do
    signals = []
    signals = if social_data.sentiment_breakdown.negative > 0.4, do: [:high_negative_sentiment | signals], else: signals
    signals = if spike_detected?(social_data), do: [:mention_spike | signals], else: signals
    signals
  end
end
```

## Rate Limits and Access

| Tier | Searches/Day | Features |
|------|-------------|----------|
| **Free** | 100 | Basic search, limited results, no API |
| **Basic** | 600 | API access, sentiment analysis |
| **Premium** | 3,000 | Historical data, monitoring alerts |
| **Enterprise** | Unlimited | Bulk API, custom integration, full archive |

### Authentication
API key required for programmatic access. Free web search available without registration.

## Use Cases

### Brand Monitoring
- Track mentions of company, product, or executive names across social platforms
- Detect negative sentiment spikes that may indicate PR crises or security incidents
- Monitor competitor mentions and industry discussions

### Person Investigation
- Discover social media presence from name or known username
- Analyze posting patterns, sentiment, and engagement
- Cross-reference with [Pipl](@/osint/pipl.md) for comprehensive person profiles

### Threat Intelligence
- Monitor discussions about vulnerabilities and exploits
- Track threat actor communications on public platforms
- Identify data breach announcements and leaked credential discussions

## Related Sources

- [Pipl](@/osint/pipl.md) - Deep people search with social profile aggregation
- [Clearbit](@/osint/clearbit.md) - Person and company enrichment from identifiers
- [LinkedIn Sales Navigator](@/osint/linkedin-sales.md) - Professional network intelligence
- [GDELT](@/osint/gdelt.md) - Global news and event monitoring
- [NewsAPI](@/osint/newsapi.md) - News article aggregation and search

## Related Platform Components

- [OSINT Core](@/apps/prismatic-osint-core.md) - Core OSINT framework and adapter layer
- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) - Social media reputation in [security rating](@/glossary/security-rating.md)s
