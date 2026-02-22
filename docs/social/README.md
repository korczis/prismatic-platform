# Social Agents Platform - Complete Documentation

## Overview

The Social Agents Platform is a sophisticated trait-based personality system for creating, managing, and deploying AI agents with rich social media personas. It implements a **256+ trait taxonomy** across 8 categories and **150+ modalities** across 8 dimensions, providing unprecedented control over agent personality, communication style, and behavioral patterns.

**Key Features:**
- ✅ **270 Psychological Traits** - Comprehensive personality modeling (Big Five, HEXACO, Dark Triad++)
- ✅ **200 Communication Modalities** - Fine-grained control over linguistic style and tone
- ✅ **Registry-First Architecture** - Source of truth in code, synced to PostgreSQL
- ✅ **Admin LiveView UI** - Real-time dashboards for traits and modalities management
- ✅ **Advanced Search** - Full-text, fuzzy, category/dimension filtering with pagination
- ✅ **Drift Detection** - Automated verification of registry ↔ database consistency
- ✅ **PubSub Integration** - Live updates across the system
- ✅ **Comprehensive Testing** - Unit, property-based, integration tests with ≥90% coverage

## Architecture

### Component Overview

```
┌─────────────────────────────────────────────────────────────┐
│                    Social Agents Platform                    │
├─────────────────────────────────────────────────────────────┤
│                                                               │
│  ┌────────────────┐         ┌─────────────────┐             │
│  │  TraitsRegistry│ ──────▶ │  TraitsLoader   │             │
│  │  (270 traits)  │ Source  │  (GenServer)    │             │
│  └────────────────┘  of     └─────────────────┘             │
│                      Truth            │                      │
│  ┌────────────────┐                   │                      │
│  │ Modalities     │ ──────▶ ┌─────────▼───────┐             │
│  │ Registry       │         │  PostgreSQL DB  │             │
│  │ (200 modalities│         │  (traits +      │             │
│  └────────────────┘         │   modalities)   │             │
│                             └─────────┬───────┘             │
│                                       │                      │
│                             ┌─────────▼───────┐             │
│                             │  Search Module  │             │
│                             │  (Fuzzy +       │             │
│                             │   Filtering)    │             │
│                             └─────────┬───────┘             │
│                                       │                      │
│                             ┌─────────▼───────┐             │
│                             │  Admin LiveView │             │
│                             │  (/admin/traits,│             │
│                             │   modalities)   │             │
│                             └─────────────────┘             │
│                                                               │
└─────────────────────────────────────────────────────────────┘
```

### Data Flow

1. **Registry Definition** (Source of Truth)
   - Traits defined in `lib/prismatic/social/traits_registry.ex`
   - Modalities defined in `lib/prismatic/social/modalities_registry.ex`
   - Versioned with deterministic hashing

2. **Loader Synchronization**
   - `TraitsLoader` GenServer syncs registry → PostgreSQL
   - `ModalitiesLoader` GenServer syncs registry → PostgreSQL
   - Idempotent upserts with version tracking
   - Orphan detection and marking
   - PubSub broadcasts on changes

3. **Database Storage**
   - Traits table: `code_id`, `name`, `category`, `description`, `specification`, `version`
   - Modalities table: `code_id`, `name`, `dimension`, `sub_dimension`, `description`, `version`
   - Both with metadata JSONB fields and `use_cases` arrays

4. **Search Layer**
   - Full-text ILIKE search across name, category/dimension, description
   - Fuzzy matching with character-level tolerance
   - Category/dimension filtering
   - Use case array search with PostgreSQL `@>` operator
   - Pagination with limit/offset
   - Sorting by relevance, name, category/dimension

5. **Admin UI**
   - Real-time LiveView dashboards at `/admin/traits` and `/admin/modalities`
   - Statistics cards (Total, Categories/Dimensions, Filtered, Page)
   - Search with 300ms debounce
   - Sortable columns (name, category/dimension, version)
   - Pagination with Previous/Next and numbered pages
   - Delete functionality with confirmation
   - PubSub subscriptions for live updates

## Trait Taxonomy (270 Traits)

### 8 Major Categories

#### 1. Social Dynamics (50 traits)
Interpersonal behavior patterns and social interaction styles.

**Examples:**
- `agreeableness` - Tendency to be cooperative and compassionate
- `extroversion` - Degree of sociability and outgoingness
- `leadership_orientation` - Natural inclination toward leadership roles
- `conflict_avoidance` - Preference for avoiding confrontation
- `networking_propensity` - Drive to build and maintain social connections

#### 2. Cognitive Patterns (45 traits)
Thinking styles, learning preferences, and mental frameworks.

**Examples:**
- `analytical_thinking` - Systematic problem-solving approach
- `creative_thinking` - Generation of novel ideas and solutions
- `critical_thinking` - Evaluation of arguments and evidence
- `abstract_reasoning` - Ability to think conceptually
- `pattern_recognition` - Identification of recurring structures

#### 3. Emotional Regulation (40 traits)
Emotional intelligence, self-awareness, and affect management.

**Examples:**
- `emotional_stability` - Consistency of emotional state
- `empathy` - Understanding and sharing others' feelings
- `anxiety_tolerance` - Ability to manage stress and worry
- `emotional_expressiveness` - Openness in showing emotions
- `mood_variability` - Fluctuation in emotional states

#### 4. Behavioral Traits (35 traits)
Action patterns, habits, and behavioral tendencies.

**Examples:**
- `conscientiousness` - Organization and responsibility
- `impulsivity` - Tendency toward spontaneous actions
- `risk_taking` - Willingness to accept uncertainty
- `persistence` - Ability to continue despite obstacles
- `adaptability` - Flexibility in changing circumstances

#### 5. Personality Dimensions (30 traits)
Core personality characteristics and temperament.

**Examples:**
- `openness_to_experience` - Receptiveness to new ideas
- `neuroticism` - Emotional sensitivity and reactivity
- `self_esteem` - Positive self-evaluation
- `locus_of_control` - Belief in control over outcomes
- `perfectionism` - Standards for performance

#### 6. Communication Style (25 traits)
Verbal and non-verbal communication preferences.

**Examples:**
- `assertiveness` - Directness in communication
- `listening_quality` - Attentiveness to others
- `persuasiveness` - Ability to influence opinions
- `clarity_in_communication` - Precision and understandability
- `humor_usage` - Incorporation of wit and levity

#### 7. Motivational Drivers (25 traits)
Internal motivations, goals, and value systems.

**Examples:**
- `achievement_orientation` - Drive for success
- `power_motivation` - Desire for influence
- `affiliation_need` - Need for social connection
- `autonomy_preference` - Desire for independence
- `security_seeking` - Preference for stability

#### 8. Dark Triad + Traits (20 traits)
Maladaptive personality characteristics (used for research/detection).

**Examples:**
- `machiavellianism` - Manipulative tendencies
- `narcissism` - Grandiosity and self-focus
- `psychopathy` - Lack of empathy and impulsivity
- `sadism` - Deriving pleasure from others' pain
- `spitefulness` - Willingness to harm at own cost

### Trait Structure

Each trait has the following fields:

```elixir
%{
  code_id: "agreeableness",               # Unique identifier (atom in registry, string in DB)
  name: "Agreeableness",                  # Human-readable name
  category: "social_dynamics",            # Category classification
  description: "Tendency to be...",       # Detailed description
  specification: %{                        # Measurement specification
    range: [1.0, 5.0],                    # Valid value range
    scale: :likert_5,                     # Scale type
    impact_score: 0.85                    # Importance weight (0.0-1.0)
  },
  interactions: [:empathy, :openness],    # Related traits
  use_cases: [                            # Application scenarios
    "Conflict resolution",
    "Team collaboration",
    "Customer service"
  ],
  version: 1,                             # Version number (incremented on changes)
  metadata: %{                            # Additional context
    "registry_version" => "1.0.0"
  }
}
```

## Modality Taxonomy (200 Modalities)

### 8 Major Dimensions

#### 1. Epistemic (25 modalities)
Knowledge representation, belief systems, truth evaluation.

**Examples:**
- `evidence_based_reasoning` - Reliance on empirical evidence
- `intuitive_knowledge` - Trust in gut feelings
- `skeptical_inquiry` - Questioning and verification
- `dogmatic_certainty` - Unwavering belief adherence
- `probabilistic_thinking` - Bayesian probability assessment

#### 2. Communicative (30 modalities)
Language patterns, rhetoric, argumentation styles.

**Examples:**
- `formal_register` - Professional/academic language
- `colloquial_speech` - Casual/informal language
- `technical_jargon` - Domain-specific terminology
- `metaphorical_language` - Figurative expressions
- `direct_communication` - Straightforward messaging

#### 3. Organizational (25 modalities)
Structural patterns, hierarchies, coordination modes.

**Examples:**
- `hierarchical_structure` - Top-down organization
- `flat_organization` - Peer-based structure
- `agile_methodology` - Iterative adaptation
- `bureaucratic_process` - Formal procedures
- `ad_hoc_coordination` - Spontaneous organization

#### 4. Technical (30 modalities)
Tool usage, technical approaches, implementation patterns.

**Examples:**
- `test_driven_development` - Testing-first approach
- `continuous_integration` - Automated integration
- `code_review_focus` - Emphasis on peer review
- `documentation_first` - Prioritizing documentation
- `prototyping_emphasis` - Rapid experimentation

#### 5. Social Engagement (25 modalities)
Social media patterns, audience interaction, content creation.

**Examples:**
- `high_frequency_posting` - Regular content updates
- `engagement_focused` - Interaction prioritization
- `broadcasting_style` - One-way communication
- `conversational_tone` - Two-way dialogue
- `controversy_seeking` - Provocative content

#### 6. Affective (20 modalities)
Emotional expression, sentiment patterns, mood regulation.

**Examples:**
- `optimistic_framing` - Positive perspective
- `pessimistic_outlook` - Negative expectations
- `neutral_tone` - Balanced affect
- `enthusiastic_expression` - High energy communication
- `reserved_demeanor` - Subdued emotional display

#### 7. Temporal (20 modalities)
Time orientation, pacing, urgency patterns.

**Examples:**
- `future_oriented` - Long-term focus
- `present_focused` - Immediate concerns
- `past_reflective` - Historical perspective
- `deadline_driven` - Urgency awareness
- `patient_approach` - Gradual progression

#### 8. Ethical (25 modalities)
Moral frameworks, value systems, decision-making principles.

**Examples:**
- `deontological_ethics` - Rule-based morality
- `consequentialist_ethics` - Outcome-focused morality
- `virtue_ethics` - Character-based morality
- `utilitarian_calculus` - Greatest good principle
- `rights_based_approach` - Individual rights focus

### Modality Structure

```elixir
%{
  code_id: "evidence_based_reasoning",    # Unique identifier
  name: "Evidence-Based Reasoning",       # Human-readable name
  dimension: "epistemic",                 # Dimension classification
  sub_dimension: "rational_inquiry",      # Optional subcategory
  description: "Reliance on empirical...",# Detailed description
  use_cases: [                            # Application scenarios
    "Scientific discourse",
    "Fact-checking",
    "Academic writing"
  ],
  related_modalities: [                   # Related modalities
    "skeptical_inquiry",
    "probabilistic_thinking"
  ],
  version: 1,                             # Version number
  metadata: %{                            # Additional context
    "registry_version" => "1.0.0"
  }
}
```

## API Reference

### Loaders

#### TraitsLoader

**Module:** `Prismatic.Social.Loaders.TraitsLoader`

```elixir
# Manual reload (admin operation)
{:ok, stats} = TraitsLoader.reload_traits()
# => {:ok, %{inserted: 5, updated: 2, skipped: 263, orphaned: 0, duration_ms: 245}}

# Get loader statistics
stats = TraitsLoader.stats()
# => %{
#   loaded_at: ~U[2025-10-09 19:30:00Z],
#   registry_hash: "abc123...",
#   total_traits: 270,
#   last_result: {:ok, %{inserted: 270, ...}}
# }
```

#### ModalitiesLoader

**Module:** `Prismatic.Social.Loaders.ModalitiesLoader`

```elixir
# Manual reload (admin operation)
{:ok, stats} = ModalitiesLoader.reload_modalities()
# => {:ok, %{inserted: 10, updated: 5, skipped: 185, orphaned: 0, duration_ms: 180}}

# Get loader statistics
stats = ModalitiesLoader.stats()
# => %{
#   loaded_at: ~U[2025-10-09 19:30:00Z],
#   registry_hash: "def456...",
#   total_modalities: 200,
#   last_result: {:ok, %{inserted: 200, ...}}
# }
```

### Search Module

**Module:** `Prismatic.Social.Search`

#### Trait Search

```elixir
# Basic search
{:ok, traits} = Search.search_traits("leadership")

# Search with options
{:ok, traits} = Search.search_traits("leadership",
  category: "social_dynamics",
  fuzzy: true,
  limit: 10,
  offset: 0,
  sort_by: :relevance,
  order: :desc
)

# Search by use case
{:ok, traits} = Search.search_traits_by_use_case("team building", limit: 10)

# Get traits by category
{:ok, traits} = Search.get_traits_by_category("cognitive_patterns", limit: 20)

# Get statistics
{:ok, stats} = Search.trait_stats()
# => {:ok, %{
#   total: 270,
#   by_category: %{
#     "social_dynamics" => 50,
#     "cognitive_patterns" => 45,
#     ...
#   }
# }}
```

#### Modality Search

```elixir
# Basic search
{:ok, modalities} = Search.search_modalities("evidence")

# Search with options
{:ok, modalities} = Search.search_modalities("evidence",
  dimension: "epistemic",
  fuzzy: true,
  limit: 10,
  offset: 0,
  sort_by: :relevance,
  order: :desc
)

# Search by use case
{:ok, modalities} = Search.search_modalities_by_use_case("scientific discourse", limit: 10)

# Get modalities by dimension
{:ok, modalities} = Search.get_modalities_by_dimension("communicative", limit: 20)

# Get statistics
{:ok, stats} = Search.modality_stats()
# => {:ok, %{
#   total: 200,
#   by_dimension: %{
#     "epistemic" => 25,
#     "communicative" => 30,
#     ...
#   }
# }}
```

### Mix Tasks

#### Sync Tasks

```bash
# Sync traits from registry to database
mix prismatic.sync.traits

# Sync modalities from registry to database
mix prismatic.sync.modalities
```

#### Drift Detection

```bash
# Verify registry ↔ database consistency
mix prismatic.verify.drift

# Check specific type
mix prismatic.verify.drift --type traits
mix prismatic.verify.drift --type modalities

# Verbose output with details
mix prismatic.verify.drift --verbose
```

**Exit Codes:**
- `0` - No drift detected
- `1` - Drift detected (missing, orphaned, or mismatched items)
- `2` - Error occurred

## Admin UI

### Traits Dashboard (`/admin/traits`)

**Features:**
- **Statistics Cards:**
  - Total Traits (Blue)
  - Categories (Green)
  - Filtered Results (Purple)
  - Current Page (Yellow)

- **Search & Filter:**
  - Real-time search with 300ms debounce
  - Category dropdown filter
  - Combined search + filter

- **Data Table:**
  - Sortable columns: Name, Category, Version
  - Pagination with Previous/Next
  - Numbered page buttons (showing ±2 pages)
  - Delete button with confirmation
  - Links to detail pages (future feature)

- **Real-time Updates:**
  - PubSub subscription to `traits:updates`
  - Live updates on create/update/delete
  - Flash messages for user feedback

### Modalities Dashboard (`/admin/modalities`)

**Features:**
- **Statistics Cards:**
  - Total Modalities (Indigo)
  - Dimensions (Teal)
  - Filtered Results (Orange)
  - Current Page (Pink)

- **Search & Filter:**
  - Real-time search with 300ms debounce
  - Dimension dropdown filter
  - Combined search + filter

- **Data Table:**
  - Sortable columns: Name, Dimension, Sub-dimension, Version
  - Pagination with Previous/Next
  - Numbered page buttons (showing ±2 pages)
  - Delete button with confirmation

- **Real-time Updates:**
  - PubSub subscription to `modalities:updates`
  - Live updates on create/update/delete
  - Flash messages for user feedback

### Navigation

Both dashboards are accessible from the Admin section:

```
Admin → Traits (/admin/traits)
Admin → Modalities (/admin/modalities)
```

## Testing Strategy

### Unit Tests

**Files:**
- `apps/prismatic/test/prismatic/social/loaders/traits_loader_test.exs` (270+ lines)
- `apps/prismatic/test/prismatic/social/loaders/modalities_loader_test.exs` (270+ lines)

**Coverage:**
- GenServer lifecycle (`start_link/1`, `init/1`)
- Reload operations (`reload_traits/1`, `reload_modalities/1`)
- Idempotency (multiple loads produce same result)
- Version tracking (increment on changes)
- Orphan detection (mark orphaned items)
- PubSub events (create/update broadcasts)
- Telemetry events (start/stop/exception)
- Error handling (database errors)
- Data integrity (required fields, uniqueness)

### Property-Based Tests

**File:** `apps/prismatic/test/prismatic/social/search_property_test.exs` (250+ lines)

**Properties Verified:**
1. **Type Safety:**
   - All search functions return `{:ok, list}` tuples
   - All results are valid structs (Trait or Modality)

2. **Pagination Invariants:**
   - Results length ≤ limit
   - Offset skips correct number of results
   - limit: 0 returns empty list

3. **Search Behavior:**
   - Fuzzy search ⊇ exact search (superset)
   - All results match query term (case-insensitive)
   - Empty query returns all items (up to limit)

4. **Filtering:**
   - Category/dimension filtering narrows results
   - All filtered results have correct category/dimension

5. **Sorting:**
   - Alphabetical order respected (asc/desc)
   - Sorting by name produces sorted lists

6. **Statistics:**
   - Total count = sum of category/dimension counts
   - All counts are non-negative

### Integration Tests

**File:** `apps/prismatic/test/prismatic/social/integration_test.exs` (350+ lines)

**End-to-End Scenarios:**
1. **Complete Flow:** Registry → Loader → Database → Search
2. **Idempotency:** Multiple loads produce same result
3. **Update Detection:** Modified data triggers version increment
4. **PubSub Propagation:** Events flow through system
5. **Cross-System:** Both loaders run concurrently
6. **Error Recovery:** Orphan detection, database errors
7. **Data Consistency:** Registry hash, code_id uniqueness

### CI/CD Integration

**GitHub Actions Workflow:** `.github/workflows/ci.yml`

**Drift Detection Gate:**
```yaml
- name: Load traits and modalities
  run: |
    mix prismatic.sync.traits
    mix prismatic.sync.modalities

- name: Verify drift detection (registry vs database)
  run: mix prismatic.verify.drift
```

**Build Steps:**
1. Database setup (`mix ecto.create && mix ecto.migrate`)
2. Load data (`mix prismatic.sync.{traits,modalities}`)
3. **Drift verification** (`mix prismatic.verify.drift`) ← **CI Gate**
4. Run tests (`mix test --cover`)
5. Coverage check (≥90% required)

**Result:**
- Build fails if drift detected
- Ensures registry ↔ database consistency
- Prevents deployment with inconsistent data

## Development Workflow

### Adding New Traits

1. **Define in Registry**

Edit `apps/prismatic/lib/prismatic/social/traits_registry.ex`:

```elixir
def all_traits do
  %{
    social_dynamics: %{
      # ... existing traits ...
      my_new_trait: %{
        name: "My New Trait",
        category: :social_dynamics,
        description: "Description of the trait...",
        specification: %{
          range: {1.0, 5.0},
          scale: :likert_5,
          impact_score: 0.75
        },
        interactions: [:related_trait_1, :related_trait_2],
        use_cases: [
          "Use case 1",
          "Use case 2"
        ]
      }
    }
  }
end
```

2. **Sync to Database**

```bash
mix prismatic.sync.traits
```

3. **Verify No Drift**

```bash
mix prismatic.verify.drift
# Should show 1 new trait inserted
```

4. **Test in Admin UI**

Navigate to `/admin/traits` and search for "My New Trait"

### Adding New Modalities

1. **Define in Registry**

Edit `apps/prismatic/lib/prismatic/social/modalities_registry.ex`:

```elixir
def all_modalities do
  %{
    epistemic: %{
      # ... existing modalities ...
      my_new_modality: %{
        name: "My New Modality",
        dimension: :epistemic,
        sub_dimension: :rational_inquiry,
        description: "Description of the modality...",
        use_cases: [
          "Use case 1",
          "Use case 2"
        ],
        related_modalities: [:related_mod_1]
      }
    }
  }
end
```

2. **Sync to Database**

```bash
mix prismatic.sync.modalities
```

3. **Verify No Drift**

```bash
mix prismatic.verify.drift
# Should show 1 new modality inserted
```

4. **Test in Admin UI**

Navigate to `/admin/modalities` and search for "My New Modality"

### Updating Existing Traits/Modalities

1. **Edit Registry**

Modify the definition in `traits_registry.ex` or `modalities_registry.ex`

2. **Sync Changes**

```bash
mix prismatic.sync.traits
# or
mix prismatic.sync.modalities
```

**Result:**
- Version incremented automatically
- Changes detected via changeset comparison
- PubSub broadcast sent
- Admin UI updates in real-time

3. **Verify Update**

```bash
mix prismatic.verify.drift
# Should show 1 updated item
```

## Best Practices

### Registry Management

✅ **DO:**
- Keep registry as single source of truth
- Use descriptive `code_id` values (snake_case)
- Provide comprehensive descriptions
- Specify clear use cases
- Link related traits/modalities via `interactions`/`related_modalities`

❌ **DON'T:**
- Modify database directly (always use registry)
- Change `code_id` after deployment (breaks references)
- Skip drift verification after changes
- Forget to sync after registry updates

### Search Optimization

✅ **DO:**
- Use category/dimension filters to narrow results
- Enable fuzzy search for typo tolerance
- Implement pagination for large result sets
- Cache search results when appropriate

❌ **DON'T:**
- Load all 270 traits/200 modalities at once
- Ignore sort_by and order options
- Skip pagination for production use

### Admin UI Usage

✅ **DO:**
- Use search to find specific traits/modalities quickly
- Leverage category/dimension filters
- Monitor real-time updates via PubSub
- Delete only test/orphaned data

❌ **DON'T:**
- Delete production traits/modalities (use registry)
- Ignore flash messages
- Modify database schema directly

## Troubleshooting

### Drift Detection Failures

**Problem:** `mix prismatic.verify.drift` reports drift

**Solutions:**
1. **Missing items (in registry but not DB):**
   ```bash
   mix prismatic.sync.traits
   mix prismatic.sync.modalities
   ```

2. **Orphaned items (in DB but not registry):**
   - Check if items were removed from registry
   - Delete manually or wait for cleanup process

3. **Data mismatches:**
   - Re-sync to restore registry version:
   ```bash
   mix prismatic.sync.traits --force
   ```

### Loader Errors

**Problem:** Loader crashes or returns `{:error, reason}`

**Debug Steps:**
1. Check database connection:
   ```elixir
   Prismatic.Repo.query("SELECT 1")
   ```

2. Verify registry structure:
   ```elixir
   TraitsRegistry.all_traits() |> Map.keys()
   ```

3. Check logs for specific error messages

4. Reload with verbose logging:
   ```elixir
   Logger.configure(level: :debug)
   TraitsLoader.reload_traits()
   ```

### Search Not Returning Results

**Problem:** `Search.search_traits("query")` returns empty list

**Debug Steps:**
1. Verify data in database:
   ```elixir
   Repo.aggregate(Trait, :count, :id)
   ```

2. Check query spelling (use fuzzy search):
   ```elixir
   Search.search_traits("leadrship", fuzzy: true)
   ```

3. Try without filters:
   ```elixir
   Search.search_traits("", limit: 10)
   ```

4. Check category exists:
   ```elixir
   {:ok, stats} = Search.trait_stats()
   Map.keys(stats.by_category)
   ```

### Admin UI Not Updating

**Problem:** LiveView doesn't show real-time updates

**Debug Steps:**
1. Verify PubSub subscription:
   ```elixir
   Phoenix.PubSub.subscribers(Prismatic.PubSub, "traits:updates")
   ```

2. Check browser console for LiveView errors

3. Verify server is broadcasting:
   ```elixir
   Phoenix.PubSub.broadcast(Prismatic.PubSub, "traits:updates", {:test, 123})
   ```

4. Reload page to re-establish connection

## Future Enhancements

### Planned Features

1. **Persona Builder UI** (`/personas`)
   - Visual trait/modality selection
   - Personality profile preview
   - X/Facebook integration readiness
   - Scheduled posting

2. **Advanced Search**
   - Vector similarity search
   - Multi-trait combinations
   - Natural language queries

3. **Analytics Dashboard**
   - Trait/modality usage statistics
   - Popular combinations
   - Performance metrics

4. **Export/Import**
   - JSON export of personas
   - CSV trait/modality lists
   - Bulk import functionality

5. **Versioning System**
   - Full audit trail
   - Rollback capabilities
   - Change history visualization

## References

### Related Documentation

- **[Main Platform Docs](../../CLAUDE.md)** - Overall architecture
- **[Traits Registry Source](../../apps/prismatic/lib/prismatic/social/traits_registry.ex)** - All 270 traits
- **[Modalities Registry Source](../../apps/prismatic/lib/prismatic/social/modalities_registry.ex)** - All 200 modalities
- **[Search Module](../../apps/prismatic/lib/prismatic/social/search.ex)** - Search implementation
- **[Traits LiveView](../../apps/prismatic_web/lib/prismatic_web/live/admin/traits_live.ex)** - Admin UI
- **[Modalities LiveView](../../apps/prismatic_web/lib/prismatic_web/live/admin/modalities_live.ex)** - Admin UI

### Academic References

- **Big Five Personality Traits** - Costa & McCrae (1992)
- **HEXACO Model** - Lee & Ashton (2004)
- **Dark Triad** - Paulhus & Williams (2002)
- **Communication Accommodation Theory** - Giles (2016)

---

**Last Updated:** 2025-10-09
**Version:** 1.0.0
**Maintainer:** Prismatic Platform Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
