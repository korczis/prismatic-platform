# Czech Legal OSINT - Scalable Architecture V2

**Target**: 150 data sources, 15,000 entities, 150,000 records
**Status**: Design Phase
**Date**: 2025-10-05

## 🎯 Scale Requirements

| Metric | Current | Target | Multiplier |
|--------|---------|--------|------------|
| Data Sources | 6 | 150 | 25x |
| Entities | ~100 | 15,000 | 150x |
| Records | ~1,000 | 150,000 | 150x |
| Response Time | <1s | <1s | Maintain |
| Availability | 99% | 99.9% | Improve |

## 📊 Data Source Categories (150 total)

### 1. Czech Government Sources (50 sources)

#### Justice & Legal (15 sources)
1. justice.cz - Commercial Register (Obchodní rejstřík)
2. justice.cz - Sbírka listin (Collection of Documents)
3. justice.cz - Insolvency Register (Insolvenční rejstřík)
4. justice.cz - Court decisions database
5. justice.cz - Enforcement proceedings
6. justice.cz - Corporate bonds register
7. justice.cz - Associations register
8. justice.cz - Foundations register
9. justice.cz - Trade unions register
10. nsoud.cz - Supreme Court decisions
11. nssoud.cz - Supreme Administrative Court
12. usoud.cz - Constitutional Court decisions
13. infosoud.cz - Court proceedings tracker
14. isvks.cz - Public contracts supervision
15. isvzcr.cz - Public procurement portal

#### Business & Economic (15 sources)
16. ARES - Basic economic registry
17. ARES - ROS (Standard registry of production)
18. ARES - RES (Economic subjects registry)
19. ARES - RUIAN (Addresses registry)
20. ARES - NACE classification
21. RŽP - Trade licensing register
22. cedr.mfcr.cz - Central register of contracts
23. smlouvy.gov.cz - Public contracts register
24. hlidacstatu.cz - State watcher database
25. cnb.cz - Banking licenses
26. cnb.cz - Financial institutions register
27. cnb.cz - Exchange rates archive
28. statistika.cz - Statistical data
29. mfcr.cz - Ministry of Finance data
30. mpo.cz - Ministry of Industry data

#### Property & Cadastre (10 sources)
31. ČÚZK - Cadastre of real estate
32. ČÚZK - Land registry (LV)
33. ČÚZK - Building registry
34. ČÚZK - Land use planning
35. ČÚZK - RUIAN addresses
36. ČÚZK - Geodetic points
37. ČÚZK - Historical cadastre
38. ČÚZK - Territorial units
39. ČÚZK - Parcels registry
40. ČÚZK - Ownership changes log

#### Other Government (10 sources)
41. mdcr.cz - Transport registry
42. szif.cz - Agricultural subsidies
43. dspace.cvut.cz - Academic publications
44. techlib.cz - Technical library
45. nkp.cz - National library catalog
46. mvcr.cz - Ministry of Interior data
47. policie.cz - Police registry
48. mzp.cz - Environmental data
49. czso.cz - Statistical office
50. uzis.cz - Health statistics

### 2. EU & International Sources (50 sources)

#### EU Legal & Business (20 sources)
51. EUR-Lex - EU legislation database
52. ECLI - European Case Law Identifier
53. e-Justice Portal - EU justice portal
54. EBR - European Business Register
55. BRIS - Business Registers Interconnection System
56. EORI - Economic Operators Registration
57. VIES - VAT Information Exchange System
58. TED - Tenders Electronic Daily
59. EU Sanctions Portal
60. EU Transparency Register
61. EU Lobbying Register
62. CORDIS - Research projects
63. Eurostat - Statistical data
64. ECA - Court of Auditors reports
65. OLAF - Anti-fraud office data
66. EUIPO - Trademarks database
67. EPO - European patents
68. EU Competition cases
69. State aid register
70. EU funding database

#### International Registers (20 sources)
71. GLEIF - Legal Entity Identifier
72. OpenCorporates - Global company data
73. ICIJ - Offshore Leaks Database
74. FATF - Financial Action Task Force
75. Interpol - International notices
76. UN Sanctions Lists
77. OFAC - US Sanctions
78. UK Sanctions List
79. EU Consolidated Sanctions
80. World Bank Debarment
81. ADB Sanctions
82. EBRD Integrity
83. Transparency International CPI
84. OECD Anti-Bribery Convention
85. Basel AML Index
86. Egmont Group FIUs
87. Wolfsberg Group
88. MONEYVAL reports
89. GRECO evaluations
90. IESBA Ethics code

#### Specialized International (10 sources)
91. Companies House UK
92. SEC Edgar (US)
93. BaFin Germany
94. AFM Netherlands
95. AMF France
96. CONSOB Italy
97. CNMV Spain
98. FCA UK
99. FINMA Switzerland
100. DNB Netherlands

### 3. Alternative & OSINT Sources (50 sources)

#### Media & News (15 sources)
101. ČTK - Czech Press Agency
102. Seznam Zprávy
103. iDNES.cz archive
104. Aktuálně.cz
105. Novinky.cz
106. E15.cz - Business news
107. EuroZprávy.cz
108. Deník.cz - Regional news
109. Lidovky.cz
110. Hospodářské noviny
111. Česká justice (časopis)
112. Legal news aggregator
113. Court reporters network
114. Investigative journalism DB
115. Press releases archive

#### Social & Professional (15 sources)
116. LinkedIn CZ profiles
117. LinkedIn company pages
118. Xing.com profiles
119. AngelList startups
120. Crunchbase companies
121. PitchBook data
122. ZoomInfo contacts
123. Hunter.io emails
124. RocketReach contacts
125. Lusha business data
126. Clearbit enrichment
127. FullContact profiles
128. People Data Labs
129. Pipl person search
130. Spokeo aggregator

#### Technical & Digital (10 sources)
131. Whois domain records
132. DNS history (SecurityTrails)
133. SSL certificates (crt.sh)
134. Shodan IoT search
135. Censys infrastructure
136. BuiltWith technology
137. Wappalyzer stack
138. GitHub organizations
139. GitLab projects
140. Bitbucket repositories

#### Specialized OSINT (10 sources)
141. archive.org - Wayback Machine
142. Google Cache
143. Bing Cache
144. Web archives
145. Screenshot services
146. Paste sites aggregator
147. Dark web monitoring
148. Breach databases (public)
149. Email breach check
150. Phone number lookup

## 🏗️ Multi-Tier Architecture

### Tier 1: Source Connectors (150 adapters)

```elixir
defmodule PrismaticWeb.CzechLegal.Sources do
  # Base connector behavior
  @callback fetch(identifier :: String.t(), opts :: keyword()) ::
    {:ok, map()} | {:error, term()}

  @callback cache_ttl() :: pos_integer()
  @callback rate_limit() :: {requests :: pos_integer(), per_seconds :: pos_integer()}
  @callback priority() :: :critical | :high | :medium | :low
end
```

**Implementation Strategy:**
- 50 sources: Direct API integration (justice.cz, ARES, etc.)
- 50 sources: Web scraping with rate limiting
- 50 sources: Third-party API aggregation

### Tier 2: Distributed Cache Layer

```elixir
# Multi-level caching for 15,000 entities

# L1: Hot cache (1,000 most accessed) - ETS
- TTL: 1 hour
- Size: ~100MB
- Hit rate target: 80%

# L2: Warm cache (5,000 recent) - Redis
- TTL: 6 hours
- Size: ~500MB
- Hit rate target: 15%

# L3: Cold storage (150,000 records) - PostgreSQL
- Permanent storage
- Full-text search indexed
- Accessed: 5% of queries
```

### Tier 3: Orchestration Layer

```elixir
defmodule PrismaticWeb.CzechLegal.Orchestrator do
  use GenServer

  @doc "Coordinate parallel fetching from 150 sources"
  def investigate(entity_id, opts) do
    # 1. Determine relevant sources (smart filtering)
    sources = select_sources(entity_id, opts)

    # 2. Check cache hierarchy (L1 -> L2 -> L3)
    cached = check_all_caches(entity_id, sources)

    # 3. Fetch missing data in parallel (max 50 concurrent)
    missing = sources -- Map.keys(cached)
    fetched = parallel_fetch(missing, entity_id, max_concurrent: 50)

    # 4. Consolidate and enrich
    consolidated = consolidate_results(cached, fetched)

    # 5. Update caches
    update_caches(entity_id, consolidated)

    {:ok, consolidated}
  end
end
```

### Tier 4: Storage Layer

```elixir
# PostgreSQL schema for 150,000 records

defmodule PrismaticWeb.CzechLegal.Schema.Investigation do
  schema "investigations" do
    field :entity_id, :string
    field :entity_type, :string  # company, person, property
    field :primary_identifier, :string  # IČO, name, etc.

    # Source data (JSONB for flexibility)
    field :source_data, :map  # {source_id => data}
    field :consolidated_profile, :map

    # Metadata
    field :data_sources_count, :integer
    field :completeness_score, :float
    field :last_updated, :utc_datetime
    field :cache_priority, :string  # hot, warm, cold

    # Search optimization
    field :search_vector, :tsvector

    timestamps()
  end
end

# Indexes for performance
- entity_id (primary lookup)
- search_vector (GIN index for full-text)
- last_updated (cache invalidation)
- completeness_score (quality filtering)
```

## 🚀 Performance Optimizations

### 1. Smart Source Selection

```elixir
defp select_sources(entity_id, opts) do
  # Don't query all 150 sources - intelligent selection

  base_sources = case entity_type(entity_id) do
    :company -> [:ares, :justice_cz, :rzp]  # Always query
    :person -> [:justice_cz, :linkedin]
    :property -> [:cuzk]
  end

  # Add based on investigation depth
  additional = case opts[:depth] do
    :comprehensive -> all_sources() -- base_sources
    :standard -> high_priority_sources() -- base_sources
    :basic -> []
  end

  # Priority-based ordering
  (base_sources ++ additional)
  |> Enum.sort_by(&source_priority/1, :desc)
  |> Enum.take(opts[:max_sources] || 30)  # Default: 30 sources max
end
```

### 2. Parallel Fetch with Circuit Breakers

```elixir
defp parallel_fetch(sources, entity_id, opts) do
  max_concurrent = opts[:max_concurrent] || 50
  timeout = opts[:timeout] || 30_000

  sources
  |> Task.async_stream(
    fn source ->
      with :ok <- check_circuit_breaker(source),
           :ok <- check_rate_limit(source),
           {:ok, data} <- fetch_from_source(source, entity_id) do
        {source, data}
      else
        {:error, reason} ->
          Logger.warning("Source #{source} failed: #{inspect(reason)}")
          record_circuit_breaker_failure(source)
          {source, %{error: reason}}
      end
    end,
    max_concurrency: max_concurrent,
    timeout: timeout,
    on_timeout: :kill_task
  )
  |> Enum.into(%{})
end
```

### 3. Progressive Loading

```elixir
# LiveView: Show results as they arrive

def handle_info({:source_result, source, data}, socket) do
  updated_results = Map.put(socket.assigns.results, source, data)
  progress = calculate_progress(updated_results, socket.assigns.total_sources)

  {:noreply,
    socket
    |> assign(:results, updated_results)
    |> assign(:progress, progress)
    |> push_event("update-chart", %{source: source, data: data})}
end
```

### 4. Intelligent Caching Strategy

```elixir
defp cache_priority(entity_id, data) do
  score =
    access_frequency(entity_id) * 0.4 +
    data_completeness(data) * 0.3 +
    entity_importance(entity_id) * 0.2 +
    recency(data) * 0.1

  cond do
    score > 0.8 -> :hot   # L1 cache (ETS)
    score > 0.5 -> :warm  # L2 cache (Redis)
    true -> :cold         # L3 storage (PostgreSQL)
  end
end
```

## 📈 Scalability Metrics

### Target Performance

| Metric | Target | Strategy |
|--------|--------|----------|
| Cold start (no cache) | <5s | 50 parallel sources, circuit breakers |
| Warm lookup (L2) | <500ms | Redis cluster |
| Hot lookup (L1) | <50ms | ETS in-memory |
| Throughput | 1000 req/min | Horizontal scaling |
| Data freshness | <6h | Smart cache invalidation |

### Resource Planning

```
# For 15,000 entities

ETS (L1 - hot 1,000):
- Memory: ~100MB
- Hit rate: 80%

Redis (L2 - warm 5,000):
- Memory: ~500MB
- Instances: 3 (HA cluster)
- Hit rate: 15%

PostgreSQL (L3 - all 150,000):
- Storage: ~50GB (compressed)
- Connections: 100 pool
- Indexes: 5GB
```

## 🔄 Implementation Phases

### Phase 1: Core Infrastructure (Week 1)
- [ ] Multi-tier cache system (ETS + Redis + PostgreSQL)
- [ ] Orchestration layer with circuit breakers
- [ ] Rate limiting per source
- [ ] Basic 50 sources integration

### Phase 2: Source Expansion (Week 2-3)
- [ ] Implement 100 additional sources
- [ ] Web scraping framework
- [ ] Third-party API integrations
- [ ] Source priority classification

### Phase 3: Intelligence Layer (Week 4)
- [ ] Smart source selection algorithm
- [ ] Data enrichment pipeline
- [ ] Cross-reference validation
- [ ] Quality scoring system

### Phase 4: UI & Monitoring (Week 5)
- [ ] Real-time progress tracking
- [ ] Source status dashboard
- [ ] Cache hit rate monitoring
- [ ] Performance analytics

### Phase 5: Testing & Optimization (Week 6)
- [ ] Load testing (15K entities)
- [ ] Performance tuning
- [ ] Cache optimization
- [ ] Production deployment

## 🎯 Success Criteria

- ✅ 150 active data sources
- ✅ 15,000 entity profiles
- ✅ 150,000 total records
- ✅ <1s response time (80% cached)
- ✅ 99.9% availability
- ✅ 90%+ test coverage
- ✅ <5s cold start time

---

**Next Steps**:
1. Implement multi-tier caching
2. Build orchestration layer
3. Deploy first 50 sources

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
