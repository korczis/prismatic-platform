# Prismatic Platform - Dependency Graph Analysis

## Internal Dependency Rankings

### Top 20 Most Depended-Upon Internal Apps

```
52x  prismatic_core              - Base utilities, shared foundation
30x  prismatic_storage_core      - Storage trait system
20x  prismatic                   - Core business logic
19x  prismatic_osint_core        - OSINT framework
13x  prismatic_osint_sources     - 157 OSINT adapters
13x  prismatic_blackboard        - Blackboard pattern implementation
 9x  prismatic_storage           - Storage coordinator
 9x  prismatic_safety            - Quality floor guardian
 8x  prismatic_dd               - Due diligence pipeline
 8x  prismatic_agents           - Agent system (1,085 agents)
 8x  prismatic_academy          - Interactive learning
 7x  prismatic_storage_ets      - In-memory storage
 7x  prismatic_bifurcation      - Decision branching
 7x  prismatic_ai_alignment_core - AI alignment
 6x  prismatic_storage_ecto     - PostgreSQL adapter
 6x  prismatic_social_core      - Social analysis
 6x  prismatic_kernel           - OTP supervision
 5x  prismatic_traits           - Trait system
 5x  prismatic_deduction        - Logical reasoning
 5x  prismatic_dark             - Dark web analysis
```

## Architectural Layers

### Foundation Layer (Most Critical)
- **prismatic_core** (52 deps) - Shared utilities, base types
- **prismatic_storage_core** (30 deps) - Storage abstraction
- **prismatic_kernel** (6 deps) - OTP patterns

### Business Logic Layer
- **prismatic** (20 deps) - Main application
- **prismatic_safety** (9 deps) - Quality enforcement

### Domain-Specific Layers

#### OSINT & Intelligence
- **prismatic_osint_core** (19 deps) - Framework
- **prismatic_osint_sources** (13 deps) - Adapters
- **prismatic_dd** (8 deps) - Due diligence

#### AI & Agents
- **prismatic_agents** (8 deps) - Agent orchestration
- **prismatic_academy** (8 deps) - Learning platform
- **prismatic_ai_alignment_core** (7 deps) - AI safety

#### Storage Infrastructure
- **prismatic_storage** (9 deps) - Coordinator
- **prismatic_storage_ets** (7 deps) - In-memory
- **prismatic_storage_ecto** (6 deps) - PostgreSQL

## Technology Stack Distribution

### Phoenix Framework Usage
- **46 apps** using Phoenix (33% of total apps)
- Primarily web-facing and LiveView applications
- Includes API services, dashboards, management interfaces

### Database Integration
- **37 apps** using Ecto (27% of total apps)
- PostgreSQL as primary database
- Includes data-heavy processing apps

### Common External Dependencies

#### Most Used External Libraries
```elixir
# Framework & Web (46 apps)
{:phoenix, "~> 1.8.1"}
{:phoenix_live_view, "~> 1.1.0"}

# Database (37 apps)
{:ecto_sql, "~> 3.13"}
{:postgrex, ">= 0.0.0"}

# JSON & HTTP (80+ apps)
{:jason, "~> 1.2"}
{:req, "~> 0.5"} / {:httpoison, "~> 2.0"}

# Utilities (60+ apps)
{:timex, "~> 3.7"}
{:yaml_elixir, "~> 2.9"}
{:csv, "~> 3.2"}
```

## Dependency Complexity Analysis

### High-Complexity Modules (10+ Dependencies)
```
prismatic_web:        37 internal + 30+ external deps
prismatic:            25 internal + 40+ external deps
prismatic_api:        15 internal + 25+ external deps
prismatic_perimeter:  12 internal + 20+ external deps
```

### Self-Contained Modules (0-2 Dependencies)
Many specialized tools and utilities maintain minimal dependencies for isolation.

## Security & Compliance Dependencies

### Security Libraries
```elixir
{:bcrypt_elixir, "~> 3.0"}      # Password hashing
{:joken, "~> 2.6"}              # JWT tokens
{:nimble_totp, "~> 1.0"}        # 2FA
{:sobelow, "~> 0.13"}           # Security scanner
{:mix_audit, "~> 2.1"}          # Dependency audit
```

### Authentication Providers
```elixir
{:ueberauth, "~> 0.10"}         # OAuth framework
{:ueberauth_google, "~> 0.12"}  # Google OAuth
{:ueberauth_github, "~> 0.8"}   # GitHub OAuth
{:ueberauth_microsoft, "~> 0.3"} # Microsoft OAuth
```

## Performance & Monitoring

### Performance Libraries
```elixir
{:benchee, "~> 1.3"}            # Benchmarking
{:recon, "~> 2.5"}              # Runtime monitoring
{:telemetry, "~> 1.0"}          # Metrics collection
{:phoenix_live_dashboard, "~> 0.8.3"} # Live monitoring
```

### Streaming & Concurrency
```elixir
{:flow, "~> 1.2"}               # Parallel processing
{:gen_stage, "~> 1.2"}          # Streaming
{:broadway, "~> 1.1"}           # Data pipelines
{:oban, "~> 2.18"}              # Background jobs
```

## Distributed Systems

### Clustering & Distribution
```elixir
{:horde, "~> 0.10"}             # Distributed process registry
{:libcluster, "~> 3.4"}         # Cluster formation
{:dns_cluster, "~> 0.2.0"}      # DNS-based clustering
{:swarm, "~> 3.4"}              # Distributed processes
```

### Caching & Storage
```elixir
{:cachex, "~> 3.6"}             # In-memory caching
{:redix, "~> 1.5"}              # Redis client
{:ets, "~> 0.9.0"}              # ETS wrapper
```

## AI & ML Integration

### LLM Providers
```elixir
{:openai, "~> 0.6.2"}           # OpenAI API
{:anthropix, "~> 0.6.2"}        # Anthropic API
{:req, "~> 0.5"}                # HTTP client for APIs
```

### Machine Learning
```elixir
{:nx, "~> 0.7"}                 # Numerical computing
{:axon, "~> 0.6"}               # Neural networks
{:scholar, "~> 0.2"}            # Traditional ML
```

## Quality & Testing Stack

### Testing Infrastructure
```elixir
{:ex_unit, "~> 1.17"}           # Built-in testing
{:excoveralls, "~> 0.18"}       # Coverage reporting
{:stream_data, "~> 1.1"}        # Property-based testing
{:propcheck, "~> 1.4"}          # QuickCheck implementation
{:wallaby, "~> 0.30"}           # Browser automation
{:mock, "~> 0.3.0"}             # Mocking library
{:faker, "~> 0.18"}             # Fake data generation
```

### Code Quality
```elixir
{:credo, "~> 1.7"}              # Static analysis
{:dialyxir, "~> 1.4"}           # Type checking
{:styler, "~> 1.0"}             # Code formatting
{:ex_doc, "~> 0.31"}            # Documentation
```

## Critical Path Dependencies

### Tier 1: Platform Foundation
1. **prismatic_core** - If this breaks, everything breaks
2. **prismatic_storage_core** - Storage system foundation
3. **Phoenix Framework** - Web application backbone

### Tier 2: Core Services
1. **PostgreSQL** - Primary data store
2. **Phoenix PubSub** - Inter-process communication
3. **Ecto** - Database abstraction

### Tier 3: Business Logic
1. **prismatic** - Main business logic
2. **prismatic_agents** - Agent coordination
3. **prismatic_osint_core** - Intelligence gathering

## Optimization Opportunities

### Consolidation Targets
1. **HTTP Libraries**: Standardize on Req, remove HTTPoison
2. **JSON Libraries**: Use Jason everywhere, remove Poison
3. **Date/Time**: Standardize on Timex vs built-in DateTime
4. **Testing**: Consolidate test helper patterns

### Microservice Extraction Candidates
1. **OSINT Tools** (157 adapters) - Could be separate service
2. **Report Generation** - PDF/document processing
3. **Background Jobs** - Oban worker processing
4. **Metrics Collection** - Telemetry aggregation

### Build Optimization
1. **Parallel Compilation** - Better utilization of CPU cores
2. **Incremental Builds** - Only rebuild changed dependencies
3. **Docker Layer Optimization** - Better caching strategies
4. **Asset Pipeline** - Optimize frontend build process

## Dependency Health Score

### Excellent Health (90-100%)
- Core Elixir/Phoenix stack
- Database libraries
- Security libraries

### Good Health (80-89%)
- AI/ML libraries
- HTTP clients
- Testing infrastructure

### Monitoring Required (70-79%)
- Some frontend dependencies
- Less mature Elixir libraries
- External API clients

### Risk Areas (<70%)
- Experimental libraries
- Rapidly changing APIs
- Custom forks/patches

## Recommendations

### Immediate (1-2 weeks)
1. Audit and remove unused dependencies
2. Update security-critical libraries
3. Standardize HTTP client usage

### Short-term (1-2 months)
1. Implement dependency injection patterns
2. Extract common utilities to shared libraries
3. Optimize build pipeline

### Long-term (3-6 months)
1. Consider microservice extraction
2. Implement advanced caching strategies
3. Optimize for horizontal scaling