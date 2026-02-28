# Garden Inspiration Workflow

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Workflow Name**: Garden Inspiration
**Version**: 1.0.0
**Classification**: Development Research Operations
**Domain**: Pattern Discovery + Implementation Guidance
**Authority**: Garden Explorer Specialist
**Created**: 2025-12-15

## Workflow Specification

```yaml
workflow-spec:
  id: "garden-inspiration"
  name: "Garden Inspiration Workflow"
  version: "1.0.0"
  description: "Systematic exploration of garden reference repositories to discover patterns, compare implementations, and generate actionable implementation guidance for new features"

  agents:
    primary: "garden-explorer"
    support:
      - "aiad-project-analyzer"
      - "code-review-specialist"
      - "architecture-specialist"

  commands:
    primary: "/garden-explore"
    integration:
      - "/garden-search"
      - "/garden-sync"
      - "/code"

  phases:
    - id: "sync_check"
      name: "Repository Sync Check"
      duration: "1min"
      actions:
        - "check_submodule_status"
        - "pull_if_behind"
        - "report_versions"

    - id: "topic_analysis"
      name: "Topic Analysis"
      duration: "2min"
      actions:
        - "parse_user_request"
        - "identify_keywords"
        - "plan_search_strategy"

    - id: "cross_repo_search"
      name: "Cross-Repository Search"
      duration: "5min"
      actions:
        - "search_all_repos"
        - "filter_relevant_results"
        - "rank_by_relevance"

    - id: "pattern_extraction"
      name: "Pattern Extraction"
      duration: "10min"
      actions:
        - "analyze_implementations"
        - "extract_common_patterns"
        - "identify_variations"
        - "document_approaches"

    - id: "comparison"
      name: "Implementation Comparison"
      duration: "5min"
      actions:
        - "compare_approaches"
        - "identify_pros_cons"
        - "rank_by_fit"

    - id: "synthesis"
      name: "Inspiration Synthesis"
      duration: "5min"
      actions:
        - "generate_recommendations"
        - "create_implementation_plan"
        - "provide_code_templates"

  total_duration: "~28min"
  read_only: true

  triggers:
    - event: "feature_planning"
      condition: "needs_reference_implementation"
    - event: "architectural_decision"
      condition: "needs_pattern_comparison"
    - event: "manual"
      command: "/garden-inspire"

  outputs:
    - type: "exploration_report"
      format: "markdown"
      location: "stdout"
    - type: "extracted_patterns"
      format: "code_snippets"
      location: "stdout"
    - type: "implementation_plan"
      format: "checklist"
      location: "stdout"

  metadata:
    category: "development"
    priority: "normal"
    source: ".aiad/workflows/garden-inspiration.workflow.md"
    aiad_version: "1.0.0"
```

## Purpose

The Garden Inspiration Workflow provides a structured approach to mining knowledge from reference repositories. Instead of ad-hoc searching, it follows a systematic process to ensure comprehensive coverage and actionable output.

## Garden Repository Catalog

```yaml
repositories:
  platform:
    url: "git@gitlab.com:korczis/platform.git"
    type: "monorepo"
    languages: ["elixir", "typescript", "rust"]
    features: ["microservices", "api", "web_apps"]

  prismatic:
    url: "git@gitlab.com:korczis/prismatic.git"
    type: "umbrella"
    languages: ["elixir"]
    features: ["phoenix", "liveview", "ecto"]

  prismatic-legacy:
    url: "git@gitlab.com:korczis/prismatic-legacy.git"
    type: "umbrella"
    languages: ["elixir"]
    features: ["phoenix", "legacy_patterns"]

  code-weaver:
    url: "git@gitlab.com:korczis/code-weaver.git"
    type: "tool"
    languages: ["varies"]
    features: ["code_generation"]

  crisstal:
    url: "git@gitlab.com:korczis/crisstal.git"
    type: "application"
    languages: ["elixir"]
    features: ["data_processing"]

  prismatic-scrapper:
    url: "git@gitlab.com:korczis/prismatic-scrapper.git"
    type: "crawler"
    languages: ["elixir"]
    features: ["web_scraping", "data_extraction"]

  comtesse:
    url: "git@gitlab.com:korczis/comtesse.git"
    type: "application"
    languages: ["elixir"]
    features: ["varies"]

  GHT:
    url: "git@gitlab.com:korczis/GHT.git"
    type: "tool"
    languages: ["varies"]
    features: ["github_tools"]

  sig:
    url: "git@gitlab.com:korczis/sig.git"
    type: "library"
    languages: ["varies"]
    features: ["signals"]

  hydra:
    url: "git@gitlab.com:korczis/hydra.git"
    type: "application"
    languages: ["elixir"]
    features: ["multi_headed"]

  simple_geocoder:
    url: "git@gitlab.com:korczis/simple_geocoder.git"
    type: "library"
    languages: ["elixir"]
    features: ["geocoding", "api_integration"]
```

## Workflow Phases

### Phase 1: Repository Sync Check (1 min)

Ensure all garden repositories are up to date:

```bash
# Check status
/garden-sync --status

# Pull updates if needed
/garden-sync all --pull
```

### Phase 2: Topic Analysis (2 min)

Break down the user's request into searchable components:

```yaml
Input: "How do they handle file uploads with progress?"

Analysis:
  primary_keywords: ["file upload", "upload progress"]
  secondary_keywords: ["multipart", "chunked", "streaming"]
  file_types: [".ex", ".exs", ".tsx", ".ts"]
  expected_locations:
    - "controllers"
    - "live"
    - "components"
    - "uploaders"
```

### Phase 3: Cross-Repository Search (5 min)

Execute comprehensive search across all repositories:

```bash
# Primary search
/garden-search "upload" --type=ex --context=5

# Secondary searches
/garden-search "multipart" --type=ex
/garden-search "progress" --type=ex

# Component search
/garden-search "LiveView.*upload" --regex
```

### Phase 4: Pattern Extraction (10 min)

Analyze found implementations:

1. **Read relevant files** - Full context understanding
2. **Identify patterns** - Common structures and approaches
3. **Document variations** - Different solutions to same problem
4. **Note dependencies** - Required libraries and setup

### Phase 5: Implementation Comparison (5 min)

Compare different approaches:

```markdown
| Aspect | Platform | Prismatic | Legacy |
|--------|----------|-----------|--------|
| Library | LiveView Uploads | Arc | Custom |
| Storage | S3 | Local | Mixed |
| Progress | Native | WebSocket | Polling |
| Chunks | Yes | No | No |
```

### Phase 6: Inspiration Synthesis (5 min)

Generate actionable output:

1. **Recommendation** - Best approach for current project
2. **Implementation Plan** - Step-by-step guide
3. **Code Templates** - Starting point code
4. **Caveats** - Things to watch out for

## Usage Examples

### Example 1: Feature Inspiration

```bash
/garden-inspire "real-time notifications"

# Output:
# Exploration Report: Real-Time Notifications
# ===========================================
#
# Found in: platform, prismatic
#
# Pattern 1: Phoenix PubSub + LiveView
# ------------------------------------
# Source: garden/platform/apps/sonet/
# Implementation: PubSub broadcast → LiveView handle_info
# Pros: Native Phoenix, simple
# Cons: Single node only without Redis
#
# Pattern 2: Phoenix Channels
# ---------------------------
# Source: garden/prismatic/lib/
# Implementation: Dedicated notification channel
# Pros: WebSocket-based, works everywhere
# Cons: More setup required
#
# Recommendation for Prismatic Platform:
# Use Pattern 1 with Redis PubSub adapter for clustering
#
# Implementation Plan:
# 1. [ ] Configure PubSub with Redis adapter
# 2. [ ] Create notification topic
# 3. [ ] Implement broadcast on events
# 4. [ ] Handle in LiveView components
```

### Example 2: Architecture Decision

```bash
/garden-inspire "background job processing" --compare

# Output:
# Architecture Comparison: Background Jobs
# ========================================
#
#                platform    prismatic    legacy
# ------------------------------------------------
# Library        Oban        Quantum      GenServer
# Queue          PostgreSQL  None         In-memory
# Retry          Automatic   Manual       None
# Monitoring     Dashboard   None         Logs
# Scheduling     Cron+Ad-hoc Cron         Manual
#
# Recommendation: Oban (from platform)
# Reason: Production-ready, Observable, Reliable
```

## Best Practices

1. **Start Broad, Then Narrow** - Begin with general topics, refine based on findings
2. **Cross-Reference** - Check multiple repos for the same feature
3. **Note Evolution** - Compare legacy vs current implementations
4. **Adapt, Don't Copy** - Use patterns as inspiration, not templates
5. **Document Findings** - Save useful discoveries for team reference

## Integration Points

### With Development Workflow
```yaml
Before implementing feature:
  1. Run /garden-inspire for similar features
  2. Review extracted patterns
  3. Choose approach based on comparison
  4. Use provided templates as starting point
```

### With Architecture Decisions
```yaml
When making architectural choice:
  1. Run /garden-explore with --compare flag
  2. Analyze pros/cons across implementations
  3. Document decision with references to garden examples
```

---

**Classification**: Development Research
**Doctrine**: Prismatic Neuroevolution
**Status**: Production Ready
**Last Updated**: 2025-12-15

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
