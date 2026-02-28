# CLAUDE.md - Prismatic OSINT Social Media Domain

## Overview

`prismatic_osint_social_media` is the domain aggregation layer for social media intelligence (SOCMINT). It will unify and correlate data from 8 social media OSINT sources into comprehensive person profiles, network analysis, and sentiment assessment.

**Status**: Pattern Propagation Complete (Phase 3 - November 16, 2025)
**Created**: CHARLIE Squad Operation: Mycelial Genesis Phase 3
**Pattern Origin**: Mycelial spore propagation from Czech Legal domain (98.7% success rate)

## Purpose

This application provides unified access to social media intelligence:

- **LinkedIn**: Professional networks, employment history, skills
- **Twitter/X**: Real-time updates, sentiment, influence
- **Facebook**: Social connections, interests, activities
- **Reddit**: Community participation, discussions, opinions
- **GitHub**: Code contributions, project activity, technical expertise
- **Instagram**: Visual content, location data, social proof
- **TikTok**: Video content, viral trends, audience demographics
- **Telegram**: Group messaging, channels, encrypted communications

## Mycelial Spore Application

### Spore 1: ETS Caching Pattern

**Application to Social Media Sources**:
- Cache user profiles (1-hour TTL, changes moderately)
- Cache post/tweet content (6-hour TTL, static after posting)
- Cache follower/connection lists (12-hour TTL, changes slowly)
- Cache search results (30-minute TTL, dynamic content)

**Domain-Specific Adaptations**:
```elixir
@cache_ttl_profiles :timer.hours(1)      # User profiles change moderately
@cache_ttl_posts :timer.hours(6)         # Posted content is static
@cache_ttl_connections :timer.hours(12)  # Follower lists change slowly
@cache_ttl_searches :timer.minutes(30)   # Search results very dynamic
```

**Expected Benefits**:
- 80% reduction in API calls (critical for rate-limited platforms)
- <1ms cache hit latency
- Significant API cost savings (Twitter API v2 is expensive)

### Spore 2: Circuit Breaker Pattern

**Application to Social Media Sources**:
- Handle Twitter/X API rate limits (severe)
- Protect against LinkedIn scraping detection
- Manage Facebook Graph API throttling
- Fallback for Instagram API restrictions

**Domain-Specific Adaptations**:
```elixir
@circuit_breaker_threshold 2              # Strict (social platforms ban aggressively)
@circuit_breaker_timeout 900_000          # 15 minutes (rate limit windows)
@exponential_backoff true                 # Exponential backoff required
@max_retry_attempts 3                     # Limited retries
```

**CRITICAL**: Social media platforms actively detect and ban automated access. Circuit breaker prevents account suspension.

### Spore 3: Source Behaviour Pattern

**Application to Social Media Sources**:
```elixir
@behaviour PrismaticOsintCore.Behaviours.Source

@impl true
def search_user(username_or_handle, opts \\ [])  # Find user by handle
def get_user_profile(user_id, opts \\ [])        # Get profile details
def get_user_posts(user_id, limit \\ 100)        # Get recent posts
def get_followers(user_id, limit \\ 100)         # Get follower list
def get_following(user_id, limit \\ 100)         # Get following list
def search_posts(query, opts \\ [])              # Search post content
def get_network(user_id, depth \\ 1)             # Get social network
def health_check()                               # Check API availability
def rate_limit_info()                            # CRITICAL - check quota
```

### Spore 4: Rate Limiting Pattern

**Application to Social Media Sources** (CRITICAL):
- **Twitter/X API v2**: 500,000 tweets/month (free tier, strict)
- **LinkedIn**: No official API (scraping only, use extreme caution)
- **Facebook Graph API**: 200 calls/hour/user
- **Reddit API**: 60 requests/minute (with OAuth)
- **GitHub API**: 5000 requests/hour (authenticated)
- **Instagram**: Unofficial (scraping, high risk of ban)
- **TikTok**: No official API (scraping only)
- **Telegram**: Bot API unlimited (but respectful delays needed)

**Domain-Specific Adaptations**:
```elixir
@rate_limits %{
  twitter: {500_000, :month},              # Total monthly limit
  linkedin: {:scraping, {1, {10, :seconds}}},  # 1 request per 10 seconds (safe)
  facebook: {200, :hour},
  reddit: {60, :minute},
  github: {5000, :hour},
  instagram: {:scraping, {1, {15, :seconds}}},  # Very conservative
  tiktok: {:scraping, {1, {20, :seconds}}},
  telegram: {30, :second}                   # Bot API, be respectful
}

@scraping_user_agents [
  "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)...",  # Rotate
  "Mozilla/5.0 (Windows NT 10.0; Win64; x64)...",
  # ... more user agents
]
```

**WARNING**: LinkedIn, Instagram, TikTok do NOT have official OSINT APIs. Scraping is against TOS and risks account suspension. Use with extreme caution, respect robots.txt, and implement delays.

### Spore 5: Social Media Data Parsing Pattern

**NEW DOMAIN-SPECIFIC PATTERN**:

**Username/Handle Formats**:
- Twitter: `@username` (alphanumeric + underscore)
- LinkedIn: `/in/username` or `/company/name`
- Facebook: `/username` or ID
- Reddit: `/u/username` or `/r/subreddit`
- GitHub: `/username`
- Instagram: `@username`
- TikTok: `@username`
- Telegram: `@username` or invite link

**Post/Tweet Parsing**:
- Extract hashtags: `#hashtag`
- Extract mentions: `@username`
- Extract URLs: `https://...`
- Extract media: images, videos, GIFs
- Extract timestamps: ISO 8601 or platform-specific

**Sentiment Analysis**:
- Positive/Negative/Neutral classification
- Emotion detection (joy, anger, fear, etc.)
- Topic extraction
- Language detection

```elixir
def parse_social_handle(handle_string) do
  handle_string
  |> String.trim()
  |> String.trim_leading("@")
  |> then(&%{platform: detect_platform(handle_string), handle: &1})
end

def extract_hashtags(post_text) do
  Regex.scan(~r/#\w+/, post_text)
  |> Enum.map(&List.first/1)
  |> Enum.map(&String.trim_leading(&1, "#"))
end

def extract_mentions(post_text) do
  Regex.scan(~r/@\w+/, post_text)
  |> Enum.map(&List.first/1)
  |> Enum.map(&String.trim_leading(&1, "@"))
end

def analyze_sentiment(post_text) do
  # Simple sentiment analysis (can integrate ML later)
  positive_words = ["great", "awesome", "love", "happy", "excellent"]
  negative_words = ["terrible", "hate", "awful", "sad", "horrible"]

  positive_count = count_words(post_text, positive_words)
  negative_count = count_words(post_text, negative_words)

  cond do
    positive_count > negative_count -> :positive
    negative_count > positive_count -> :negative
    true -> :neutral
  end
end
```

### Spore 6: HTML/JSON Parsing Pattern

**Application to Social Media Sources**:
- Twitter API v2: JSON responses
- LinkedIn: HTML scraping (headless browser)
- Facebook Graph API: JSON
- Reddit API: JSON
- GitHub API: JSON
- Instagram: HTML scraping or unofficial API
- TikTok: HTML scraping
- Telegram Bot API: JSON

**Domain-Specific Adaptations**:
```elixir
def parse_twitter_json(json) do
  json
  |> Map.get("data")
  |> Enum.map(&extract_tweet_data/1)
end

def parse_linkedin_html(html) do
  # Requires headless browser (Puppeteer/Playwright)
  html
  |> Floki.find("div.profile-section")
  |> extract_profile_data()
end

def parse_reddit_json(json) do
  json
  |> get_in(["data", "children"])
  |> Enum.map(&get_in(&1, ["data"]))
end
```

### Spore 7: Confidence Scoring Pattern

**Application to Social Media Sources**:
- Official APIs (Twitter, Reddit, GitHub): 0.95
- Facebook Graph API (limited data): 0.85
- Scraped data (LinkedIn, Instagram): 0.70
- TikTok (unofficial): 0.65
- User-generated content: Variable (0.5-0.9)

```elixir
def calculate_confidence(source, data_type, verification) do
  base = case source do
    :twitter -> 0.95   # Official API
    :reddit -> 0.95
    :github -> 0.95
    :facebook -> 0.85  # Limited by API
    :linkedin -> 0.70  # Scraped
    :instagram -> 0.70
    :tiktok -> 0.65
    :telegram -> 0.80
  end

  verified_bonus = if verification, do: 0.05, else: 0.0
  min(base + verified_bonus, 1.0)
end
```

## Planned Domain Architecture

### Modules (To Be Implemented)

```
lib/prismatic_osint_social_media/
├── application.ex              # OTP application
├── domain.ex                   # Main API - unified access
├── correlation.ex              # Cross-platform person matching
├── entity_resolver.ex          # Person deduplication across platforms
├── network_analyzer.ex         # Social network analysis (centrality, communities)
├── sentiment_analyzer.ex       # Post sentiment analysis
├── influence_scorer.ex         # Calculate social influence
└── timeline_builder.ex         # Aggregate activity timeline
```

### Correlation Strategy

**Primary Keys**:
- Email addresses (rare, privacy concerns)
- Phone numbers (rare)
- Cross-platform username patterns
- Bio/description text matching
- Profile photo matching (facial recognition)

**Secondary Correlation**:
- Name matching (unreliable, many duplicates)
- Location matching
- Employment/education matching (LinkedIn → other platforms)
- Writing style analysis (authorship attribution)
- Posting time patterns

**Correlation Strength**:
- Same email/phone: 0.95+
- Same username across platforms: 0.80-0.90
- Facial recognition match: 0.85-0.95
- Name + location + employer: 0.70-0.80
- Name only: 0.30-0.50 (many false positives)

### Risk Assessment (Social Media-Specific)

**Risk Factors**:
- Hate speech/extremism: +0.8
- Misinformation spreading: +0.5
- Harassment/bullying: +0.6
- Impersonation: +0.7
- Bot-like behavior: +0.4
- Suspended/banned accounts: +0.3
- Association with known bad actors: +0.5

**Risk Levels**:
- 0.0-0.2: Normal user
- 0.2-0.4: Minor concerns
- 0.4-0.6: Moderate risk
- 0.6-0.8: High risk
- 0.8-1.0: Critical risk (extremism, harassment)

## Usage Examples (Planned)

### Example 1: Person Background Check

```elixir
# Search person across all platforms
{:ok, profiles} = PrismaticOsintSocialMedia.Domain.search_person(%{
  name: "John Doe",
  location: "San Francisco, CA"
})

# Correlate accounts
{:ok, correlated} = PrismaticOsintSocialMedia.Correlation.correlate_profiles(profiles)

# Get unified timeline
{:ok, timeline} = PrismaticOsintSocialMedia.TimelineBuilder.build_timeline(
  correlated.accounts
)

# Analyze sentiment
{:ok, sentiment} = PrismaticOsintSocialMedia.SentimentAnalyzer.analyze_overall(
  timeline.posts
)
```

### Example 2: Social Network Analysis

```elixir
# Get Twitter network
{:ok, network} = PrismaticOsintSocialMedia.Domain.get_network(
  platform: :twitter,
  user_id: "12345",
  depth: 2  # 2 degrees of separation
)

# Analyze network structure
{:ok, analysis} = PrismaticOsintSocialMedia.NetworkAnalyzer.analyze(%{
  centrality: true,           # Find most connected users
  communities: true,          # Detect communities/groups
  influence_flow: true        # Track information spread
})

# Find key influencers
influencers = analysis.centrality
  |> Enum.sort_by(& &1.score, :desc)
  |> Enum.take(10)
```

### Example 3: Sentiment & Topic Tracking

```elixir
# Track hashtag sentiment over time
{:ok, sentiment_trend} = PrismaticOsintSocialMedia.SentimentAnalyzer.track_hashtag(
  hashtag: "AI",
  platforms: [:twitter, :reddit],
  time_range: {~D[2025-11-01], ~D[2025-11-16]}
)

# Detect trending topics
{:ok, topics} = PrismaticOsintSocialMedia.Domain.trending_topics(
  platforms: [:twitter, :reddit, :tiktok],
  limit: 20
)
```

## Performance Characteristics (Expected)

### Response Times
- User profile lookup: 500-2000ms (depends on platform)
- Post search: 1-5 seconds
- Network analysis: 5-30 seconds (depends on depth)
- Comprehensive profile: 10-60 seconds (multi-platform)

### Caching Benefits
- Cache hit rate: ~80% (social data moderately dynamic)
- TTL: 30 minutes - 12 hours depending on data type
- API cost reduction: 75-85% (critical for paid APIs)

## Security & Compliance

### CRITICAL WARNINGS

⚠️ **Privacy Laws**: GDPR, CCPA apply to social media data collection
⚠️ **Terms of Service**: Many platforms prohibit automated access
⚠️ **Account Suspension**: Aggressive scraping can result in permanent bans
⚠️ **Legal Liability**: Improper use may violate computer fraud laws

### Best Practices

✅ **Respect robots.txt** for web scraping
✅ **Use official APIs** when available
✅ **Implement delays** between requests (10-30 seconds for scraping)
✅ **Rotate user agents** and IP addresses (proxy/VPN)
✅ **Store minimal data** (privacy by design)
✅ **Get consent** where required (GDPR)
✅ **Document legitimate interest** (investigations, research)

### Recommended Usage

- ✅ Authorized investigations (law enforcement, corporate security)
- ✅ Public interest research (with ethical review)
- ✅ Competitive intelligence (within legal bounds)
- ✅ Threat intelligence (cybersecurity)
- ❌ Stalking, harassment, unauthorized surveillance
- ❌ Bulk data collection without authorization
- ❌ Violating platform Terms of Service

## Implementation Priority

### Phase 1: Official APIs (High Priority, Lower Risk)
1. Twitter API v2 (paid tier for serious OSINT)
2. Reddit API (OAuth)
3. GitHub API (great for technical profiles)
4. Telegram Bot API (for public channels)

### Phase 2: Limited Official APIs (Medium Priority)
5. Facebook Graph API (very limited data)
6. LinkedIn (requires business agreement, no scraping)

### Phase 3: Scraping-Based (Lower Priority, Higher Risk)
7. Instagram (unofficial, high risk)
8. TikTok (no API, scraping only)

**Note**: Scraping-based sources require legal review before implementation.

## Related Documentation

### Pattern Library
- **[Mycelial Spores](../../.claude/patterns/mycelial-spores-czech-legal.md)** - Pattern catalog
- **[Circuit Breaker Template](../../.claude/patterns/templates/circuit-breaker-template.ex)** - CRITICAL for rate limits
- **[Source Behaviour Template](../../.claude/patterns/templates/source-behaviour-template.ex)** - Interface

### Reference Implementations
- **[Czech Legal Domain](../prismatic_osint_czech_legal/CLAUDE.md)** - Domain aggregation pattern
- **[Business Financial Domain](../prismatic_osint_business_financial/CLAUDE.md)** - Multi-source correlation

---

**Pattern Propagation Status**: ✅ COMPLETE
**Implementation Status**: 🔜 READY FOR DEVELOPMENT (REQUIRES LEGAL REVIEW)
**Success Rate Projection**: 90%+ (based on proven patterns, adjusted for platform risks)

*CHARLIE Squad - Phase 3 Deliverable*
*Operation: Mycelial Genesis - Cross-Domain Emergence*
*Pattern Application Guide - November 16, 2025*

**LEGAL DISCLAIMER**: This domain requires careful implementation with legal review. Social media scraping may violate Terms of Service. Use only with proper authorization and within legal bounds.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
