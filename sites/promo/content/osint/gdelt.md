+++
title = "GDELT Project"
weight = 55
[extra]
category = "global"
type = "media"
module = "Gdelt"
description = "Global Database of Events, Language, and Tone monitoring worldwide news media in 100+ languages every 15 minutes"
has_api = true
url = "https://www.gdeltproject.org"
rate_limit = "BigQuery-based, generous free tier"
capabilities = ["Global Event Monitoring", "Media Analysis", "Sentiment Analysis", "Entity Extraction", "Geographic Analysis", "Temporal Trend Detection", "Image Analysis", "Theme Classification"]
+++

## Overview

The GDELT Project (Global Database of Events, Language, and Tone) is the largest, most comprehensive, and highest-resolution open dataset of global human society ever created. Updated every 15 minutes, GDELT monitors broadcast, print, and web news from virtually every country in over 100 languages, translating and processing each article to identify events, entities, themes, emotions, and relationships.

GDELT maintains three primary datasets: the **Event Database** (structured records of who-did-what-to-whom events), the **Global [Knowledge Graph](@/glossary/knowledge-graph.md)** (people, organizations, locations, themes, emotions, and their interconnections), and the **Global Entity Graph** (entity-level analysis of news content). Together, these datasets represent over a quarter-billion event records and billions of entity and theme references.

For [OSINT](@/glossary/osint.md) practitioners, GDELT provides unmatched media intelligence at a global scale. It enables [real-time monitoring](@/capabilities/real-time-monitoring.md) of geopolitical events, tracking of entities across news coverage, sentiment analysis around organizations and individuals, and early warning of emerging crises. The platform's 15-minute update cycle means analysts can detect breaking events nearly as quickly as newsrooms. When combined with targeted source intelligence from [NewsAPI](@/osint/newsapi.md) and social media monitoring via [Social Searcher](@/osint/social-searcher.md), GDELT provides the broadest possible media intelligence coverage.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Events** | Structured who-did-what-to-whom records with CAMEO coding |
| **Entities** | People, organizations, locations extracted from articles |
| **Themes** | Hundreds of thematic categories (conflict, economics, health, etc.) |
| **Sentiment** | Tone scores (-100 to +100) per article and entity |
| **Geolocation** | Latitude/longitude for events and entities |
| **Source URLs** | Original article URLs for each processed story |
| **Languages** | 100+ languages with machine translation |
| **Imagery** | Satellite, news photos analyzed via Google Cloud Vision |

### GDELT Processing Pipeline

```
Global News Sources (broadcast, print, web) in 100+ languages
    |
    v
Machine Translation --> English canonical text
    |
    v
NLP: Entity extraction, event coding, sentiment, themes
    |
    v
GDELT Event Database + Global Knowledge Graph + Entity Graph
    |
    v
BigQuery / REST API --> Prismatic OSINT Pipeline
```

## Integration with Prismatic

GDELT provides global media intelligence for the Prismatic platform's geopolitical risk assessment, brand monitoring, and entity tracking capabilities.

```elixir
# Search for articles about an entity
{:ok, articles} = Gdelt.search_articles("Prismatic cybersecurity",
  mode: :article_list,
  max_records: 50,
  start_date: ~D[2025-01-01]
)
# => %{
#   total: 156,
#   articles: [
#     %{url: "https://example.com/article1",
#       title: "Czech Cybersecurity Startup Raises...",
#       source_country: "CZ", language: "English",
#       tone: 4.2, themes: ["CYBER_SECURITY", "BUSINESS"],
#       persons: ["John Doe"], organizations: ["Prismatic"],
#       locations: [%{name: "Prague", lat: 50.08, lon: 14.44}],
#       published: ~U[2025-06-15 10:00:00Z]}
#   ]
# }

# Get event records (CAMEO coded)
{:ok, events} = Gdelt.search_events(
  actor1: "CZE",
  event_type: "PROTEST",
  date_range: {~D[2025-01-01], ~D[2025-12-31]}
)

# Monitor entity mentions over time (tone timeline)
{:ok, timeline} = Gdelt.tone_timeline("Example Corp",
  resolution: :day,
  start_date: ~D[2025-01-01]
)

# Geographic analysis of events
{:ok, geo_events} = Gdelt.geo_search(
  latitude: 50.08,
  longitude: 14.44,
  radius_km: 100,
  theme: "CYBER_SECURITY"
)

# Theme search across all global media
{:ok, themed} = Gdelt.search_theme("TAX_FNCACT_SANCTIONS",
  source_country: "RU",
  start_date: ~D[2025-06-01]
)

# BigQuery direct query for complex analysis
{:ok, result} = Gdelt.bigquery("""
  SELECT SQLDATE, Actor1Name, Actor2Name, EventCode, AvgTone
  FROM `gdeltv2.events`
  WHERE Actor1CountryCode = 'CZE'
  AND SQLDATE >= 20250101
  ORDER BY SQLDATE DESC
  LIMIT 100
""")
```

### Geopolitical Risk Monitor

```elixir
defmodule PrismaticIntelligence.GeoRisk.MediaMonitor do
  @moduledoc """
  Monitors global media for geopolitical risk signals affecting
  entities and regions relevant to Prismatic investigations.
  """

  def assess_entity_media_risk(entity_name) do
    tasks = [
      Task.async(fn -> Gdelt.search_articles(entity_name, mode: :article_list, max_records: 100) end),
      Task.async(fn -> Gdelt.tone_timeline(entity_name, resolution: :week) end),
      Task.async(fn -> NewsApi.search(entity_name, sort_by: :relevancy) end),
      Task.async(fn -> SocialSearcher.search(entity_name) end)
    ]

    [articles, tone, news, social] = Task.await_many(tasks, 30_000)

    {:ok, %{
      entity: entity_name,
      gdelt_articles: extract_count(articles),
      average_tone: extract_tone(tone),
      tone_trend: calculate_trend(tone),
      news_coverage: extract_count(news),
      social_sentiment: extract_sentiment(social),
      risk_signals: identify_media_risk_signals(articles, tone, news),
      monitored_at: DateTime.utc_now()
    }}
  end

  defp identify_media_risk_signals(articles, tone, news) do
    signals = []
    signals = if negative_tone_spike?(tone), do: [:negative_tone_spike | signals], else: signals
    signals = if coverage_volume_spike?(articles), do: [:coverage_spike | signals], else: signals
    signals = if sanctions_themes?(articles), do: [:sanctions_mentioned | signals], else: signals
    signals
  end
end
```

## Rate Limits and Access

| Access Method | Rate/Cost | Features |
|--------------|-----------|----------|
| **DOC API** | Free, rate-limited | Article search, tone timeline, geo |
| **GKG API** | Free, rate-limited | Knowledge graph search |
| **BigQuery** | 1TB/month free | Full dataset SQL queries |
| **Raw Files** | Free download | CSV/JSON master files every 15 min |

### Data Access Methods
- **GDELT DOC 2.0 API**: [REST API](@/glossary/rest-api.md) for article and event search
- **Google BigQuery**: Full SQL access to all GDELT tables
- **Raw Data Files**: Updated every 15 minutes as downloadable CSVs
- **GDELT Analysis Service**: Pre-built visualizations and dashboards

## Use Cases

### Geopolitical Risk Assessment
- Monitor political instability signals in target countries
- Track sanctions-related media coverage for compliance intelligence
- Early warning system for crises affecting business operations

### Entity Monitoring
- Track global media coverage of investigation targets
- Detect sentiment shifts around companies and individuals
- Monitor for negative coverage that may indicate emerging risks

### Due Diligence Enhancement
- Assess media reputation of companies during M&A review
- Identify adverse media coverage for KYC/AML compliance
- Cross-reference with [ARES](@/osint/ares.md) entity data for Czech companies

## Related Sources

- [NewsAPI](@/osint/newsapi.md) - Targeted news article aggregation from 80K+ sources
- [Social Searcher](@/osint/social-searcher.md) - Social media monitoring across platforms
- [EU Sanctions](@/osint/eu-sanctions.md) - European sanctions for correlation with media signals
- [OFAC](@/osint/ofac.md) - US sanctions for correlation with media intelligence
- [Crunchbase](@/osint/crunchbase.md) - Company intelligence to enrich media findings

## Related Platform Components

- [OSINT Core](@/apps/prismatic-osint-core.md) - Core OSINT framework and adapter layer
- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) - Media intelligence in [security rating](@/glossary/security-rating.md)s
