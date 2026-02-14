+++
title = "NewsAPI"
weight = 56
[extra]
category = "global"
type = "social"
module = "Newsapi"
description = "Global news aggregation API providing structured access to articles from 80,000+ sources worldwide"
has_api = true
url = "https://newsapi.org"
rate_limit = "Free: 100 req/day, Developer: 250/day, Business: 1000/day"
capabilities = ["Headline Search", "Full-Text Article Search", "Source Filtering", "Language Filtering", "Date Range Queries", "Keyword Monitoring", "Category Filtering", "Country-Specific News"]
+++

## Overview

NewsAPI is a [REST API](@/glossary/rest-api.md) that provides structured access to live and historical news articles from over 80,000 news sources and blogs worldwide. The API aggregates content from major publications (BBC, CNN, Reuters, Bloomberg), regional outlets, industry publications, and technology blogs, returning structured JSON responses with article metadata, descriptions, and source information.

For [OSINT](@/glossary/osint.md) practitioners, NewsAPI provides what web search engines cannot: structured, filterable, API-accessible news intelligence. Instead of scraping search results, investigators can programmatically query news content by keyword, source, language, country, and date range. This structured approach enables automated news monitoring pipelines that continuously scan for mentions of investigation targets, companies, or topics of interest.

NewsAPI complements the broader media intelligence provided by [GDELT](@/osint/gdelt.md) by offering more targeted, source-specific queries. While GDELT processes the entire global media landscape, NewsAPI provides precise queries against specific publications and categories. Together, they form a comprehensive media intelligence capability: GDELT for breadth and trend analysis, NewsAPI for depth and targeted monitoring.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Articles** | Title, description, content snippet, URL, image |
| **Sources** | 80,000+ news sources with metadata |
| **Authors** | Article author names when available |
| **Publication Date** | ISO 8601 timestamps |
| **Categories** | Business, entertainment, health, science, sports, technology |
| **Languages** | 14 languages supported |
| **Countries** | 54 countries with local sources |
| **Domains** | Filter by specific publication domains |

### API Endpoints

| Endpoint | Purpose | Best For |
|----------|---------|----------|
| `/top-headlines` | Breaking news | [Real-time monitoring](@/capabilities/real-time-monitoring.md) |
| `/everything` | Historical search | Investigation research |
| `/sources` | Source metadata | Source analysis |

## Integration with Prismatic

NewsAPI provides targeted news intelligence for the Prismatic platform's entity monitoring and adverse media screening pipelines.

```elixir
# Search for articles by keyword
{:ok, articles} = NewsApi.search("Prismatic cybersecurity",
  sort_by: :relevancy,
  language: :en,
  from: ~D[2025-01-01]
)
# => %{
#   total_results: 42,
#   articles: [
#     %{title: "Czech Startup Prismatic Launches AI OSINT Platform",
#       description: "New platform combines 121 intelligence sources...",
#       source: %{id: "techcrunch", name: "TechCrunch"},
#       author: "John Reporter",
#       url: "https://techcrunch.com/2025/06/15/prismatic-launch",
#       published_at: ~U[2025-06-15 10:00:00Z],
#       content: "Prague-based Prismatic today announced..."}
#   ]
# }

# Get top headlines by category and country
{:ok, headlines} = NewsApi.top_headlines(
  country: :cz,
  category: :technology
)

# Search specific sources
{:ok, reuters} = NewsApi.search("sanctions Russia",
  sources: ["reuters", "bbc-news", "bloomberg"],
  sort_by: :published_at
)

# Monitor for entity mentions
{:ok, mentions} = NewsApi.search("\"Example Corp\" OR \"Example Corporation\"",
  language: :en,
  from: Date.add(Date.utc_today(), -7),
  sort_by: :published_at
)

# Get available sources for a country
{:ok, sources} = NewsApi.sources(country: :cz, language: :en)

# Search by domain
{:ok, domain_news} = NewsApi.search("cybersecurity",
  domains: ["wired.com", "arstechnica.com", "therecord.media"]
)
```

### Adverse Media Screening Pipeline

```elixir
defmodule PrismaticCompliance.AdverseMedia.NewsScreener do
  @moduledoc """
  Screens entities against global news sources for adverse media
  as part of KYC/AML compliance workflows.
  """

  def screen_entity(entity_name) do
    adverse_keywords = [
      "fraud", "investigation", "indicted", "sanctions", "money laundering",
      "corruption", "arrested", "charged", "fined", "violation"
    ]

    queries = Enum.map(adverse_keywords, fn keyword ->
      Task.async(fn ->
        NewsApi.search("\"#{entity_name}\" #{keyword}",
          sort_by: :relevancy,
          language: :en,
          from: Date.add(Date.utc_today(), -365)
        )
      end)
    end)

    results = Task.await_many(queries, 30_000)

    adverse_articles =
      results
      |> Enum.zip(adverse_keywords)
      |> Enum.flat_map(fn {{:ok, data}, keyword} ->
        Enum.map(data.articles, &Map.put(&1, :adverse_keyword, keyword))
      end)
      |> Enum.uniq_by(& &1.url)

    {:ok, %{
      entity: entity_name,
      adverse_articles: length(adverse_articles),
      articles: Enum.take(adverse_articles, 20),
      risk_level: classify_risk(adverse_articles),
      screened_at: DateTime.utc_now()
    }}
  end

  defp classify_risk(articles) do
    cond do
      length(articles) > 10 -> :high
      length(articles) > 3 -> :medium
      length(articles) > 0 -> :low
      true -> :clear
    end
  end
end
```

## Rate Limits and Access

| Tier | Requests/Day | Features |
|------|-------------|----------|
| **Free** | 100 | Headlines + everything, 1 month history |
| **Developer** | 250 | Extended history, no watermark |
| **Business** | 1,000 | Full content, webhooks, commercial use |
| **Enterprise** | Custom | Custom sources, dedicated support |

### Authentication
API key required for all requests. Pass via `apiKey` query parameter or `X-Api-Key` header.

## Use Cases

### Adverse Media Screening
- Automated scanning of news sources for negative entity coverage
- KYC/AML compliance requiring media background checks
- Cross-reference news findings with [OFAC](@/osint/ofac.md) and [EU Sanctions](@/osint/eu-sanctions.md)

### Brand and Reputation Monitoring
- Track company and product mentions across global news sources
- Compare coverage volume and sentiment against competitors
- Alert on breaking news mentions of monitored entities

### Investigative Research
- Build news dossiers on investigation targets from structured data
- Track event timelines through chronological article search
- Combine with [GDELT](@/osint/gdelt.md) for comprehensive media intelligence

## Related Sources

- [GDELT](@/osint/gdelt.md) - Global-scale media monitoring and event analysis
- [Social Searcher](@/osint/social-searcher.md) - Social media monitoring for complementary coverage
- [Crunchbase](@/osint/crunchbase.md) - Company intelligence to contextualize news
- [OFAC](@/osint/ofac.md) - Sanctions correlation with news signals
- [EU Sanctions](@/osint/eu-sanctions.md) - European sanctions for compliance context

## Related Platform Components

- [OSINT Core](@/apps/prismatic-osint-core.md) - Core OSINT framework and adapter layer
- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) - Adverse media in [security rating](@/glossary/security-rating.md)s
