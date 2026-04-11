defmodule PrismaticWeb.Blog.PostsBatch3 do
  @moduledoc """
  Blog articles batch 3: Evolution, Engineering, and Architecture posts.

  Provides seven long-form articles covering mycelial networks, genetic algorithms,
  self-healing OTP systems, telemetry-driven development, attack surface management,
  graph database integration, and the production deploy pipeline.
  """

  @doc "Returns list of articles for batch 3."
  @spec articles() :: [map()]
  def articles do
    [
      mycelial_networks_article(),
      mendel_system_article(),
      self_healing_otp_article(),
      telemetry_driven_development_article(),
      perimeter_easm_article(),
      kuzudb_integration_article(),
      deploy_pipeline_article()
    ]
  end

  @doc "Returns the mycelial networks article."
  @spec mycelial_networks_article() :: map()
  def mycelial_networks_article do
    %{
      slug: "mycelial-networks-bio-inspired-software-architecture",
      title: "Mycelial Networks: Bio-Inspired Software Architecture",
      subtitle: "Modeling software evolution on fungal mycelial networks for adaptive pattern propagation",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-19],
      category: :evolution,
      tags: ["mycelial-network", "bio-inspired", "pattern-propagation", "architecture", "evolution"],
      reading_time_min: 12,
      summary:
        "How the Prismatic Platform models software evolution on fungal mycelial networks. " <>
          "Pattern propagation, domain-scoped broadcasting, cross-domain synthesis, and the " <>
          "mycelial-mendel fusion that drives autonomous platform improvement.",
      content: mycelial_networks_content(),
      related_glossary: [
        "mycelial-network",
        "pattern-propagation",
        "domain-scope",
        "evolution",
        "architecture",
        "pubsub",
        "distributed-system",
        "graph-theory",
        "autonomous-evolution"
      ],
      related_academy: ["evolution-patterns", "agent-orchestration"],
      related_labs: []
    }
  end

  @doc "Returns the MENDEL system article."
  @spec mendel_system_article() :: map()
  def mendel_system_article do
    %{
      slug: "genetic-algorithms-in-production-mendel-system",
      title: "Genetic Algorithms in Production: The MENDEL System",
      subtitle: "Darwinian selection applied to code evolution at scale",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-20],
      category: :evolution,
      tags: ["mendel", "genetic-algorithms", "evolution", "fitness-function", "darwinian-selection"],
      reading_time_min: 11,
      summary:
        "The MENDEL genetic algorithm system powers code evolution through trait encoding, " <>
          "fitness functions, crossover operators, and Darwinian selection. This article explains " <>
          "how production systems can evolve autonomously while maintaining quality invariants.",
      content: mendel_system_content(),
      related_glossary: [
        "genetic-algorithm",
        "fitness-function",
        "mendel",
        "evolution",
        "autonomous-evolution",
        "mutation",
        "fitness-score",
        "quality",
        "invariant"
      ],
      related_academy: ["evolution-patterns", "formal-verification-guide"],
      related_labs: []
    }
  end

  @doc "Returns the self-healing OTP article."
  @spec self_healing_otp_article() :: map()
  def self_healing_otp_article do
    %{
      slug: "self-healing-systems-otp-supervision-in-practice",
      title: "Self-Healing Systems: OTP Supervision in Practice",
      subtitle: "How Erlang/OTP supervision trees enable autonomous fault recovery",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-21],
      category: :evolution,
      tags: ["otp", "supervision", "self-healing", "fault-tolerance", "erlang"],
      reading_time_min: 10,
      summary:
        "OTP supervision trees are the foundation of self-healing software. This article covers " <>
          "the SupervisionIntrospector, RemediationRegistry, restart strategies, cascade failure " <>
          "prevention, and the lessons learned system that makes the platform smarter after each fault.",
      content: self_healing_otp_content(),
      related_glossary: [
        "otp",
        "supervision-tree",
        "genserver",
        "fault-tolerance",
        "erlang",
        "self-healing",
        "process",
        "supervision",
        "let-it-crash",
        "supervision-strategy"
      ],
      related_academy: ["otp-fundamentals", "evolution-patterns"],
      related_labs: []
    }
  end

  @doc "Returns the telemetry-driven development article."
  @spec telemetry_driven_development_article() :: map()
  def telemetry_driven_development_article do
    %{
      slug: "telemetry-driven-development-observability-from-day-one",
      title: "Telemetry-Driven Development: Observability from Day One",
      subtitle: "Building observable systems with the OTEL doctrine and :telemetry",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-22],
      category: :engineering,
      tags: ["telemetry", "observability", "otel", "metrics", "structured-logging"],
      reading_time_min: 9,
      summary:
        "The OTEL doctrine mandates observability as a first-class concern. This article covers " <>
          ":telemetry integration for GenServers, controllers, and LiveViews, span creation, " <>
          "metric collection, and the ErrorFeed real-time dashboard.",
      content: telemetry_driven_content(),
      related_glossary: [
        "telemetry",
        "observability",
        "otel",
        "metrics",
        "structured-logging",
        "genserver",
        "monitoring",
        "distributed-tracing",
        "doctrine"
      ],
      related_academy: ["otp-fundamentals", "liveview-dashboards"],
      related_labs: []
    }
  end

  @doc "Returns the Perimeter EASM article."
  @spec perimeter_easm_article() :: map()
  def perimeter_easm_article do
    %{
      slug: "attack-surface-management-perimeter-module",
      title: "Attack Surface Management: The Perimeter Module",
      subtitle: "External Attack Surface Management for continuous security monitoring",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-23],
      category: :security,
      tags: ["easm", "perimeter", "security", "nis2", "vulnerability-assessment"],
      reading_time_min: 10,
      summary:
        "The Perimeter module implements External Attack Surface Management (EASM) with security " <>
          "ratings, asset discovery, NIS2 compliance scanning, and vulnerability assessment. " <>
          "This article details the architecture and the LiveView dashboard.",
      content: perimeter_easm_content(),
      related_glossary: [
        "easm",
        "perimeter",
        "nis2",
        "security",
        "attack-surface",
        "vulnerability-assessment",
        "security-rating",
        "compliance",
        "monitoring"
      ],
      related_academy: ["easm-development", "color-team-security"],
      related_labs: []
    }
  end

  @doc "Returns the KuzuDB integration article."
  @spec kuzudb_integration_article() :: map()
  def kuzudb_integration_article do
    %{
      slug: "graph-databases-in-elixir-kuzudb-integration",
      title: "Graph Databases in Elixir: KuzuDB Integration",
      subtitle: "Modeling entity relationships with an embedded graph database",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-24],
      category: :architecture,
      tags: ["kuzudb", "graph-database", "cypher", "relationships", "elixir"],
      reading_time_min: 10,
      summary:
        "Using KuzuDB as an embedded graph database for relationship data in Elixir. The " <>
          "prismatic_storage_kuzudb adapter, entity relationship modeling, Cypher query " <>
          "integration, and the DD relationship explorer.",
      content: kuzudb_integration_content(),
      related_glossary: [
        "kuzudb",
        "graph-database",
        "cypher",
        "entity-resolution",
        "entity-graph",
        "elixir",
        "due-diligence",
        "traversal",
        "storage-adapter"
      ],
      related_academy: ["storage-patterns", "dd-investigation"],
      related_labs: []
    }
  end

  @doc "Returns the deploy pipeline article."
  @spec deploy_pipeline_article() :: map()
  def deploy_pipeline_article do
    %{
      slug: "from-health-score-to-production-deploy-pipeline",
      title: "From Health Score to Production: The Deploy Pipeline",
      subtitle: "Three-phase production deployment with doctrine-enforced quality gates",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-25],
      category: :engineering,
      tags: ["deployment", "fly-io", "health-score", "quality-gates", "ci-cd"],
      reading_time_min: 9,
      summary:
        "The three-phase production deployment pipeline: pre-deploy validation with quality " <>
          "gates and doctrine checks, deployment via Fly.io, and post-deploy health verification " <>
          "with smoke tests and performance checks.",
      content: deploy_pipeline_content(),
      related_glossary: [
        "deploy-pipeline",
        "health-score",
        "quality-gates",
        "ci-cd",
        "fly-io",
        "deployment",
        "doctrine",
        "health-check",
        "production-environment"
      ],
      related_academy: ["development-workflow", "quality-standards"],
      related_labs: []
    }
  end

  # -------------------------------------------------------------------
  # Content functions
  # -------------------------------------------------------------------

  @doc false
  @spec mycelial_networks_content() :: String.t()
  defp mycelial_networks_content do
    """
    ## Why Fungi?

    Beneath the forest floor, fungal mycelial networks connect trees across vast distances. A single mycelium can span hectares, shuttling nutrients, chemical signals, and even defensive compounds between organisms. Ecologists call this the "Wood Wide Web" -- a decentralized, fault-tolerant communication fabric that has evolved over 450 million years.

    The Prismatic Platform borrows this architecture for software evolution. Instead of nutrients, we propagate **patterns** -- proven solutions discovered in one domain that may benefit another.

    ## The Mycelial Network Model

    The platform's mycelial network is a directed graph where:

    - **Nodes** represent domains (OSINT, Security, DD, Academy, Perimeter, etc.)
    - **Edges** represent propagation channels weighted by historical success rate
    - **Signals** are pattern descriptors carrying metadata about origin, fitness, and applicability

    Every domain produces patterns through its normal operation. A new OSINT adapter that improves entity resolution, a security scanner that reduces false positives, a DD workflow that speeds up case processing -- all of these are captured as patterns.

    ### Signal Structure

    ```elixir
    %Signal{
      id: "sig_" <> Base.encode16(:crypto.strong_rand_bytes(8)),
      origin_domain: :osint,
      pattern: %Pattern{type: :adapter_optimization, fitness: 0.94},
      propagation_scope: :domain_adjacent,
      priority: :normal,
      created_at: DateTime.utc_now()
    }
    ```

    ## Three-Tier Propagation Scoping

    Not every pattern should broadcast to the entire ecosystem. The network uses three propagation tiers to balance discovery against overhead:

    ### Tier 1: Domain-Local

    Patterns stay within their origin domain. An OSINT parsing optimization propagates to other OSINT adapters but not to the security scanner. This is the default scope and covers roughly 70% of all patterns.

    ### Tier 2: Domain-Adjacent

    Patterns propagate to domains that share a direct edge in the network graph. OSINT and DD are adjacent because DD cases consume OSINT findings. Security and Perimeter are adjacent because they share threat models. About 25% of patterns reach this tier.

    ### Tier 3: Ecosystem-Wide

    Reserved for fundamental improvements that benefit all domains -- performance optimizations, error handling patterns, API design improvements. Only about 5% of patterns qualify for ecosystem-wide propagation, and they require a minimum fitness score of 0.90.

    ## Cross-Domain Synthesis

    The most powerful capability is **cross-domain synthesis** -- combining patterns from different domains to create something neither domain could produce alone.

    | Source A | Source B | Synthesized Pattern |
    |----------|----------|---------------------|
    | OSINT entity resolution | DD case linking | Automatic entity-to-case matching |
    | Security threat scoring | Perimeter asset discovery | Risk-weighted asset prioritization |
    | Academy content structure | Glossary definitions | Self-documenting learning paths |
    | Telemetry span analysis | Error feed classification | Predictive failure detection |

    Synthesis runs as a background process every 30 minutes. It examines pairs of patterns from adjacent domains, runs a compatibility check, and if the compatibility score exceeds 0.75, attempts to combine them into a new pattern.

    ## Network Topology Optimization

    The mycelial graph itself evolves. Edge weights adjust based on propagation success:

    - **Successful propagation** (pattern adopted and fitness maintained): edge weight increases by 0.05
    - **Failed propagation** (pattern rejected or fitness dropped): edge weight decreases by 0.02
    - **Neutral** (pattern propagated but not adopted): no change

    Over time, the network naturally strengthens connections between domains that benefit from each other's patterns and weakens connections that produce noise.

    ### Topology Metrics

    ```text
    Network density:     0.73 (of maximum 1.0)
    Average path length: 1.8 hops
    Clustering coefficient: 0.81
    Strongest edge:      OSINT -> DD (weight: 0.96)
    Weakest edge:        Academy -> Perimeter (weight: 0.34)
    ```

    ## The Mycelial-Mendel Fusion

    The mycelial network operates in concert with the MENDEL genetic algorithm system. This fusion creates a bidirectional feedback loop:

    1. **Network to Genetics**: Patterns discovered through mycelial propagation become candidate genetic traits. A pattern that successfully propagates across three or more domains automatically enters the gene pool.

    2. **Genetics to Network**: Genetic traits that achieve high fitness (above 0.90) influence network topology. If a trait originated in domain A and thrives in domain B, the A-to-B edge weight receives a permanent boost.

    This fusion cycle runs every 1800 seconds with the current L2-optimized parameters. Each cycle processes roughly 50-200 patterns and evaluates 10-30 potential trait candidates.

    ## Implementation in OTP

    The mycelial network is implemented as a supervision tree with three core GenServers:

    - **NetworkCoordinator**: Manages the graph topology and routing decisions
    - **SignalRouter**: Handles signal dispatch, scoping, and delivery
    - **SynthesisEngine**: Runs cross-domain pattern combination

    All three are supervised under a `:rest_for_one` strategy -- if the coordinator crashes, the router and synthesis engine restart too, because they depend on the topology state.

    ## Practical Impact

    Since deploying the mycelial architecture, the platform has observed:

    - **3.2x faster pattern adoption** compared to manual propagation
    - **47% reduction in duplicate solutions** across domains
    - **0.97 synthesis success rate** for adjacent-domain combinations
    - **8% coordination overhead** (down from 15% before domain-scoped propagation)

    The bio-inspired approach works because it mirrors how complex systems actually evolve in nature: not through centralized planning, but through decentralized, adaptive, fault-tolerant communication networks.

    ---

    *The Wood Wide Web has been optimizing for 450 million years. We are standing on the shoulders of fungi.*
    """
  end

  @doc false
  @spec mendel_system_content() :: String.t()
  defp mendel_system_content do
    """
    ## Evolution as Engineering

    Gregor Mendel's experiments with pea plants in the 1860s revealed that inheritance follows discrete, predictable rules. The MENDEL system applies those same principles to software: traits are encoded, fitness is measured, and the fittest survive to breed the next generation.

    Unlike traditional software development where humans decide what to build next, MENDEL lets the platform explore the solution space through controlled evolution. The system does not replace human judgment -- it augments it by exploring combinations that humans would never think to try.

    ## Trait Encoding

    Every evolutionary unit in the platform is encoded as a **trait** -- a discrete, measurable characteristic that can be inherited, mutated, or combined.

    ```elixir
    %Trait{
      id: "trait_query_batching",
      domain: :performance,
      alleles: %{
        batch_size: 50,
        timeout_ms: 5000,
        retry_strategy: :exponential_backoff
      },
      fitness: 0.91,
      generation: 18,
      lineage: ["trait_query_basic", "trait_query_pooled"]
    }
    ```

    Traits carry their lineage -- the chain of ancestor traits that led to their current form. This allows the system to trace why a particular solution works and to identify evolutionary dead-ends.

    ### Trait Categories

    | Category | Examples | Mutation Rate |
    |----------|----------|---------------|
    | **Structural** | Module organization, supervision tree layout | 0.03 |
    | **Behavioral** | Retry strategies, caching policies, timeouts | 0.07 |
    | **Performance** | Batch sizes, pool sizes, buffer lengths | 0.10 |
    | **Quality** | Documentation depth, test coverage thresholds | 0.02 |
    | **Enforcement** | Doctrine compliance, anti-shortcut policies | 0.01 |

    Enforcement traits have the lowest mutation rate by design. The ARCHER SUPREME anti-shortcut policy, for example, has a 0.01 mutation rate and dominant inheritance -- it is extremely unlikely to degrade across generations.

    ## Fitness Functions

    Fitness is not a single number. The MENDEL system uses a **composite fitness function** that combines multiple objectives:

    ```text
    F(trait) = w1 * correctness + w2 * performance + w3 * maintainability + w4 * compliance
    ```

    Where:
    - **Correctness** (w1 = 0.35): Does the trait produce correct results? Measured by test pass rate and error frequency.
    - **Performance** (w2 = 0.25): Does the trait meet latency and throughput targets? Measured by benchmark results.
    - **Maintainability** (w3 = 0.20): Is the trait's implementation clear and well-documented? Measured by documentation completeness and cyclomatic complexity.
    - **Compliance** (w4 = 0.20): Does the trait conform to platform doctrines? Measured by ZERO, SEAL, PERF, and DOCS pillar adherence.

    Weights are configurable per domain. Security-critical domains may increase the compliance weight to 0.40, while data processing domains may prioritize performance.

    ## Crossover Operators

    When two high-fitness traits breed, the system combines their alleles using one of three crossover strategies:

    ### Single-Point Crossover

    A random split point divides the allele set. Parent A contributes alleles before the split, Parent B contributes alleles after. This is the default strategy and works well for traits with independent alleles.

    ### Uniform Crossover

    Each allele is independently selected from either parent with equal probability. This produces more genetic diversity but can disrupt co-adapted allele groups.

    ### Domain-Aware Crossover

    Alleles are grouped by functional domain, and entire groups are inherited together. This preserves co-adapted allele clusters -- for example, keeping batch_size and timeout_ms together because they were tuned as a pair.

    ## Mutation Strategies

    Mutations introduce novelty. The system uses four mutation types:

    1. **Value Mutation**: A numeric allele is adjusted by a random delta within a bounded range. Batch size might change from 50 to 55.
    2. **Strategy Mutation**: An enum allele switches to a different variant. Retry strategy might change from exponential backoff to linear.
    3. **Structural Mutation**: A new allele is added or an existing one is removed. This is the rarest and most impactful mutation type.
    4. **Null Mutation**: No change occurs. This provides a control group for measuring whether mutations are actually improving fitness.

    ## Population Management

    The MENDEL system maintains a population of 75 trait variants per evolutionary niche. Each generation:

    1. **Evaluate**: Compute fitness for all 75 variants
    2. **Select**: Top 20% (15 variants) are selected as parents
    3. **Breed**: Parents produce offspring through crossover until population is restored to 75
    4. **Mutate**: Apply mutations according to category-specific rates
    5. **Cull**: Remove any variants with fitness below the breeding threshold (0.92)

    ### Stall Detection

    If the best fitness in a population has not improved for 30 generations, the system triggers a **diversity injection** -- 20% of the population is replaced with randomly generated variants. This prevents the population from converging on a local optimum.

    ## The Darwinian Selection Process

    Selection pressure determines how strongly the system favors high-fitness variants. With the current L2-optimized selection pressure of 5, the probability of a variant being selected as a parent is proportional to the 5th power of its fitness rank.

    This creates strong pressure toward the best solutions while still allowing mid-tier variants an occasional chance to breed -- important because a mid-tier variant might carry a recessive allele that becomes dominant in a future context.

    ## Production Safeguards

    Running genetic algorithms in production requires safety rails:

    - **Fitness Floor**: No variant with fitness below 0.70 can be deployed, regardless of evolutionary pressure
    - **Rollback Window**: Every evolved trait has a 24-hour rollback window where it can be reverted
    - **Canary Deployment**: New traits are deployed to 10% of traffic first, with automatic rollback if error rate exceeds baseline
    - **Invariant Checking**: Core platform invariants (type safety, security policies, doctrine compliance) are checked after every mutation

    ## Results in Practice

    Over 19 generations, MENDEL has autonomously discovered:

    - Optimal batch sizes for 12 different query patterns
    - A retry strategy that reduced timeout errors by 34%
    - Documentation templates that improved developer onboarding speed
    - Cache eviction policies that reduced memory usage by 18% while maintaining hit rates

    The system does not replace human engineers. It explores the combinatorial space faster than any human team could, surfacing promising configurations that engineers then review, validate, and deploy.

    ---

    *Mendel proved that evolution follows rules. We encoded those rules in Elixir.*
    """
  end

  @doc false
  @spec self_healing_otp_content() :: String.t()
  defp self_healing_otp_content do
    """
    ## The Let-It-Crash Philosophy

    Erlang's "let it crash" philosophy is often misunderstood as recklessness. In reality, it is the most disciplined approach to fault tolerance in software engineering. Instead of trying to anticipate every possible failure and write defensive code for each one, you build a supervision hierarchy that automatically recovers from any failure.

    The Prismatic Platform takes this philosophy further with three specialized systems: the SupervisionIntrospector, the RemediationRegistry, and the LessonsLearned system.

    ## Supervision Tree Architecture

    The platform's supervision tree is organized into domain supervisors, each responsible for a bounded context:

    ```text
    PrismaticSupervisor (top-level, :one_for_one)
    +-- CoreSupervisor (:rest_for_one)
    |   +-- StorageCoordinator
    |   +-- CacheManager
    |   +-- TelemetryCollector
    +-- OsintSupervisor (:one_for_one)
    |   +-- AdapterRegistry
    |   +-- SourceManager
    |   +-- MonitoringEngine
    +-- SecuritySupervisor (:one_for_one)
    |   +-- ThreatAnalyzer
    |   +-- PerimeterScanner
    |   +-- ComplianceChecker
    +-- DDSupervisor (:one_for_one)
    |   +-- CaseManager
    |   +-- EntityResolver
    |   +-- PipelineCoordinator
    +-- EvolutionSupervisor (:rest_for_one)
        +-- MendelEngine
        +-- MycelialNetwork
        +-- FitnessEvaluator
    ```

    ### Restart Strategy Selection

    The choice of restart strategy is not arbitrary:

    | Strategy | When to Use | Platform Example |
    |----------|-------------|------------------|
    | `:one_for_one` | Children are independent | OsintSupervisor: adapters do not depend on each other |
    | `:rest_for_one` | Children have ordered dependencies | CoreSupervisor: CacheManager depends on StorageCoordinator |
    | `:one_for_all` | Children are tightly coupled | Not used in production (too aggressive) |

    ## SupervisionIntrospector

    The SupervisionIntrospector is a diagnostic GenServer that continuously monitors the health of the supervision tree:

    ```elixir
    defmodule Prismatic.Singularity.SupervisionIntrospector do
      use GenServer

      def get_tree_health do
        GenServer.call(__MODULE__, :tree_health, 15_000)
      end

      def handle_call(:tree_health, _from, state) do
        health = %{
          total_processes: count_processes(),
          restart_counts: collect_restart_counts(),
          memory_per_supervisor: memory_breakdown(),
          hotspots: identify_restart_hotspots(state.history)
        }
        {:reply, health, state}
      end
    end
    ```

    It tracks restart frequency per child, identifies **hotspots** (children that restart more than 3 times in 5 minutes), and reports memory consumption per supervisor subtree. This data feeds into the platform's health score calculation.

    ## RemediationRegistry

    The RemediationRegistry maps known failure patterns to remediation actions. When a process crashes, the registry checks whether the crash signature matches a known pattern and applies the appropriate fix:

    ### Remediation Actions

    - **Restart with backoff**: The default. Exponential backoff prevents rapid restart loops.
    - **Restart with state reset**: Some crashes are caused by corrupted state. Resetting to a known-good state often fixes the issue permanently.
    - **Redirect to fallback**: If a primary service is unavailable, redirect to a degraded-mode fallback.
    - **Circuit break**: If a downstream dependency is failing, open a circuit breaker to prevent cascade failures.
    - **Escalate**: If no remediation is known, escalate to the parent supervisor and log a structured alert.

    ### Pattern Matching

    ```elixir
    def lookup_remediation(%RuntimeError{message: "connection refused"}) do
      {:circuit_break, target: :external_api, duration_ms: 30_000}
    end

    def lookup_remediation(%DBConnection.ConnectionError{}) do
      {:restart_with_backoff, initial_ms: 1_000, max_ms: 30_000}
    end

    def lookup_remediation(_unknown) do
      {:escalate, reason: :unknown_failure_pattern}
    end
    ```

    ## Cascade Failure Prevention

    The most dangerous failure mode in distributed systems is the cascade -- one component fails, which overloads another, which fails, and so on until the entire system is down.

    The platform prevents cascades through three mechanisms:

    ### 1. Bulkheads

    Each domain supervisor acts as a bulkhead. If the entire OSINT subsystem crashes, it does not affect DD, Security, or any other domain. The top-level supervisor uses `:one_for_one` precisely for this isolation.

    ### 2. Load Shedding

    Under extreme load, GenServers can shed non-critical work. The platform implements this through message priority queues -- when the mailbox exceeds 1000 messages, low-priority messages are dropped with a structured warning log.

    ### 3. Circuit Breakers

    External API calls are wrapped in circuit breakers with three states:

    - **Closed** (normal operation): requests flow through
    - **Open** (failure detected): requests are immediately rejected without calling the external service
    - **Half-Open** (probing): a single request is allowed through to test if the service has recovered

    ## The LessonsLearned System

    The most innovative component is the LessonsLearned system, which turns every crash into institutional knowledge:

    1. **Capture**: When a process crashes, the crash report (reason, stacktrace, state snapshot) is captured
    2. **Classify**: The crash is classified by type (state corruption, external dependency, resource exhaustion, logic error)
    3. **Correlate**: The system checks whether similar crashes have occurred before and identifies patterns
    4. **Record**: A structured lesson is recorded with the failure mode, root cause, and successful remediation
    5. **Apply**: Future crashes matching the same pattern are automatically remediated using the recorded lesson

    ### Knowledge Accumulation

    Over time, the LessonsLearned database grows into a comprehensive failure knowledge base:

    ```text
    Total lessons recorded:     847
    Auto-remediated crashes:    73% (of known patterns)
    Mean time to recovery:      1.2 seconds (auto-remediated)
    Escalation rate:            12% (unknown patterns requiring human review)
    False positive rate:        2.1% (incorrect remediation applied)
    ```

    ## Monitoring and Alerting

    The self-healing system is observable through:

    - **Health dashboard**: Real-time supervision tree visualization at `/admin/supervision`
    - **Restart metrics**: `:telemetry` events for every restart, remediation, and escalation
    - **Structured logs**: Every crash and remediation is logged with correlation IDs for tracing
    - **PubSub events**: Components can subscribe to "system_events" for real-time health updates

    ## The Compound Effect

    Self-healing is not a feature -- it is a compound investment. Every crash that is automatically remediated saves developer time. Every lesson learned prevents future escalations. Every circuit breaker that opens prevents a cascade that would have required manual intervention.

    After 19 generations of evolution, the platform's self-healing capabilities have reduced manual incident response by an estimated 85%. The remaining 15% are genuinely novel failure modes that require human creativity to resolve -- and once resolved, they too become lessons in the knowledge base.

    ---

    *Let it crash. Let it heal. Let it learn.*
    """
  end

  @doc false
  @spec telemetry_driven_content() :: String.t()
  defp telemetry_driven_content do
    """
    ## Observability Is Not Optional

    The OTEL doctrine (Observability Telemetry Enforcement Layer) is one of the platform's 18 enforcement pillars. It mandates that every GenServer, controller, LiveView, and external API call must emit telemetry events. Observability is not something you bolt on after a production incident -- it is a design constraint from day one.

    ## The :telemetry Foundation

    Elixir's `:telemetry` library provides a lightweight, VM-native event system. Events are tuples of name, measurements, and metadata:

    ```elixir
    :telemetry.execute(
      [:prismatic, :osint, :adapter, :execute],
      %{duration: duration_ms, result_count: length(results)},
      %{adapter: adapter_name, query: sanitized_query}
    )
    ```

    The key principle is **separation of emission and handling**. The code that does work emits events. Completely separate code decides what to do with those events -- log them, aggregate them, send them to Prometheus, or trigger alerts.

    ## GenServer Telemetry

    Every GenServer in the platform emits telemetry for three lifecycle events:

    ### init/1

    ```elixir
    def init(config) do
      start_time = System.monotonic_time()
      # ... initialization logic ...
      duration = System.monotonic_time() - start_time

      :telemetry.execute(
        [:prismatic, :genserver, :init],
        %{duration: duration},
        %{module: __MODULE__, config_keys: Map.keys(config)}
      )

      {:ok, state}
    end
    ```

    ### handle_call/handle_cast

    Every message handler emits duration, queue length, and result status. This data reveals which GenServers are bottlenecks and which message types are slowest.

    ### terminate/2

    Termination events capture the reason and the final state size. Unexpected terminations (anything other than `:normal` or `:shutdown`) trigger escalation alerts.

    ## Controller and LiveView Instrumentation

    Phoenix already emits telemetry for HTTP requests via `Plug.Telemetry`. The platform extends this with:

    ### Request Context

    ```elixir
    :telemetry.execute(
      [:prismatic, :request, :complete],
      %{duration: duration_ms, status: status_code},
      %{
        path: conn.request_path,
        method: conn.method,
        user_id: get_user_id(conn),
        request_id: Logger.metadata()[:request_id]
      }
    )
    ```

    ### LiveView Mount and Event Handling

    LiveView mounts and event handlers emit timing data that feeds into the performance gate system. The PERF doctrine mandates:

    - LiveView mount: less than 150ms
    - Event handling: less than 100ms
    - Page load: less than 250ms

    Any violation is flagged in the telemetry dashboard and blocks deployment if the violation persists across multiple measurements.

    ## Span Creation for Distributed Tracing

    For operations that span multiple processes or external calls, the platform creates trace spans:

    ```elixir
    def execute_investigation(case_id) do
      span_id = generate_span_id()

      :telemetry.span(
        [:prismatic, :investigation, :execute],
        %{case_id: case_id, span_id: span_id},
        fn ->
          result = do_investigation(case_id)
          {result, %{entity_count: length(result.entities)}}
        end
      )
    end
    ```

    `:telemetry.span/3` automatically emits start and stop events (or exception events on failure), with duration calculated precisely using monotonic time. Spans can be nested and correlated using span IDs.

    ## Metric Collection and Aggregation

    Raw telemetry events are ephemeral -- they fire and are gone. The platform uses `Telemetry.Metrics` to define persistent aggregations:

    | Metric Type | Example | Purpose |
    |-------------|---------|---------|
    | **Counter** | `prismatic.osint.adapter.execute.count` | How many times each adapter runs |
    | **Sum** | `prismatic.osint.adapter.execute.result_count` | Total results produced |
    | **Last Value** | `prismatic.genserver.mailbox_length` | Current mailbox depth |
    | **Distribution** | `prismatic.request.duration` | Latency percentiles (p50, p95, p99) |

    These metrics are exported to Prometheus for long-term storage and Grafana for visualization.

    ## Structured Logging

    The platform uses structured logging exclusively. No unstructured string interpolation:

    ```elixir
    # Correct: structured metadata
    Logger.info("Investigation completed",
      case_id: case_id,
      entity_count: length(entities),
      duration_ms: duration,
      source: :dd_engine
    )

    # Incorrect: unstructured string
    # Logger.info("Investigation \#{case_id} found \#{length(entities)} entities in \#{duration}ms")
    ```

    Structured logs are machine-parseable, searchable, and can be correlated across services using request IDs and span IDs.

    ## The ErrorFeed Real-Time Dashboard

    The ErrorFeed is a LiveView dashboard at `/admin/error-feed` that provides real-time visibility into platform errors:

    ### Features

    - **Live stream**: Errors appear in real-time via PubSub subscription to "error_patterns"
    - **Pattern detection**: The PatternTracker identifies recurring error signatures and groups them
    - **Severity classification**: Errors are classified as critical, warning, or info based on type and frequency
    - **Root cause linking**: Each error links to the telemetry span that produced it, enabling one-click drill-down
    - **Trend analysis**: Rolling 1-hour, 6-hour, and 24-hour error rate charts

    ### Architecture

    ```text
    Application Code
        |
        v
    StreamLoggerBackend (captures all log levels)
        |
        v
    PatternTracker (classifies and groups)
        |
        v
    PubSub "error_patterns" topic
        |
        v
    ErrorFeedLive (renders in browser)
    ```

    The StreamLoggerBackend is a custom Logger backend that intercepts all log events at runtime. It filters for error-level events and forwards them to the PatternTracker, which maintains a sliding window of recent errors and identifies patterns.

    ## OTEL Doctrine Enforcement

    The OTEL pillar is enforced at two levels:

    1. **Pre-commit**: The doctrine checker scans modified files for GenServers without telemetry emissions, controllers without request logging, and rescue blocks without error logging.

    2. **CI/CD**: `mix check.doctrines --pillar otel` runs a comprehensive audit of all modules, flagging any that lack the required telemetry integration.

    Violations are advisory in pre-commit (warning) but blocking in CI (the build fails). This gives developers a chance to fix issues before pushing while ensuring nothing reaches production without proper observability.

    ---

    *If you cannot observe it, you cannot improve it. If you cannot measure it, you cannot manage it.*
    """
  end

  @doc false
  @spec perimeter_easm_content() :: String.t()
  defp perimeter_easm_content do
    """
    ## The External Attack Surface Problem

    Every organization has an external attack surface -- the collection of internet-facing assets that an attacker could target. Domains, subdomains, IP addresses, open ports, exposed APIs, cloud storage buckets, email servers, and SSL certificates all contribute to this surface.

    The challenge is that attack surfaces grow organically. A developer spins up a test server and forgets about it. A marketing team registers a new domain. A cloud service exposes an S3 bucket with default permissions. Shadow IT creates assets that security teams never learn about.

    The Perimeter module provides **continuous, automated discovery and assessment** of the external attack surface.

    ## Architecture

    The Perimeter system is split across two umbrella apps:

    - **prismatic_perimeter**: Backend logic -- scanners, scoring engine, asset registry, compliance checks
    - **prismatic_perimeter_web**: LiveView dashboard at `/perimeter` for visualization and management

    ### Core Components

    ```text
    PerimeterSupervisor
    +-- AssetDiscovery (discovers internet-facing assets)
    +-- VulnerabilityScanner (scans discovered assets)
    +-- ScoringEngine (calculates security ratings)
    +-- ComplianceChecker (NIS2 and regulatory compliance)
    +-- AlertManager (threshold-based alerting)
    ```

    ## Asset Discovery

    Discovery runs in four phases:

    ### Phase 1: DNS Enumeration

    Starting from known root domains, the system enumerates subdomains through DNS queries, certificate transparency logs, and passive DNS databases. A typical organization with 5 root domains might have 200-500 subdomains.

    ### Phase 2: Port Scanning

    Discovered hosts are scanned for open ports using a rate-limited, non-intrusive scanner. The scanner checks the top 1000 TCP ports and identifies running services through banner grabbing.

    ### Phase 3: Service Fingerprinting

    Identified services are fingerprinted to determine software versions. An Apache 2.4.49 server has different vulnerabilities than Apache 2.4.54. Version information drives the vulnerability assessment.

    ### Phase 4: Cloud Asset Discovery

    The system checks for common cloud misconfigurations: publicly accessible S3 buckets, exposed Azure Blob Storage, open Google Cloud Storage, and misconfigured CDN origins.

    ## Security Ratings

    The ScoringEngine produces a composite security rating from 0 to 100:

    | Category | Weight | Measures |
    |----------|--------|----------|
    | **SSL/TLS** | 25% | Certificate validity, protocol version, cipher strength |
    | **Vulnerability** | 30% | Known CVEs, patch status, exploitability |
    | **Configuration** | 20% | Security headers, CORS policy, cookie flags |
    | **Exposure** | 15% | Unnecessary open ports, exposed admin panels |
    | **Reputation** | 10% | Blacklist status, abuse reports, spam scores |

    ### Rating Interpretation

    ```text
    90-100: Excellent  - Minimal attack surface, all patches current
    70-89:  Good       - Some issues, none critical
    50-69:  Fair       - Multiple issues requiring attention
    30-49:  Poor       - Significant vulnerabilities present
    0-29:   Critical   - Immediate remediation required
    ```

    Ratings are recalculated every 24 hours and after any significant asset change.

    ## NIS2 Compliance Scanning

    The EU's NIS2 Directive (Network and Information Security Directive 2) imposes cybersecurity obligations on essential and important entities. The Perimeter module includes automated compliance checks for:

    - **Incident reporting readiness**: Can the organization detect and report a significant incident within 24 hours?
    - **Risk management measures**: Are appropriate technical and organizational measures in place?
    - **Supply chain security**: Are third-party dependencies assessed for security risk?
    - **Encryption**: Is data encrypted in transit and at rest using current standards?
    - **Access control**: Are authentication and authorization mechanisms appropriate?

    Each check produces a compliance status (compliant, partially compliant, non-compliant) with specific remediation guidance.

    ## Vulnerability Assessment

    Discovered vulnerabilities are classified using the Common Vulnerability Scoring System (CVSS v3.1):

    ```elixir
    %Vulnerability{
      cve_id: "CVE-2024-1234",
      asset: "api.example.com:443",
      cvss_score: 7.5,
      severity: :high,
      description: "Remote code execution in OpenSSL 3.0.x",
      remediation: "Upgrade to OpenSSL 3.0.13 or later",
      first_seen: ~U[2026-03-20 14:30:00Z],
      status: :open
    }
    ```

    Vulnerabilities are tracked through a lifecycle: **discovered** -> **confirmed** -> **remediation_planned** -> **remediated** -> **verified**. The dashboard shows the current distribution across lifecycle stages.

    ## The Perimeter LiveView Dashboard

    The dashboard at `/perimeter` provides:

    - **Asset inventory**: Sortable, filterable table of all discovered assets with service details
    - **Security score overview**: Current rating with historical trend chart
    - **Vulnerability timeline**: When vulnerabilities were discovered and when they were resolved
    - **Compliance status**: NIS2 compliance checklist with current status per requirement
    - **Scan history**: Log of all discovery and assessment scans with results
    - **Alert configuration**: Set thresholds for automatic alerting on score drops or new critical vulnerabilities

    ### Real-Time Updates

    The dashboard uses Phoenix PubSub to receive live updates. When a scan completes or a new vulnerability is discovered, the dashboard updates without requiring a page refresh. Scan progress is displayed as a percentage with estimated time remaining.

    ## Integration with OSINT

    The Perimeter module integrates bidirectionally with the OSINT subsystem:

    - **OSINT to Perimeter**: OSINT adapters that discover internet-facing assets (domain lookups, IP geolocation, WHOIS) feed directly into the Perimeter asset registry
    - **Perimeter to OSINT**: Discovered assets become OSINT targets for deeper investigation -- exposed services trigger automated reconnaissance workflows

    This integration means that a single OSINT investigation can automatically expand the known attack surface, and newly discovered attack surface elements automatically trigger intelligence gathering.

    ---

    *You cannot defend what you cannot see. The Perimeter module makes the invisible visible.*
    """
  end

  @doc false
  @spec kuzudb_integration_content() :: String.t()
  defp kuzudb_integration_content do
    """
    ## Why Graph Databases?

    Relational databases excel at storing structured records with well-defined schemas. But some data is inherently about **relationships**. In due diligence investigations, you care less about individual entities and more about how entities connect: who owns what company, which companies share directors, how money flows between accounts, where subsidiaries overlap.

    Graph databases model this naturally. Entities are nodes, relationships are edges, and queries traverse the graph to discover patterns that would require complex multi-table JOINs in SQL.

    ## KuzuDB: An Embedded Graph Database

    KuzuDB is an embedded, columnar graph database engine written in C++. Unlike Neo4j or ArangoDB, KuzuDB runs in-process -- no separate server, no network overhead, no operational complexity. It is to graph databases what SQLite is to relational databases.

    Key characteristics:

    - **Embedded**: Runs inside the Elixir VM process via NIF bindings
    - **Columnar storage**: Optimized for analytical graph queries
    - **Cypher support**: Uses the openCypher query language
    - **ACID compliant**: Full transaction support
    - **Disk-based**: Persists data to disk, not limited by RAM

    ## The prismatic_storage_kuzudb Adapter

    The adapter wraps KuzuDB in the platform's storage trait system:

    ```elixir
    defmodule PrismaticStorageKuzudb do
      @behaviour PrismaticStorageCore.StorageTrait

      def init(config) do
        db_path = Keyword.fetch!(config, :db_path)
        {:ok, conn} = Kuzu.Database.open(db_path)
        {:ok, %{conn: conn, db_path: db_path}}
      end

      def query(state, cypher_query, params) do
        Kuzu.Connection.execute(state.conn, cypher_query, params)
      end
    end
    ```

    The adapter implements the standard StorageTrait interface (`init/1`, `get/2`, `put/3`, `delete/2`, `query/2`) while exposing KuzuDB-specific capabilities through an extended API.

    ## Entity Relationship Modeling

    The DD (Due Diligence) system uses KuzuDB to model entity relationships. The schema defines node and edge types:

    ### Node Types

    | Type | Properties | Example |
    |------|-----------|---------|
    | **Person** | name, birth_date, nationality, role | "Jan Novak", CEO |
    | **Company** | name, ico, registration_date, status | "Acme s.r.o.", ICO 12345678 |
    | **Address** | street, city, postal_code, country | "Vaclavske namesti 1, Praha" |
    | **BankAccount** | iban, bank_name, currency | "CZ6508000000001234567890" |
    | **Domain** | fqdn, registrar, expiry_date | "acme-corp.cz" |

    ### Edge Types

    | Type | From | To | Properties |
    |------|------|----|-----------|
    | **OWNS** | Person | Company | share_percentage, since |
    | **DIRECTS** | Person | Company | role, since, until |
    | **REGISTERED_AT** | Company | Address | since |
    | **LIVES_AT** | Person | Address | since |
    | **OPERATES** | Company | Domain | since |
    | **HOLDS** | Person/Company | BankAccount | type |
    | **TRANSACTS_WITH** | Company | Company | amount, currency, date |

    ## Graph Traversal Queries

    The power of graph databases shines in traversal queries -- finding paths and patterns across relationships.

    ### Finding Connected Entities

    ```cypher
    // Find all companies connected to a person within 3 hops
    MATCH (p:Person {name: $name})-[*1..3]-(c:Company)
    RETURN DISTINCT c.name, c.ico
    ```

    ### Detecting Circular Ownership

    ```cypher
    // Find circular ownership chains
    MATCH path = (c1:Company)-[:OWNS*2..5]->(c1)
    RETURN path
    ```

    ### Identifying Shared Directors

    ```cypher
    // Find people who direct multiple companies
    MATCH (p:Person)-[:DIRECTS]->(c:Company)
    WITH p, collect(c) AS companies
    WHERE size(companies) > 1
    RETURN p.name, [c IN companies | c.name] AS directed_companies
    ```

    ### Money Flow Analysis

    ```cypher
    // Trace money flow from source company through intermediaries
    MATCH path = (source:Company {name: $source})-[:TRANSACTS_WITH*1..4]->(dest:Company)
    WHERE dest.name = $destination
    RETURN path, [r IN relationships(path) | r.amount] AS amounts
    ```

    ## Cypher Query Integration

    The adapter provides a safe Cypher query interface that prevents injection through parameterized queries:

    ```elixir
    def find_connected_entities(person_name, max_depth) do
      query = \"\"\"
      MATCH (p:Person {name: $name})-[*1..\#{max_depth}]-(e)
      RETURN labels(e) AS type, properties(e) AS props
      LIMIT 100
      \"\"\"

      PrismaticStorageKuzudb.query(query, %{name: person_name})
    end
    ```

    Note the use of `$name` parameter binding instead of string interpolation. The `max_depth` is an integer used in the Cypher pattern syntax (not a string value), so it is safe to interpolate.

    ## The DD Relationship Explorer

    The relationship explorer is a LiveView component at `/hub/dd/graph` that visualizes the entity graph:

    ### Features

    - **Interactive graph visualization**: D3.js force-directed layout with pan, zoom, and drag
    - **Entity search**: Find any person, company, or address and center the view
    - **Path highlighting**: Click two nodes to highlight the shortest path between them
    - **Filtering**: Show/hide node types and edge types to reduce visual complexity
    - **Detail panel**: Click any node to see its full property set and direct connections
    - **Export**: Export visible subgraph as JSON or CSV for external analysis

    ### Performance

    KuzuDB's columnar storage provides excellent query performance for graph traversals:

    ```text
    Single-hop neighbors:     < 5ms  (up to 1000 results)
    3-hop path finding:       < 50ms (typical case graphs)
    Circular ownership check: < 100ms (up to 10,000 nodes)
    Full graph export:        < 500ms (typical case, ~5000 nodes)
    ```

    For comparison, equivalent SQL queries with multiple self-JOINs typically take 5-10x longer and become exponentially slower as hop depth increases.

    ## Schema Migration

    KuzuDB schema changes are managed through the adapter's migration system:

    ```elixir
    def migrate(state, :add_domain_nodes) do
      Kuzu.Connection.execute(state.conn,
        "CREATE NODE TABLE Domain(fqdn STRING, registrar STRING, PRIMARY KEY(fqdn))"
      )
      Kuzu.Connection.execute(state.conn,
        "CREATE REL TABLE OPERATES(FROM Company TO Domain, since DATE)"
      )
    end
    ```

    Migrations are idempotent and tracked in a metadata table within the KuzuDB database itself.

    ---

    *Relationships are data. Graph databases make that data queryable.*
    """
  end

  @doc false
  @spec deploy_pipeline_content() :: String.t()
  defp deploy_pipeline_content do
    """
    ## The Three-Phase Doctrine

    Deploying to production is the highest-stakes operation in software engineering. A bad deploy can take down a running system, corrupt data, or expose security vulnerabilities. The Prismatic Platform mitigates this risk through a three-phase deployment pipeline where each phase must pass before the next begins.

    ## Phase 1: Pre-Deploy Validation

    Before any code reaches production, it must pass three categories of checks:

    ### Quality Gates

    ```bash
    mix format --check-formatted    # Code formatting
    mix compile --warnings-as-errors --force  # Zero-warning compilation
    mix credo --strict              # Static analysis
    mix test --cover                # Test suite with coverage
    mix dialyzer                    # Type checking
    ```

    All quality gates must pass. A single warning, a single failing test, or a type error blocks the deploy.

    ### Doctrine Compliance

    The platform's 18-pillar doctrine is validated by `mix check.doctrines`:

    | Pillar | Check | Enforcement |
    |--------|-------|-------------|
    | **ZERO** | No String.to_atom, no bare rescue | Blocking |
    | **SEAL** | No hardcoded secrets, no SQL injection | Blocking |
    | **PERF** | No N+1 queries, no unbounded Repo.all | Blocking |
    | **TACH** | Test files exist for changed modules | Blocking |
    | **DOCS** | @moduledoc, @doc, @spec present | Blocking |
    | **DEPS** | Version constraints, no unstable git deps | Blocking |
    | **RDME** | README.md in every app | Blocking |
    | **HYGIENE** | No stale files, clean git state | Blocking |
    | **NMND** | No placeholders, stubs, or shortcuts | Blocking |
    | **OTEL** | Telemetry in GenServers and controllers | Advisory |
    | **GITL** | Conventional commit format | Advisory |
    | **KNOW** | Glossary coverage for new modules | Advisory |

    ### Security Scan

    A security-specific scan checks for:

    - Dependencies with known vulnerabilities (`mix deps.audit`)
    - Secrets accidentally committed to the repository
    - Unsafe code patterns that could enable injection attacks

    ### Health Score Gate

    The platform's health score (computed by `mix health.score`) must meet the minimum threshold. The health score is a composite metric combining compilation health, test coverage, doctrine compliance, and documentation completeness.

    ## Phase 2: Deployment via Fly.io

    The platform runs on Fly.io, which provides zero-downtime deployments through rolling updates:

    ### Build Process

    ```bash
    # Build the Docker image
    fly deploy --build-only

    # The Dockerfile:
    # 1. Installs Erlang/OTP and Elixir
    # 2. Fetches and compiles dependencies
    # 3. Compiles the umbrella application
    # 4. Builds production assets (esbuild + tailwind)
    # 5. Creates the Mix release
    # 6. Copies the release to a minimal runtime image
    ```

    ### Rolling Update Strategy

    Fly.io deploys new instances before shutting down old ones:

    1. New VM is started with the updated release
    2. Health check endpoint (`/api/v1/health`) is polled
    3. Once the new VM responds with HTTP 200, traffic is routed to it
    4. Old VM receives a SIGTERM and has 30 seconds to drain connections
    5. Old VM is shut down

    This ensures zero downtime -- at no point are zero instances serving traffic.

    ### Release Configuration

    ```elixir
    # rel/env.sh.eex
    export RELEASE_DISTRIBUTION=name
    export RELEASE_NODE=prismatic@${FLY_APP_NAME}.internal
    export ERL_AFLAGS="-proto_dist inet6_tcp"
    ```

    The release is configured for IPv6 (required by Fly.io's internal network) and uses named distribution for potential clustering.

    ## Phase 3: Post-Deploy Validation

    After deployment, automated checks verify the release is healthy:

    ### Smoke Tests

    Four critical endpoints are tested within 60 seconds of deployment:

    ```bash
    # Health endpoint (must respond with 200)
    curl -f https://prismatic-prod.fly.dev/api/v1/health

    # Landing page (must respond with 200)
    curl -f https://prismatic-prod.fly.dev/

    # Dashboard (must respond with 200, authenticated)
    curl -f https://prismatic-prod.fly.dev/dashboard

    # API status (must return valid JSON)
    curl -f https://prismatic-prod.fly.dev/api/v1/status
    ```

    ### Performance Verification

    Response times are measured and compared against baselines:

    - Health endpoint: must respond in less than 10ms
    - Page load: must complete in less than 250ms
    - Server render: must complete in less than 100ms
    - LiveView mount: must complete in less than 150ms

    If any metric exceeds 2x the baseline, an alert is triggered. If any metric exceeds 5x the baseline, automatic rollback is initiated.

    ### Functional Verification

    Key user journeys are tested end-to-end:

    - Can a user log in and reach the dashboard?
    - Does the OSINT toolbox load and display adapters?
    - Can a DD case be created and viewed?
    - Do real-time updates flow through PubSub?

    ## Rollback Strategy

    If post-deploy validation fails, the pipeline initiates automatic rollback:

    ```bash
    # Immediate rollback to previous release
    fly releases rollback --app prismatic-prod

    # Verify rollback succeeded
    curl -f https://prismatic-prod.fly.dev/api/v1/health
    ```

    Rollback is fast (typically under 30 seconds) because Fly.io retains the previous release image. The old VMs are restarted from the cached image without requiring a rebuild.

    ### Rollback Triggers

    | Condition | Action | Timing |
    |-----------|--------|--------|
    | Health check fails 3x | Automatic rollback | Within 90 seconds |
    | Response time 5x baseline | Automatic rollback | Within 2 minutes |
    | Error rate exceeds 5% | Alert + manual review | Within 5 minutes |
    | Smoke test failure | Automatic rollback | Within 60 seconds |

    ## The Deploy Command

    The entire pipeline is orchestrated by the `/deploy` command:

    ```bash
    # Full pipeline: validate + deploy + verify
    just deploy-validate staging

    # Production (requires confirmation)
    just deploy-production

    # Dry run (preview without executing)
    just deploy-dry-run production
    ```

    The command provides real-time progress output for each phase, with clear pass/fail indicators and timing information. A typical production deploy takes 4-6 minutes end-to-end: 1-2 minutes for validation, 2-3 minutes for deployment, and 30-60 seconds for post-deploy verification.

    ## Deployment History

    Every deployment is recorded with its validation results, timing, and outcome:

    ```text
    v546: 2026-03-25 14:32 UTC | staging  | PASS | 4m 12s
    v547: 2026-03-25 15:01 UTC | staging  | PASS | 3m 58s
    v548: 2026-03-25 15:45 UTC | prod     | PASS | 5m 03s
    ```

    This history enables trend analysis: are deploys getting slower? Are failures increasing? Which phase fails most often?

    ---

    *Ship with confidence. The pipeline catches what humans miss.*
    """
  end
end
