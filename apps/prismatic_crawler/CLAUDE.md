---
title: "Prismatic Crawler - Czech Business Intelligence & OSINT Web Scraping"
version: "0.1.0"
category: "applications"
subcategory: "intelligence"
type: "crawler-system"
status: "production"
priority: "high"
created: "2025-10-01"
updated: "2025-10-01"
author: "Prismatic Platform Team"
maintainer: "korczis"
tags: ["crawler", "web-scraping", "czech-intelligence", "osint", "finch", "floki", "rate-limiting", "state-management"]
classification: "internal"
security_level: "confidential"
agent_usage: "mandatory"
references:
  - type: "internal"
    link: "../../CLAUDE.md"
    description: "Prismatic platform overview"
  - type: "internal"
    link: "../../../.claude/agents/domain/crawler-development-specialist.md"
    description: "Crawler development agent"
  - type: "internal"
    link: "../../../.claude/knowledge/06-osint/27k-sources/CZ/"
    description: "Czech OSINT sources knowledge base"
  - type: "internal"
    link: "../prismatic_storage_ecto/CLAUDE.md"
    description: "Storage persistence layer"
related_files:
  - "lib/prismatic_crawler/czech_registry_crawler.ex"
  - "lib/prismatic_crawler/podnikatel_crawler.ex"
  - "lib/prismatic_crawler/http_client.ex"
  - "lib/prismatic_crawler/search_strategy.ex"
  - "lib/prismatic_crawler/state_manager.ex"
dependencies:
  required:
    - "finch ~> 0.18"
    - "floki ~> 0.35"
    - "jason ~> 1.4"
    - "ex_rated ~> 2.1"
    - "retry ~> 0.18"
  umbrella:
    - "prismatic_storage"
  external:
    - "https://ares.gov.cz"
    - "https://or.justice.cz"
    - "https://nahlizenidokn.cuzk.cz"
    - "https://www.podnikatel.cz"
agents:
  primary: ["crawler-development-specialist", "intel-osint-specialist"]
  supporting: ["backend-performance-engineer", "database-core-specialist"]
---

# CLAUDE.md - Prismatic Crawler

## Executive Summary

**Prismatic Crawler** is a specialized, ethical web scraping system designed for Czech business intelligence and OSINT operations. Built on Elixir/OTP with Finch HTTP client, it provides robust, resumable crawling of Czech government registries (ARES, Justice.cz, ČÚZK) and business directories (Podnikatel.cz) with intelligent rate limiting, state management, and comprehensive error handling.

**Unique Value Proposition**: Deep Czech market expertise with native support for Czech-specific data sources, diacritics handling, and cross-registry correlation.

## Table of Contents

1. [Architecture Overview](#architecture-overview)
2. [Core Components](#core-components)
3. [Czech Registry System](#czech-registry-system)
4. [Podnikatel.cz Crawler](#podnikatelcz-crawler)
5. [Search Strategy Engine](#search-strategy-engine)
6. [HTTP Client & Networking](#http-client--networking)
7. [State Management](#state-management)
8. [Rate Limiting & Circuit Breakers](#rate-limiting--circuit-breakers)
9. [Data Extraction Patterns](#data-extraction-patterns)
10. [Storage Integration](#storage-integration)
11. [Testing Strategy](#testing-strategy)
12. [Performance Characteristics](#performance-characteristics)
13. [Production Deployment](#production-deployment)
14. [API Reference](#api-reference)

## Architecture Overview

### System Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│                         Prismatic Crawler Application                    │
├─────────────────────────────────────────────────────────────────────────┤
│                                                                          │
│  ┌────────────────────────────────────────────────────────────────┐    │
│  │                    Application Supervisor                       │    │
│  │                    (one_for_one strategy)                       │    │
│  └──────────────────────────┬──────────────────────────────────────┘    │
│                             │                                            │
│              ┌──────────────┴──────────────┐                             │
│              │                              │                             │
│  ┌───────────▼──────────┐      ┌──────────▼──────────┐                  │
│  │  Finch Pool          │      │  StateManager       │                  │
│  │  (HTTP Client)       │      │  (GenServer)        │                  │
│  │                      │      │                     │                  │
│  │  - 50 connections    │      │  - ETS storage      │                  │
│  │  - 10 pools          │      │  - Disk backup      │                  │
│  │  - 30s timeout       │      │  - Session tracking │                  │
│  └──────────────────────┘      └─────────────────────┘                  │
│                                                                          │
│  ┌────────────────────────────────────────────────────────────────┐    │
│  │                    Crawler Modules (GenServers)                 │    │
│  ├────────────────────────────────────────────────────────────────┤    │
│  │                                                                 │    │
│  │  ┌───────────────┐  ┌────────────────┐  ┌──────────────────┐  │    │
│  │  │ Czech         │  │ Podnikatel     │  │ Custom Crawler   │  │    │
│  │  │ Registry      │  │ Crawler        │  │ (Extensible)     │  │    │
│  │  │ Crawler       │  │                │  │                  │  │    │
│  │  │               │  │                │  │                  │  │    │
│  │  │ - ARES        │  │ - Search       │  │ - User-defined   │  │    │
│  │  │ - Justice.cz  │  │ - Pagination   │  │ - Custom rules   │  │    │
│  │  │ - ČÚZK        │  │ - Details      │  │                  │  │    │
│  │  │ - ISIR        │  │ - Indexing     │  │                  │  │    │
│  │  └───────┬───────┘  └────────┬───────┘  └────────┬─────────┘  │    │
│  │          │                   │                    │            │    │
│  └──────────┼───────────────────┼────────────────────┼────────────┘    │
│             │                   │                    │                  │
│             └───────────────────┴────────────────────┘                  │
│                                 │                                        │
│  ┌──────────────────────────────▼──────────────────────────────┐       │
│  │                    Support Services                          │       │
│  ├──────────────────────────────────────────────────────────────┤       │
│  │                                                              │       │
│  │  ┌──────────────┐  ┌──────────────┐  ┌───────────────────┐ │       │
│  │  │ HTTP Client  │  │ Search       │  │ Extraction        │ │       │
│  │  │              │  │ Strategy     │  │ Engine            │ │       │
│  │  │ - Retry      │  │              │  │                   │ │       │
│  │  │ - Backoff    │  │ - Multi-strat│  │ - Floki parsing   │ │       │
│  │  │ - Redirect   │  │ - Fuzzy match│  │ - Field mapping   │ │       │
│  │  │ - Pool mgmt  │  │ - Diacritics │  │ - Normalization   │ │       │
│  │  └──────┬───────┘  └──────┬───────┘  └────────┬──────────┘ │       │
│  │         │                 │                    │            │       │
│  │  ┌──────▼─────────────────▼────────────────────▼──────────┐ │       │
│  │  │              Rate Limiter (ExRated)                     │ │       │
│  │  │  - 30 requests/60 seconds global                        │ │       │
│  │  │  - Registry-specific limits                             │ │       │
│  │  │  - Circuit breaker integration                          │ │       │
│  │  └─────────────────────────────────────────────────────────┘ │       │
│  │                                                              │       │
│  └──────────────────────────────────────────────────────────────┘       │
│                                                                          │
└──────────────────────────────┬───────────────────────────────────────────┘
                               │
                               │ Data Output
                               │
          ┌────────────────────┼────────────────────┐
          │                    │                     │
  ┌───────▼────────┐  ┌────────▼────────┐  ┌───────▼────────┐
  │ Prismatic      │  │ Meilisearch     │  │ Prismatic Web  │
  │ Storage (Ecto) │  │ (Full-text)     │  │ (Dashboards)   │
  │                │  │                 │  │                │
  │ - Persistence  │  │ - Search index  │  │ - Visualization│
  │ - Queries      │  │ - Facets        │  │ - Monitoring   │
  └────────────────┘  └─────────────────┘  └────────────────┘
```

### Design Principles

1. **Ethical First**: Rate limiting, robots.txt compliance, clear identification
2. **Resilient**: Automatic retry, circuit breakers, graceful degradation
3. **Resumable**: Persistent state enables crash recovery and long-running sessions
4. **Observable**: Comprehensive telemetry and health monitoring
5. **Extensible**: Easy addition of new data sources and extraction rules

### Technology Stack

| Component | Technology | Purpose |
|-----------|------------|---------|
| **HTTP Client** | Finch 0.18 | Connection pooling, performance |
| **HTML Parsing** | Floki 0.35 | DOM traversal and extraction |
| **Rate Limiting** | ExRated 2.1 | Token bucket algorithm |
| **Retry Logic** | Retry 0.18 | Exponential backoff |
| **State Management** | ETS 0.9 | In-memory with disk backup |
| **Async Processing** | Broadway 1.0 + GenStage | Backpressure handling |
| **Telemetry** | Telemetry + TelemetryMetrics | Observability |

## Core Components

### 1. Czech Registry Crawler

**Module**: `PrismaticCrawler.CzechRegistryCrawler`

**Purpose**: Comprehensive investigation system for Czech government registries with cross-registry correlation.

#### Supported Registries

```elixir
@czech_registries %{
  ares: %{
    name: "ARES Business Registry",
    base_url: "https://ares.gov.cz",
    search_url: "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty",
    endpoints: %{
      basic_search: "/vyhledej",
      detail: "/detail",
      related: "/spojene-osoby"
    },
    rate_limit: 1000,  # milliseconds between requests
    priority: :high,
    data_quality: :authoritative
  },

  justice_or: %{
    name: "Commercial Register",
    base_url: "https://or.justice.cz",
    search_url: "https://or.justice.cz/ias/ui/rejstrik",
    endpoints: %{
      search: "$find",
      detail: "$detail",
      history: "$history"
    },
    rate_limit: 2000,
    priority: :high,
    data_quality: :official
  },

  cuzk: %{
    name: "Property Registry (Cadastre)",
    base_url: "https://nahlizenidokn.cuzk.cz",
    search_url: "https://nahlizenidokn.cuzk.cz/VyberKatastrKN.aspx",
    endpoints: %{
      search: "/VyhledatOsobu.aspx",
      detail: "/StavebniObjekt.aspx",
      history: "/HistorieVlastnika.aspx"
    },
    rate_limit: 3000,
    priority: :high,
    data_quality: :authoritative
  },

  isir: %{
    name: "Insolvency Registry",
    base_url: "https://isir.justice.cz",
    search_url: "https://isir.justice.cz/isir/ueu/evidence_upadcu_detail.do",
    endpoints: %{
      search: "/vyhledej_upadce.do",
      detail: "/evidence_upadcu_detail.do",
      proceedings: "/spravci_detail.do"
    },
    rate_limit: 2500,
    priority: :medium,
    data_quality: :official
  }
}
```

#### API Reference

```elixir
@spec investigate(target :: String.t(), opts :: keyword()) ::
  {:ok, investigation_id :: String.t()} | {:error, reason :: term()}
```

**Start comprehensive investigation**:

```elixir
{:ok, investigation_id} = CzechRegistryCrawler.investigate("Zdenek Svoboda")

# investigation_id format: "czech_registry_<random>_<timestamp>"
# Example: "czech_registry_a1b2c3d4_1640995200"
```

**Monitor investigation progress**:

```elixir
@spec get_progress(investigation_id :: String.t()) :: map()

progress = CzechRegistryCrawler.get_progress(investigation_id)

# Returns:
%{
  status: :in_progress,  # :pending | :in_progress | :completed | :failed
  registries_searched: [:ares, :justice_or],
  registries_pending: [:cuzk, :isir],
  total_matches: 12,
  started_at: ~U[2024-01-01 10:00:00Z],
  elapsed_seconds: 45,
  estimated_completion: ~U[2024-01-01 10:05:00Z]
}
```

**Retrieve results**:

```elixir
@spec get_results(investigation_id :: String.t()) :: map()

results = CzechRegistryCrawler.get_results(investigation_id)

# Returns:
%{
  investigation_id: "czech_registry_a1b2c3d4_1640995200",
  target_name: "Zdenek Svoboda",
  completed_at: ~U[2024-01-01 10:05:30Z],

  # Registry-specific results
  ares_results: [
    %{
      ico: "12345678",
      name: "Company ABC s.r.o.",
      role: "jednatel",  # managing director
      address: "Praha 1, Václavské náměstí 1",
      registration_date: ~D[2020-01-15],
      confidence_score: 0.95
    }
  ],

  justice_or_results: [
    %{
      company_id: "C 123456",
      company_name: "Company ABC s.r.o.",
      court: "Městský soud v Praze",
      persons: [%{name: "Zdenek Svoboda", role: "jednatel"}],
      share_capital: "200000 CZK",
      confidence_score: 0.98
    }
  ],

  cuzk_results: [
    %{
      property_id: "LV-12345/1",
      address: "Praha 6, Evropská 123",
      ownership_type: "personal",
      ownership_share: "1/1",
      acquisition_date: ~D[2019-03-20],
      confidence_score: 0.88
    }
  ],

  isir_results: [],  # No insolvency proceedings found

  # Cross-registry correlation
  correlation_analysis: %{
    verified_identity: true,
    linked_entities: [
      %{type: :company, name: "Company ABC s.r.o.", sources: [:ares, :justice_or]},
      %{type: :property, address: "Praha 6, Evropská 123", sources: [:cuzk]}
    ],
    timeline: [
      ~D[2019-03-20]: "Acquired property in Praha 6",
      ~D[2020-01-15]: "Registered Company ABC s.r.o.",
      ~D[2020-02-01]: "Appointed as managing director"
    ],
    risk_flags: [],
    overall_confidence: 0.92
  }
}
```

#### Cross-Registry Correlation

**Purpose**: Link related records across multiple registries to build comprehensive profile.

**Algorithm**:

```elixir
defp correlate_results(all_results) do
  # 1. Extract identity markers
  identity_markers = extract_identity_markers(all_results)
  # - Full name variations
  # - Date of birth (if available)
  # - Address history
  # - Tax IDs (IČO)

  # 2. Build entity graph
  graph = build_entity_graph(identity_markers)
  # - Person nodes
  # - Company nodes
  # - Property nodes
  # - Role edges (ownership, management, etc.)

  # 3. Calculate confidence scores
  confidence_scores = calculate_confidence(graph, all_results)
  # - Name similarity: Levenshtein distance
  # - Address overlap: fuzzy matching
  # - Cross-source verification: multiple sources = higher confidence
  # - Temporal consistency: timeline makes sense

  # 4. Generate correlation report
  %{
    verified_identity: confidence_scores.overall > 0.8,
    linked_entities: graph.nodes,
    timeline: build_timeline(graph),
    risk_flags: identify_risk_flags(graph),
    overall_confidence: confidence_scores.overall
  }
end
```

**Example Correlation Output**:

```elixir
%{
  verified_identity: true,
  linked_entities: [
    %{
      type: :person,
      name: "Zdenek Svoboda",
      identifiers: %{dob: ~D[1980-05-15], address: "Praha 1"},
      sources: [:ares, :justice_or, :cuzk]
    },
    %{
      type: :company,
      name: "ABC Tech s.r.o.",
      ico: "12345678",
      relationship: "jednatel (since 2020-01-15)",
      sources: [:ares, :justice_or]
    },
    %{
      type: :property,
      address: "Praha 6, Evropská 123",
      ownership_share: "100%",
      acquisition_date: ~D[2019-03-20],
      sources: [:cuzk]
    }
  ],

  timeline: [
    {~D[2019-03-20], "Property acquisition", "Purchased property in Praha 6"},
    {~D[2020-01-15], "Company registration", "Founded ABC Tech s.r.o."},
    {~D[2020-02-01], "Management appointment", "Appointed as managing director"}
  ],

  risk_flags: [
    # Example risk indicators
    # %{type: :multiple_bankruptcies, severity: :high, details: "..."}
    # %{type: :rapid_address_changes, severity: :medium, details: "..."}
  ],

  overall_confidence: 0.94
}
```

### 2. Podnikatel.cz Crawler

**Module**: `PrismaticCrawler.PodnikatelCrawler`

**Purpose**: Business directory scraping with pagination, detail extraction, and search indexing.

#### Features

- **Smart Pagination**: Automatically detects total pages and handles session state
- **Progressive Enhancement**: Start with basic listings, optionally fetch detailed profiles
- **Deduplication**: Tracks visited companies across sessions
- **Meilisearch Integration**: Automatic indexing for full-text search
- **Semantic Extraction**: Structured data extraction for analytics

#### API Reference

```elixir
@spec search_company(company_name :: String.t(), opts :: keyword()) ::
  {:ok, pid()} | {:error, reason :: term()}
```

**Start search session**:

```elixir
{:ok, pid} = PodnikatelCrawler.search_company(
  "ABC Tech",
  max_pages: 20,
  extract_details: true,
  index_to_meilisearch: true,
  semantic_analysis: true
)
```

**Monitor progress**:

```elixir
@spec get_progress(company_name :: String.t()) :: map()

progress = PodnikatelCrawler.get_progress("ABC Tech")

%{
  session_id: "podnikatel_xyz789_1640995200",
  current_page: 5,
  total_pages: 18,
  companies_found: 87,
  companies_detailed: 23,  # If extract_details: true
  companies_indexed: 87,   # If index_to_meilisearch: true
  status: :in_progress,
  estimated_completion: ~U[2024-01-01 10:15:00Z]
}
```

**Retrieve companies**:

```elixir
@spec get_companies(company_name :: String.t()) :: list(map())

companies = PodnikatelCrawler.get_companies("ABC Tech")

[
  %{
    name: "ABC Tech s.r.o.",
    ico: "12345678",
    industry: "Informační technologie",
    location: "Praha 1, Václavské náměstí 1",
    employees: "10-50",
    website: "https://abctech.cz",
    phone: "+420 123 456 789",

    # If extract_details: true
    detailed_info: %{
      founded: ~D[2020-01-15],
      share_capital: "200000 CZK",
      products: ["Software development", "IT consulting"],
      certifications: ["ISO 9001", "ISO 27001"],
      annual_revenue: "10-50 mil. CZK"
    },

    # Metadata
    discovered_at: ~U[2024-01-01 10:05:30Z],
    source_url: "https://www.podnikatel.cz/firma/12345678",
    confidence_score: 0.91
  },
  # ... more companies
]
```

#### Extraction Rules

**Configurable extraction patterns**:

```elixir
defp extraction_rules do
  %{
    # Basic listing page
    listing: %{
      company_name: {:css, ".company-title a", :text},
      ico: {:css, ".company-ico", :text},
      industry: {:css, ".company-industry", :text},
      location: {:css, ".company-location", :text},
      detail_url: {:css, ".company-title a", {:attr, "href"}}
    },

    # Detailed company page
    detail: %{
      founded: {:css, ".company-detail .founded", :text, &parse_date/1},
      employees: {:css, ".company-detail .employees", :text},
      revenue: {:css, ".company-detail .revenue", :text},
      products: {:css, ".products li", :text, :list},
      certifications: {:css, ".certifications .cert", :text, :list},
      contacts: %{
        phone: {:css, ".contact-phone", :text},
        email: {:css, ".contact-email", :text},
        website: {:css, ".contact-website", {:attr, "href"}}
      }
    },

    # Pagination
    pagination: %{
      current_page: {:css, ".pagination .active", :text, &String.to_integer/1},
      total_pages: {:css, ".pagination .last", {:attr, "data-page"}, &String.to_integer/1},
      next_page_url: {:css, ".pagination .next", {:attr, "href"}}
    }
  }
end
```

**Data extraction pipeline**:

```elixir
def extract_data(html, rules) do
  {:ok, document} = Floki.parse_document(html)

  Enum.reduce(rules, %{}, fn {field, rule}, acc ->
    value = extract_field(document, rule)
    Map.put(acc, field, value)
  end)
end

defp extract_field(document, {:css, selector, :text}) do
  document
  |> Floki.find(selector)
  |> Floki.text()
  |> String.trim()
end

defp extract_field(document, {:css, selector, {:attr, attr}}) do
  document
  |> Floki.find(selector)
  |> Floki.attribute(attr)
  |> List.first()
end

defp extract_field(document, {:css, selector, :text, :list}) do
  document
  |> Floki.find(selector)
  |> Enum.map(&Floki.text/1)
  |> Enum.map(&String.trim/1)
  |> Enum.reject(&(&1 == ""))
end

defp extract_field(document, {:css, selector, :text, transformer}) do
  document
  |> extract_field({:css, selector, :text})
  |> transformer.()
end
```

### 3. Search Strategy Engine

**Module**: `PrismaticCrawler.SearchStrategy`

**Purpose**: Intelligent query analysis and multi-strategy search generation for handling fuzzy, incomplete queries.

#### Features

- **Component Extraction**: Parse complex queries into person, company, location components
- **Variation Generation**: Handle Czech diacritics, name variations, abbreviations
- **Multi-Strategy Search**: Generate multiple search approaches with confidence scoring
- **Context-Aware**: Understand Czech naming conventions and address formats

#### API Reference

```elixir
@spec analyze_query(query_string :: String.t()) :: %SearchStrategy{}

analysis = SearchStrategy.analyze_query("John Smith, ABC Tech, Prague")

%PrismaticCrawler.SearchStrategy{
  original_query: "John Smith, ABC Tech, Prague",

  components: [
    %{text: "John Smith", type: :person, variations: ["John Smith", "J. Smith"]},
    %{text: "ABC Tech", type: :company, variations: ["ABC Tech", "ABC Tech s.r.o."]},
    %{text: "Prague", type: :location, variations: ["Prague", "Praha", "Praga"]}
  ],

  strategies: [
    %{
      type: :exact_match,
      query: "John Smith ABC Tech Prague",
      weight: 1.0,
      expected_recall: :low,
      expected_precision: :high
    },
    %{
      type: :person_location,
      query: "John Smith Prague",
      weight: 0.9,
      expected_recall: :medium,
      expected_precision: :medium
    },
    %{
      type: :company_location,
      query: "ABC Tech Prague",
      weight: 0.9,
      expected_recall: :medium,
      expected_precision: :high
    },
    %{
      type: :person_only,
      query: "John Smith",
      weight: 0.7,
      expected_recall: :high,
      expected_precision: :low
    },
    %{
      type: :company_only,
      query: "ABC Tech",
      weight: 0.7,
      expected_recall: :high,
      expected_precision: :medium
    },
    %{
      type: :location_diacritics,
      query: "Praha",
      weight: 0.6,
      expected_recall: :high,
      expected_precision: :low
    }
  ],

  confidence_level: 0.85
}
```

#### Component Classification

**Algorithm for determining component type**:

```elixir
defp determine_component_type(component) do
  cond do
    # Czech cities (major)
    czech_city?(component) ->
      :location

    # Business suffixes (s.r.o., a.s., v.o.s., etc.)
    business_suffix?(component) ->
      :company

    # Person name patterns (first + last name)
    person_name_pattern?(component) ->
      :person

    # Address indicators
    address_pattern?(component) ->
      :address

    # Default
    true ->
      :unknown
  end
end

defp czech_city?(component) do
  component_lower = String.downcase(component)

  czech_cities = [
    "praha", "prague", "praga",
    "brno",
    "ostrava",
    "plzeň", "pilsen",
    "liberec",
    "olomouc",
    "české budějovice",
    "hradec králové",
    "ústí nad labem",
    "pardubice"
  ]

  Enum.any?(czech_cities, &String.contains?(component_lower, &1))
end

defp business_suffix?(component) do
  component_lower = String.downcase(component)

  Enum.any?(
    ["s.r.o.", "a.s.", "v.o.s.", "k.s.", "s.p.", "spol.", "company", "tech", "group"],
    &String.contains?(component_lower, &1)
  )
end
```

#### Variation Generation

**Handle Czech diacritics and name variations**:

```elixir
defp generate_variations(component) do
  variations = [component]

  # Add without diacritics
  variations = variations ++ [remove_diacritics(component)]

  # Add common abbreviations for companies
  if business_suffix?(component) do
    variations = variations ++ generate_company_abbreviations(component)
  end

  # Add Czech location variations
  if czech_city?(component) do
    variations = variations ++ czech_location_variations(component)
  end

  Enum.uniq(variations)
end

defp remove_diacritics(text) do
  diacritics_map = %{
    "á" => "a", "Á" => "A",
    "č" => "c", "Č" => "C",
    "ď" => "d", "Ď" => "D",
    "é" => "e", "É" => "E",
    "ě" => "e", "Ě" => "E",
    "í" => "i", "Í" => "I",
    "ň" => "n", "Ň" => "N",
    "ó" => "o", "Ó" => "O",
    "ř" => "r", "Ř" => "R",
    "š" => "s", "Š" => "S",
    "ť" => "t", "Ť" => "T",
    "ú" => "u", "Ú" => "U",
    "ů" => "u", "Ů" => "U",
    "ý" => "y", "Ý" => "Y",
    "ž" => "z", "Ž" => "Z"
  }

  Enum.reduce(diacritics_map, text, fn {from, to}, acc ->
    String.replace(acc, from, to)
  end)
end

defp czech_location_variations(location) do
  location_map = %{
    "prague" => ["Praha", "Praga"],
    "praha" => ["Prague", "Praga"],
    "pilsen" => ["Plzeň"],
    "plzeň" => ["Pilsen"]
  }

  location_lower = String.downcase(location)

  Enum.find_value(location_map, [], fn {key, variations} ->
    if String.contains?(location_lower, key), do: variations
  end)
end
```

## HTTP Client & Networking

**Module**: `PrismaticCrawler.HttpClient`

### Finch Configuration

**Connection pooling for optimal performance**:

```elixir
{Finch,
  name: PrismaticCrawler.Finch,
  pools: %{
    :default => [
      size: 50,           # Connections per pool
      count: 10,          # Number of pools
      conn_opts: [
        timeout: 30_000,
        receive_timeout: 30_000,
        protocol: :http1  # Use HTTP/1.1 for broader compatibility
      ]
    ]
  }
}
```

### Request Building

**Standard request headers**:

```elixir
defp build_request(method, url, body, headers) do
  default_headers = [
    {"User-Agent", "PrismaticCrawler/1.0 Business Intelligence (+https://github.com/korczis/prismatic)"},
    {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
    {"Accept-Language", "cs,en;q=0.9"},
    {"Accept-Encoding", "gzip, deflate"},
    {"DNT", "1"},
    {"Connection", "keep-alive"},
    {"Cache-Control", "no-cache"}
  ]

  # User headers override defaults
  all_headers = Enum.uniq_by(headers ++ default_headers, fn {key, _} -> key end)

  Finch.build(method, url, all_headers, body)
end
```

### Retry Logic

**Intelligent retry with exponential backoff**:

```elixir
defp perform_request(method, url, body, headers, timeout, retries) do
  request = build_request(method, url, body, headers)

  case Finch.request(request, PrismaticCrawler.Finch, timeout: timeout) do
    {:ok, response} ->
      handle_response(response, method, url, body, headers, timeout, retries)

    {:error, reason} when retries > 0 ->
      delay = calculate_exponential_backoff(retries)
      Logger.warning("Request failed, retrying in #{delay}ms: #{inspect(reason)}")
      Process.sleep(delay)
      perform_request(method, url, body, headers, timeout, retries - 1)

    {:error, reason} ->
      Logger.error("Request failed after all retries: #{inspect(reason)}")
      {:error, reason}
  end
end

defp calculate_exponential_backoff(retries_remaining) do
  # Base delay: 1000ms
  # Exponential growth: 2^(max_retries - retries_remaining)
  base_delay = 1000
  exponent = @max_retries - retries_remaining
  delay = base_delay * :math.pow(2, exponent)

  # Add jitter to prevent thundering herd
  jitter = :rand.uniform(500)

  trunc(delay + jitter)
end
```

### Response Handling

**Handle redirects, rate limits, server errors**:

```elixir
defp handle_response(%{status: status} = response, method, url, body, headers, timeout, retries)
     when status in [429, 503, 502, 504] and retries > 0 do
  # Retry on transient errors
  delay = calculate_exponential_backoff(retries)
  Logger.warning("Received #{status}, retrying in #{delay}ms")
  Process.sleep(delay)
  perform_request(method, url, body, headers, timeout, retries - 1)
end

defp handle_response(%{status: status, headers: response_headers} = _response, method, _url, body, headers, timeout, retries)
     when status in [301, 302, 303, 307, 308] do
  # Follow redirects
  case find_location_header(response_headers) do
    nil ->
      {:error, :redirect_without_location}

    redirect_url ->
      Logger.info("Following redirect to: #{redirect_url}")
      perform_request(method, redirect_url, body, headers, timeout, retries)
  end
end

defp handle_response(%{status: 200, body: body}, _method, _url, _body, _headers, _timeout, _retries) do
  {:ok, %{status: 200, body: body}}
end

defp handle_response(%{status: status, body: body}, _method, _url, _body, _headers, _timeout, _retries) do
  {:error, {:http_error, status, body}}
end
```

## Rate Limiting & Circuit Breakers

### Global Rate Limiting

**Token bucket algorithm via ExRated**:

```elixir
# Check rate limit before each request
case ExRated.check_rate(:crawler_rate_limit, 60_000, 30) do
  {:ok, _count} ->
    # Proceed with request
    perform_request(...)

  {:error, _limit} ->
    # Rate limit exceeded, wait and retry
    Logger.warning("Rate limit exceeded, waiting...")
    Process.sleep(2000)
    get(url, headers, opts)  # Retry
end
```

**Configuration**:
- **Bucket**: `:crawler_rate_limit`
- **Time window**: `60_000` milliseconds (60 seconds)
- **Max requests**: `30` requests per window
- **Effective rate**: 0.5 requests/second = 30 requests/minute

### Registry-Specific Limits

**Different rate limits per data source**:

```elixir
@czech_registries %{
  ares: %{rate_limit: 1000},        # 1 request/second
  justice_or: %{rate_limit: 2000},  # 1 request/2 seconds
  cuzk: %{rate_limit: 3000},        # 1 request/3 seconds
  isir: %{rate_limit: 2500}         # 1 request/2.5 seconds
}

defp enforce_registry_rate_limit(registry) do
  rate_limit = @czech_registries[registry].rate_limit

  case ExRated.check_rate({:registry, registry}, rate_limit, 1) do
    {:ok, _count} -> :ok
    {:error, _limit} ->
      Process.sleep(rate_limit)
      enforce_registry_rate_limit(registry)
  end
end
```

### Circuit Breaker Pattern

**Prevent cascading failures**:

```elixir
defmodule PrismaticCrawler.CircuitBreaker do
  use GenServer

  defstruct [
    :service_name,
    :state,            # :closed | :open | :half_open
    :failure_count,
    :failure_threshold,
    :recovery_timeout,
    :last_failure_time
  ]

  @failure_threshold 5
  @recovery_timeout 30_000  # 30 seconds

  def call(service_name, fun) do
    case GenServer.call(__MODULE__, {:check_state, service_name}) do
      :closed ->
        # Circuit closed, execute normally
        execute_and_record(service_name, fun)

      :open ->
        # Circuit open, fail fast
        {:error, :circuit_open}

      :half_open ->
        # Testing recovery, execute carefully
        case execute_and_record(service_name, fun) do
          {:ok, result} ->
            GenServer.cast(__MODULE__, {:reset, service_name})
            {:ok, result}

          error ->
            GenServer.cast(__MODULE__, {:record_failure, service_name})
            error
        end
    end
  end

  defp execute_and_record(service_name, fun) do
    try do
      result = fun.()
      GenServer.cast(__MODULE__, {:record_success, service_name})
      {:ok, result}
    rescue
      error ->
        GenServer.cast(__MODULE__, {:record_failure, service_name})
        {:error, error}
    end
  end
end
```

## State Management

**Module**: `PrismaticCrawler.StateManager`

### Session State Schema

```elixir
defstruct [
  :session_id,            # Unique identifier
  :start_time,            # When session started
  :last_update,           # Last state update
  :total_urls_discovered, # URLs found
  :total_urls_processed,  # URLs successfully crawled
  :total_urls_failed,     # URLs that failed
  :current_page,          # Current pagination page
  :max_page,              # Max pages to crawl
  :visited_urls,          # MapSet of visited URLs
  :failed_urls,           # List of failed URLs with errors
  :retry_queue,           # URLs to retry
  :status,                # :pending | :in_progress | :paused | :completed | :failed
  :site_config            # Site-specific configuration
]
```

### Persistence Strategy

**ETS with disk backup**:

```elixir
def init(_opts) do
  # Create ETS table
  :ets.new(@table_name, [:named_table, :set, :public, read_concurrency: true])

  # Load from disk backup if exists
  case File.read(@backup_file) do
    {:ok, binary} ->
      state = :erlang.binary_to_term(binary)
      :ets.insert(@table_name, state)
      Logger.info("Restored #{length(state)} sessions from backup")

    {:error, :enoent} ->
      Logger.info("No backup file found, starting fresh")

    {:error, reason} ->
      Logger.error("Failed to load backup: #{inspect(reason)}")
  end

  # Schedule periodic backups
  schedule_backup()

  {:ok, %{}}
end

defp schedule_backup do
  # Backup every 5 minutes
  Process.send_after(self(), :backup_to_disk, 300_000)
end

def handle_info(:backup_to_disk, state) do
  backup_state = :ets.tab2list(@table_name)
  binary = :erlang.term_to_binary(backup_state)

  case File.write(@backup_file, binary) do
    :ok ->
      Logger.debug("State backed up to disk (#{length(backup_state)} sessions)")

    {:error, reason} ->
      Logger.error("Backup failed: #{inspect(reason)}")
  end

  schedule_backup()
  {:noreply, state}
end
```

### API Reference

```elixir
@spec init_session(site :: String.t(), config :: map()) ::
  {:ok, session_id :: String.t()}

{:ok, session_id} = StateManager.init_session("podnikatel.cz", %{max_pages: 100})
```

```elixir
@spec get_state(session_id :: String.t()) ::
  {:ok, %StateManager{}} | {:error, :not_found}

{:ok, state} = StateManager.get_state(session_id)
```

```elixir
@spec update_progress(session_id :: String.t(), updates :: map()) :: :ok

StateManager.update_progress(session_id, %{
  current_page: 5,
  total_urls_processed: 123,
  status: :in_progress
})
```

```elixir
@spec mark_visited(session_id :: String.t(), url :: String.t()) :: :ok

StateManager.mark_visited(session_id, "https://example.com/page1")
```

```elixir
@spec is_visited?(session_id :: String.t(), url :: String.t()) :: boolean()

if StateManager.is_visited?(session_id, url) do
  Logger.debug("Skipping already visited URL: #{url}")
else
  crawl_url(url)
end
```

## Data Extraction Patterns

### Floki-Based Extraction

**Declarative extraction rules**:

```elixir
defmodule PrismaticCrawler.Extractor do
  @moduledoc """
  Declarative data extraction using Floki.
  """

  def extract(html, rules) do
    {:ok, document} = Floki.parse_document(html)
    extract_fields(document, rules)
  end

  defp extract_fields(document, rules) when is_map(rules) do
    Enum.reduce(rules, %{}, fn {field, rule}, acc ->
      value = extract_field(document, rule)
      Map.put(acc, field, value)
    end)
  end

  defp extract_field(document, {:css, selector, :text}) do
    document
    |> Floki.find(selector)
    |> Floki.text()
    |> String.trim()
  end

  defp extract_field(document, {:css, selector, {:attr, attr_name}}) do
    document
    |> Floki.find(selector)
    |> Floki.attribute(attr_name)
    |> List.first()
  end

  defp extract_field(document, {:css, selector, :text, :list}) do
    document
    |> Floki.find(selector)
    |> Enum.map(&Floki.text/1)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp extract_field(document, {:css, selector, :text, transformer})
       when is_function(transformer) do
    document
    |> extract_field({:css, selector, :text})
    |> transformer.()
  end

  defp extract_field(document, {:nested, parent_selector, child_rules}) do
    document
    |> Floki.find(parent_selector)
    |> Enum.map(&extract_fields(&1, child_rules))
  end
end
```

**Example extraction rules**:

```elixir
rules = %{
  # Simple text extraction
  title: {:css, "h1.article-title", :text},

  # Attribute extraction
  url: {:css, "a.link", {:attr, "href"}},

  # List extraction
  tags: {:css, ".tag", :text, :list},

  # Transformed extraction
  published_date: {:css, ".date", :text, &parse_czech_date/1},

  # Nested extraction
  author: {:nested, ".author", %{
    name: {:css, ".author-name", :text},
    email: {:css, ".author-email", {:attr, "href"}}
  }},

  # Multiple nested (list of objects)
  comments: {:nested, ".comment", %{
    author: {:css, ".comment-author", :text},
    text: {:css, ".comment-text", :text},
    date: {:css, ".comment-date", :text, &parse_czech_date/1}
  }}
}

data = Extractor.extract(html, rules)
```

### Data Normalization

**Transform extracted data to consistent format**:

```elixir
defmodule PrismaticCrawler.Normalizer do
  @doc """
  Normalize company data from various sources to unified schema.
  """
  def normalize_company_data(data, source) do
    %{
      # Unified fields
      name: normalize_name(data.name),
      ico: normalize_ico(data.ico),
      address: normalize_address(data.address),
      industry: normalize_industry(data.industry),
      contacts: normalize_contacts(data),

      # Metadata
      source: source,
      extracted_at: DateTime.utc_now(),
      confidence_score: calculate_confidence(data),
      raw_data: data  # Keep original for debugging
    }
  end

  defp normalize_ico(ico) when is_binary(ico) do
    # Remove spaces, ensure 8 digits
    ico
    |> String.replace(~r/\s/, "")
    |> String.pad_leading(8, "0")
  end

  defp normalize_address(address) do
    # Parse Czech address format
    # "Praha 1, Václavské náměstí 1, 110 00"
    # => %{city: "Praha 1", street: "Václavské náměstí 1", zip: "110 00"}

    case Regex.run(~r/^(.+?),\s*(.+?),\s*(\d{3}\s*\d{2})$/, address) do
      [_, city, street, zip] ->
        %{
          city: String.trim(city),
          street: String.trim(street),
          zip: String.trim(zip),
          full: address
        }

      _ ->
        %{full: address}
    end
  end

  defp normalize_contacts(data) do
    %{
      phone: normalize_phone(data[:phone]),
      email: normalize_email(data[:email]),
      website: normalize_url(data[:website])
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp normalize_phone(nil), do: nil
  defp normalize_phone(phone) do
    # Normalize Czech phone: +420 123 456 789
    phone
    |> String.replace(~r/\s/, "")
    |> String.replace(~r/^00420/, "+420")
    |> String.replace(~r/^420/, "+420")
  end

  defp calculate_confidence(data) do
    # Score based on completeness
    fields = [:name, :ico, :address, :industry, :phone, :email]
    present_fields = Enum.count(fields, &Map.has_key?(data, &1))

    present_fields / length(fields)
  end
end
```

## Storage Integration

### Persistence to Ecto

**Save crawled data to database**:

```elixir
defmodule PrismaticCrawler.Storage do
  alias PrismaticStorage.Adapter.Ecto

  def save_company(company_data) do
    # Prepare data for storage
    storage_data = %{
      id: company_data.ico,
      data: %{
        name: company_data.name,
        address: company_data.address,
        industry: company_data.industry,
        contacts: company_data.contacts
      },
      metadata: %{
        source: company_data.source,
        extracted_at: company_data.extracted_at,
        confidence_score: company_data.confidence_score
      }
    }

    # Save to Ecto adapter
    case Ecto.put(storage_data) do
      {:ok, _} ->
        Logger.info("Saved company: #{company_data.name} (#{company_data.ico})")
        :ok

      {:error, reason} ->
        Logger.error("Failed to save company: #{inspect(reason)}")
        {:error, reason}
    end
  end

  def get_company(ico) do
    case Ecto.get(ico) do
      {:ok, company} -> {:ok, company}
      {:error, :not_found} -> {:error, :not_found}
    end
  end
end
```

### Indexing to Meilisearch

**Full-text search indexing**:

```elixir
defmodule PrismaticCrawler.Indexer do
  @meilisearch_url "http://localhost:7700"
  @index_name "czech_companies"

  def index_company(company_data) do
    # Prepare search document
    document = %{
      id: company_data.ico,
      name: company_data.name,
      industry: company_data.industry,
      location: extract_city(company_data.address),
      searchable_text: build_searchable_text(company_data),
      extracted_at: DateTime.to_unix(company_data.extracted_at),
      confidence_score: company_data.confidence_score
    }

    # Add to Meilisearch
    url = "#{@meilisearch_url}/indexes/#{@index_name}/documents"

    case HttpClient.post(url, Jason.encode!([document]), [{"Content-Type", "application/json"}]) do
      {:ok, %{status: 202}} ->
        Logger.info("Indexed company: #{company_data.name}")
        :ok

      {:error, reason} ->
        Logger.error("Failed to index: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp build_searchable_text(company_data) do
    [
      company_data.name,
      company_data.ico,
      company_data.industry,
      company_data.address.full,
      company_data.contacts[:email],
      company_data.contacts[:phone]
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" ")
  end
end
```

## Testing Strategy

### Unit Tests

**Test individual crawler components**:

```elixir
defmodule PrismaticCrawler.ExtractorTest do
  use ExUnit.Case
  alias PrismaticCrawler.Extractor

  describe "extract/2" do
    test "extracts simple text fields" do
      html = """
      <html>
        <body>
          <h1 class="title">Test Company</h1>
          <p class="description">Test description</p>
        </body>
      </html>
      """

      rules = %{
        title: {:css, ".title", :text},
        description: {:css, ".description", :text}
      }

      result = Extractor.extract(html, rules)

      assert result.title == "Test Company"
      assert result.description == "Test description"
    end

    test "extracts lists" do
      html = """
      <ul class="tags">
        <li>Tag1</li>
        <li>Tag2</li>
        <li>Tag3</li>
      </ul>
      """

      rules = %{
        tags: {:css, ".tags li", :text, :list}
      }

      result = Extractor.extract(html, rules)

      assert result.tags == ["Tag1", "Tag2", "Tag3"]
    end
  end
end
```

### Integration Tests

**Test with recorded HTTP responses (VCR pattern)**:

```elixir
defmodule PrismaticCrawler.CzechRegistryIntegrationTest do
  use ExUnit.Case
  alias PrismaticCrawler.CzechRegistryCrawler

  @moduletag :external

  setup do
    # Use recorded responses for consistent testing
    bypass = Bypass.open()
    {:ok, bypass: bypass}
  end

  test "searches ARES registry", %{bypass: bypass} do
    # Mock ARES response
    Bypass.expect_once(bypass, "GET", "/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty", fn conn ->
      Plug.Conn.resp(conn, 200, File.read!("test/fixtures/ares_response.json"))
    end)

    # Override base URL for testing
    base_url = "http://localhost:#{bypass.port}"

    {:ok, results} = CzechRegistryCrawler.search_ares("Test Company", base_url: base_url)

    assert length(results) > 0
    assert %{ico: _, name: _, address: _} = hd(results)
  end
end
```

### Property-Based Testing

**Test with random inputs**:

```elixir
defmodule PrismaticCrawler.NormalizerPropertyTest do
  use ExUnit.Case
  use PropCheck

  property "normalizing ICO always produces 8 digits" do
    forall ico <- ico_generator() do
      normalized = Normalizer.normalize_ico(ico)
      String.length(normalized) == 8 and String.match?(normalized, ~r/^\d{8}$/)
    end
  end

  defp ico_generator do
    oneof([
      # Valid IČO (1-8 digits)
      let(n <- integer(1, 99999999), do: Integer.to_string(n)),

      # IČO with spaces
      let(n <- integer(1, 99999999), do: Integer.to_string(n) |> add_spaces()),

      # Invalid inputs that should still normalize
      ""
    ])
  end

  defp add_spaces(ico) do
    # Add random spaces
    String.graphemes(ico)
    |> Enum.intersperse(" ")
    |> Enum.join()
  end
end
```

## Performance Characteristics

### Benchmarks

**Expected performance metrics**:

| Operation | p50 Latency | p95 Latency | p99 Latency | Throughput |
|-----------|-------------|-------------|-------------|------------|
| **ARES Search** | 850ms | 1.8s | 2.1s | 30 req/min |
| **Justice.cz Search** | 1.2s | 2.9s | 3.5s | 20 req/min |
| **ČÚZK Search** | 1.5s | 3.2s | 4.1s | 15 req/min |
| **Podnikatel.cz Page** | 650ms | 1.5s | 1.8s | 50 req/min |
| **State Read (ETS)** | 1ms | 3ms | 5ms | 100k ops/sec |
| **State Write (ETS)** | 2ms | 5ms | 8ms | 50k ops/sec |
| **Data Extraction (Floki)** | 15ms | 45ms | 80ms | 1k ops/sec |

### Memory Usage

**Expected memory footprint**:

- **Base application**: ~50 MB
- **Per crawler session**: ~2-5 MB
- **Finch connection pool**: ~20 MB
- **ETS state (10k sessions)**: ~100 MB

### Optimization Strategies

**Connection pooling**:
```elixir
# Reuse connections across requests
# Configured in application.ex
pools: %{
  :default => [size: 50, count: 10]
}
```

**Concurrent crawling**:
```elixir
# Use Task.async_stream for parallel processing
urls
|> Task.async_stream(&crawl_url/1, max_concurrency: 10, timeout: 30_000)
|> Enum.to_list()
```

**Lazy evaluation**:
```elixir
# Stream results instead of loading all in memory
def stream_results(session_id) do
  Stream.resource(
    fn -> init_stream(session_id) end,
    fn state -> fetch_next_batch(state) end,
    fn state -> cleanup_stream(state) end
  )
end
```

## Production Deployment

### Supervision Tree

**Robust error handling**:

```elixir
defmodule PrismaticCrawler.Application do
  use Application

  def start(_type, _args) do
    children = [
      # HTTP client pool (critical, permanent)
      {Finch, name: PrismaticCrawler.Finch, pools: finch_pools()},

      # State manager (critical, permanent)
      {PrismaticCrawler.StateManager, []},

      # Circuit breaker (important, transient)
      {PrismaticCrawler.CircuitBreaker, []},

      # Dynamic supervisor for crawler sessions
      {DynamicSupervisor,
        name: PrismaticCrawler.SessionSupervisor,
        strategy: :one_for_one,
        max_restarts: 10,
        max_seconds: 60}
    ]

    opts = [strategy: :one_for_one, name: PrismaticCrawler.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
```

### Health Monitoring

**Health check endpoint**:

```elixir
defmodule PrismaticCrawler.Health do
  def health_check do
    %{
      finch_pool: check_finch(),
      state_manager: check_state_manager(),
      active_sessions: count_active_sessions(),
      rate_limit_status: check_rate_limits(),
      circuit_breakers: check_circuit_breakers(),
      timestamp: DateTime.utc_now()
    }
  end

  defp check_finch do
    # Test connection
    case HttpClient.get("https://www.google.com", [], timeout: 5000) do
      {:ok, _} -> :healthy
      {:error, _} -> :unhealthy
    end
  end

  defp check_state_manager do
    if Process.whereis(PrismaticCrawler.StateManager) do
      :healthy
    else
      :unhealthy
    end
  end

  defp count_active_sessions do
    # Query ETS for active sessions
    :ets.select_count(:crawler_state, [{{:_, %{status: :in_progress}, :_}, [], [true]}])
  end
end
```

### Telemetry Integration

**Emit telemetry events**:

```elixir
# In HttpClient
:telemetry.execute(
  [:prismatic_crawler, :request, :start],
  %{system_time: System.system_time()},
  %{url: url, method: method}
)

# On success
:telemetry.execute(
  [:prismatic_crawler, :request, :stop],
  %{duration: duration, system_time: System.system_time()},
  %{url: url, method: method, status: status}
)

# On error
:telemetry.execute(
  [:prismatic_crawler, :request, :exception],
  %{duration: duration, system_time: System.system_time()},
  %{url: url, method: method, error: error}
)
```

**Telemetry handler example**:

```elixir
defmodule PrismaticCrawler.Telemetry do
  require Logger

  def attach do
    events = [
      [:prismatic_crawler, :request, :start],
      [:prismatic_crawler, :request, :stop],
      [:prismatic_crawler, :request, :exception]
    ]

    :telemetry.attach_many(
      "prismatic-crawler-telemetry",
      events,
      &handle_event/4,
      nil
    )
  end

  defp handle_event([:prismatic_crawler, :request, :stop], measurements, metadata, _config) do
    Logger.info("Request completed",
      url: metadata.url,
      duration_ms: System.convert_time_unit(measurements.duration, :native, :millisecond),
      status: metadata.status
    )
  end

  defp handle_event([:prismatic_crawler, :request, :exception], measurements, metadata, _config) do
    Logger.error("Request failed",
      url: metadata.url,
      duration_ms: System.convert_time_unit(measurements.duration, :native, :millisecond),
      error: inspect(metadata.error)
    )
  end

  defp handle_event(_, _, _, _), do: :ok
end
```

## API Reference

### Complete Module Reference

#### PrismaticCrawler.CzechRegistryCrawler

```elixir
@spec investigate(target_name :: String.t(), opts :: keyword()) ::
  {:ok, investigation_id :: String.t()} | {:error, reason :: term()}

@spec get_progress(investigation_id :: String.t()) :: map()

@spec get_results(investigation_id :: String.t()) :: map()

@spec cancel_investigation(investigation_id :: String.t()) :: :ok
```

#### PrismaticCrawler.PodnikatelCrawler

```elixir
@spec search_company(company_name :: String.t(), opts :: keyword()) ::
  {:ok, pid()} | {:error, reason :: term()}

@spec get_progress(company_name :: String.t()) :: map()

@spec get_companies(company_name :: String.t()) :: list(map())

@spec pause_search(company_name :: String.t()) :: :ok

@spec resume_search(company_name :: String.t()) :: :ok
```

#### PrismaticCrawler.SearchStrategy

```elixir
@spec analyze_query(query_string :: String.t()) :: %SearchStrategy{}
```

#### PrismaticCrawler.HttpClient

```elixir
@spec get(url :: String.t(), headers :: list(), opts :: keyword()) ::
  {:ok, %{status: integer(), body: String.t()}} | {:error, reason :: term()}

@spec post(url :: String.t(), body :: String.t(), headers :: list(), opts :: keyword()) ::
  {:ok, %{status: integer(), body: String.t()}} | {:error, reason :: term()}
```

#### PrismaticCrawler.StateManager

```elixir
@spec init_session(site :: String.t(), config :: map()) ::
  {:ok, session_id :: String.t()}

@spec get_state(session_id :: String.t()) ::
  {:ok, %StateManager{}} | {:error, :not_found}

@spec update_progress(session_id :: String.t(), updates :: map()) :: :ok

@spec mark_visited(session_id :: String.t(), url :: String.t()) :: :ok

@spec is_visited?(session_id :: String.t(), url :: String.t()) :: boolean()
```

---

**Documentation Version**: 0.1.0
**Last Updated**: 2025-10-01
**Maintainer**: Prismatic Platform Team

For additional documentation:
- **[README.md](./README.md)** - Quick start guide and overview
- **[AGENTS.md](./AGENTS.md)** - AI agent deployment guide
- **[Root Documentation](../../CLAUDE.md)** - Platform architecture
- **[Czech OSINT Knowledge](../../../.claude/knowledge/06-osint/27k-sources/CZ/)** - Registry documentation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
