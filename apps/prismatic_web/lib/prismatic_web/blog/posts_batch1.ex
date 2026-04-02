defmodule PrismaticWeb.Blog.PostsBatch1 do
  @moduledoc """
  Blog articles batch 1: Architecture and Engineering posts.

  Provides 7 in-depth technical articles covering the Prismatic Platform's
  architecture, engineering patterns, and quality enforcement systems.
  Articles are loaded at compile time and served via the blog registry.
  """

  @doc "Returns list of articles for batch 1."
  @spec articles() :: [map()]
  def articles do
    [
      article_1(),
      article_2(),
      article_3(),
      article_4(),
      article_5(),
      article_6(),
      article_7()
    ]
  end

  defp article_1 do
    %{
      slug: "the-18-pillar-doctrine-building-unbreakable-software-systems",
      title: "The 18-Pillar Doctrine: Building Unbreakable Software Systems",
      subtitle: "How systematic quality enforcement eliminates entire categories of bugs",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-05],
      category: :architecture,
      tags: ["doctrine", "quality", "enforcement", "architecture", "elixir"],
      reading_time_min: 12,
      summary:
        "The Prismatic Platform enforces quality through 18 interconnected pillars " <>
          "that cover architecture, security, performance, testing, and documentation. " <>
          "This article explains each pillar and how they work together to prevent defects.",
      content: eighteen_pillar_content(),
      related_glossary: [
        "doctrine",
        "pillar",
        "enforcement",
        "pre-commit",
        "quality",
        "architecture",
        "elixir",
        "compliance",
        "quality-gate",
        "pre-commit-hooks",
        "ci-cd"
      ],
      related_academy: ["quality-standards", "development-workflow"],
      related_labs: []
    }
  end

  defp article_2 do
    %{
      slug: "ets-backed-registries-sub-millisecond-access-in-elixir",
      title: "ETS-Backed Registries: Sub-Millisecond Access in Elixir",
      subtitle: "Using Erlang Term Storage for high-performance data registries",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-07],
      category: :engineering,
      tags: ["ets", "elixir", "performance", "registry", "otp"],
      reading_time_min: 10,
      summary:
        "ETS tables provide concurrent read access with sub-millisecond latency. " <>
          "The Prismatic Platform uses ETS for agent registries, OSINT tool catalogs, " <>
          "blog articles, and glossary terms with patterns you can apply to your own projects.",
      content: ets_registry_content(),
      related_glossary: [
        "ets",
        "registry",
        "agent",
        "osint",
        "genserver",
        "otp",
        "cache",
        "performance",
        "concurrency",
        "ets-table"
      ],
      related_academy: ["otp-fundamentals", "storage-patterns"],
      related_labs: []
    }
  end

  defp article_3 do
    %{
      slug: "umbrella-applications-at-scale-managing-94-apps",
      title: "Umbrella Applications at Scale: Managing 94 Apps",
      subtitle: "Lessons from running one of the largest Elixir umbrella projects",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-09],
      category: :architecture,
      tags: ["umbrella", "elixir", "monorepo", "architecture", "otp"],
      reading_time_min: 11,
      summary:
        "The Prismatic Platform runs 94 applications in a single umbrella project. " <>
          "This article covers domain boundary design, dependency management, " <>
          "cross-app communication, and the tooling required to keep it all working.",
      content: umbrella_at_scale_content(),
      related_glossary: [
        "umbrella",
        "app",
        "dependency",
        "pubsub",
        "otp",
        "elixir",
        "umbrella-application",
        "modularity",
        "domain-driven-design",
        "architecture"
      ],
      related_academy: ["getting-started", "otp-fundamentals", "development-workflow"],
      related_labs: []
    }
  end

  defp article_4 do
    %{
      slug: "liveview-performance-sub-250ms-page-loads",
      title: "LiveView Performance: Sub-250ms Page Loads",
      subtitle: "Performance engineering techniques for Phoenix LiveView applications",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-11],
      category: :engineering,
      tags: ["liveview", "phoenix", "performance", "websocket", "caching"],
      reading_time_min: 9,
      summary:
        "Achieving sub-250ms page loads in Phoenix LiveView requires careful attention " <>
          "to mount optimization, ETS caching, and error handling. This article shares " <>
          "the patterns we use across 30+ LiveView pages in production.",
      content: liveview_performance_content(),
      related_glossary: [
        "liveview",
        "mount",
        "ets",
        "performance",
        "phoenix",
        "phoenix-liveview",
        "caching",
        "websocket",
        "page-load",
        "server-render"
      ],
      related_academy: ["liveview-dashboards", "otp-fundamentals"],
      related_labs: []
    }
  end

  defp article_5 do
    %{
      slug: "phoenix-pubsub-at-scale-real-time-event-architecture",
      title: "Phoenix PubSub at Scale: Real-Time Event Architecture",
      subtitle: "Designing event-driven systems with Phoenix PubSub",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-13],
      category: :architecture,
      tags: ["pubsub", "phoenix", "events", "real-time", "architecture"],
      reading_time_min: 10,
      summary:
        "Phoenix PubSub powers real-time features across the Prismatic Platform, " <>
          "from DD pipeline events to error pattern tracking. This article covers " <>
          "topic design, subscriber patterns, and handling backpressure at scale.",
      content: pubsub_at_scale_content(),
      related_glossary: [
        "pubsub",
        "event",
        "pipeline",
        "subscriber",
        "phoenix-pubsub",
        "phoenix",
        "real-time",
        "backpressure",
        "message-passing",
        "architecture"
      ],
      related_academy: ["otp-fundamentals", "liveview-dashboards"],
      related_labs: []
    }
  end

  defp article_6 do
    %{
      slug: "property-based-testing-beyond-unit-tests-in-elixir",
      title: "Property-Based Testing: Beyond Unit Tests in Elixir",
      subtitle: "Using ExUnitProperties to find bugs that example-based tests miss",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-15],
      category: :engineering,
      tags: ["testing", "property-based", "exunit", "streamdata", "tach"],
      reading_time_min: 10,
      summary:
        "Property-based testing generates hundreds of random inputs to verify " <>
          "invariants that must always hold. This article shows how the TACH doctrine " <>
          "mandates property tests for pure modules and how StreamData generators work.",
      content: property_testing_content(),
      related_glossary: [
        "tach",
        "property-test",
        "streamdata",
        "generator",
        "testing",
        "exunit",
        "property-based-testing",
        "elixir",
        "quality",
        "invariant"
      ],
      related_academy: ["quality-standards", "formal-verification-guide"],
      related_labs: []
    }
  end

  defp article_7 do
    %{
      slug: "type-safe-apis-building-robust-elixir-type-systems",
      title: "Type-Safe APIs: Building Robust Elixir Type Systems",
      subtitle: "Compile-time safety through @type, @spec, and Dialyzer",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-17],
      category: :architecture,
      tags: ["types", "dialyzer", "spec", "api", "safety"],
      reading_time_min: 11,
      summary:
        "Elixir is dynamically typed, but the Prismatic Platform achieves strong " <>
          "type safety through comprehensive @type definitions, @spec annotations, " <>
          "and Dialyzer analysis. This article covers the platform's type architecture.",
      content: type_safe_apis_content(),
      related_glossary: [
        "type",
        "spec",
        "dialyzer",
        "api-response",
        "typespec",
        "elixir-typespec",
        "elixir",
        "api",
        "validation",
        "compilation"
      ],
      related_academy: ["quality-standards", "api-integration"],
      related_labs: []
    }
  end

  # ---------------------------------------------------------------------------
  # Content functions
  # ---------------------------------------------------------------------------

  defp eighteen_pillar_content do
    """
    ## Why 18 Pillars?

    Most software projects rely on a handful of linting rules and a CI pipeline to catch
    defects. The Prismatic Platform takes a fundamentally different approach: we define
    **18 interconnected quality pillars** that cover every dimension of software
    engineering, from architecture decisions to commit message formatting.

    Each pillar has a clear acronym, a set of banned patterns, and an enforcement level
    ranging from advisory to blocking. Together, they form a doctrine that eliminates
    entire categories of bugs before code ever reaches production.

    ## The Pillar Taxonomy

    The 18 pillars fall into four groups: **Architecture**, **Execution**,
    **Permanence**, and **Operations**.

    ### Architecture Pillars

    - **3NL (Three Nested Loops)**: Every session operates three layers simultaneously
      -- logic, neural, and linguistic. This ensures that AI-assisted development
      maintains context across reasoning, pattern recognition, and communication.

    - **FLLM (Flowbite LLM)**: CSS hygiene enforcement. No inline `style=` attributes,
      no `<style>` blocks, no custom CSS class definitions. All styling must use
      Tailwind utility classes or Flowbite components.

    - **PERF (Performance Engineering Runtime Fence)**: Bans N+1 queries,
      unbounded `Repo.all` calls, `length/1` for emptiness checks (O(n) vs O(1)),
      and blocking operations inside async handlers.

    ### Execution Pillars

    - **NMND (No Mercy, No Doubts)**: Zero tolerance for incomplete implementations.
      No stubs, no mocks in production code, no placeholders. Every function must be
      fully implemented.

    - **M5M (Max 5 Minutes)**: All tasks must decompose into steps of five minutes or
      less. This prevents scope creep and forces granular progress tracking.

    - **TACH (Total Assurance Comprehensive Hardened)**: Every `lib/*.ex` module must
      have a corresponding `_test.exs` file. Pure modules require property-based tests.
      LiveView changes require E2E tests.

    - **ZERO (Zero Error Runtime Operations)**: Bans `String.to_atom/1` (atom table
      exhaustion), bare rescue blocks (swallowed errors), and unsafe
      `:erlang.binary_to_term/1` without the `:safe` option.

    - **SEAL (Security Enforcement Absolute Lock)**: Prevents SQL injection via string
      interpolation in Ecto fragments, hardcoded secrets, and `Code.eval_string/1`
      with user input.

    ### Permanence Pillars

    - **NWB (No Way Back)**: Every solution must be permanent. No temporary hacks,
      no backwards compatibility shims. Clean breaks over compatibility layers.

    - **NCLB (No Claim Left Behind)**: Every platform claim (agent count, test count,
      app count) must be backed by verifiable evidence collected at runtime.

    - **DEPS (Dependency Engineering Protection Standard)**: Version constraints
      mandatory on all dependencies. No unstable git branches. Override dependencies
      require written justification.

    ### Operations Pillars

    - **DOCS (Documentation Omnipresent Comprehensive Standard)**: Every module needs
      `@moduledoc`. Every public function needs `@doc`, `@spec`, and an `iex>` doctest.

    - **OTEL (Observability Telemetry Enforcement Layer)**: GenServers must emit
      telemetry events. Controllers must log requests. Rescue blocks must log errors.

    - **GITL (Git Integration and Traceability Linkage)**: Commits must follow
      conventional commit format (`type(scope): description`).

    - **KNOW (Knowledge Coverage)**: New modules should have glossary entries.
      Academy topics are advisory but tracked.

    - **RDME (README Enforcement)**: Every umbrella app must have a `README.md` with
      parent navigation links and a standard structure.

    - **NLLB (No Link Left Behind)**: All internal documentation links must resolve
      to existing files. Broken links are detected by pre-commit hooks.

    - **HYGIENE (Repository Hygiene)**: Enforces clean repository state, prevents
      stale files, and validates archive integrity.

    ## Enforcement Levels

    Not all pillars block commits. The enforcement matrix has three tiers:

    | Tier | Pillars | Behavior |
    |------|---------|----------|
    | **Blocking** | ZERO, SEAL, PERF, HYGIENE, NMND, TACH, DOCS, DEPS, RDME | Pre-commit hook rejects commit |
    | **Advisory** | FLLM, OTEL, GITL, NCLB, KNOW, NLLB, M5M, NWB | Warning printed, commit proceeds |
    | **CI-only** | All 17 enforceable pillars | `mix check.doctrines` in CI pipeline |

    ## Living Enforcement

    The doctrine is not static. New pillars are added when recurring defect patterns
    emerge. HYGIENE was added as the 18th pillar after repository cleanliness issues
    were identified. The enforcement level of each pillar is reviewed quarterly and
    promoted from advisory to blocking as tooling matures.

    This systematic approach means that the Prismatic Platform does not rely on
    individual developer discipline. The system itself prevents defects.
    """
  end

  defp ets_registry_content do
    """
    ## The Problem with Database-Backed Registries

    When your platform manages 552 AI agents, 157 OSINT tool adapters, and hundreds of
    blog articles, every read matters. Querying PostgreSQL for metadata that rarely
    changes introduces unnecessary latency and database load. The solution is
    **Erlang Term Storage (ETS)**, a built-in key-value store that lives in process
    memory and supports concurrent reads without locking.

    ## ETS Fundamentals for Registry Design

    ETS tables are created by a process and destroyed when that process terminates.
    For registries, we use `:named_table` and `:public` access so any process can
    read without message passing:

    ```elixir
    :ets.new(:agent_registry, [
      :set,
      :named_table,
      :public,
      read_concurrency: true
    ])
    ```

    The `read_concurrency: true` option optimizes for workloads where reads vastly
    outnumber writes, which is exactly the pattern for registries.

    ## Compile-Time Loading Pattern

    The platform populates ETS tables at application startup by scanning the filesystem.
    The agent registry, for example, walks the `.aiad/agents/` directory and parses
    each `.agent.md` file:

    ```elixir
    defp load_agents do
      Path.wildcard("\#{root}/.aiad/agents/*.agent.md")
      |> Enum.map(&parse_agent_file/1)
      |> Enum.each(fn agent ->
        :ets.insert(:agent_registry, {agent.slug, agent})
      end)
    end
    ```

    This pattern means the registry is always consistent with the filesystem. Adding
    a new agent file automatically makes it discoverable at next startup.

    ## The Ensure-Table Pattern

    A critical pattern for ETS registries is idempotent table creation. Multiple
    processes may attempt to access the registry before it is initialized:

    ```elixir
    def ensure_table do
      case :ets.info(@table) do
        :undefined ->
          :ets.new(@table, [:set, :named_table, :public, read_concurrency: true])
          load_data()
          :ok
        _ ->
          :ok
      end
    end
    ```

    Every public function calls `ensure_table/0` before accessing data. This
    eliminates race conditions during startup without requiring a supervision tree
    dependency.

    ## Query Patterns

    ETS supports pattern matching through `:ets.match_object/2` and match
    specifications via `:ets.select/2`. For the OSINT tool registry, we filter
    by category:

    ```elixir
    def tools_by_category(category) do
      ensure_table()
      :ets.select(@table, [
        {{:"$1", :"$2"},
         [{:==, {:map_get, :category, :"$2"}, category}],
         [:"$2"]}
      ])
    end
    ```

    For simpler lookups, `:ets.lookup/2` returns results in constant time:

    ```elixir
    def get_by_slug(slug) do
      ensure_table()
      case :ets.lookup(@table, slug) do
        [{^slug, article}] -> {:ok, article}
        [] -> {:error, :not_found}
      end
    end
    ```

    ## Performance Characteristics

    ETS reads are measured in **microseconds**, not milliseconds. In benchmarks on
    the Prismatic Platform:

    | Operation | Latency | Notes |
    |-----------|---------|-------|
    | Single lookup | ~0.5 us | Constant time |
    | Full scan (552 agents) | ~45 us | Linear but fast |
    | Pattern match (category filter) | ~12 us | Depends on selectivity |
    | Write (single insert) | ~1 us | Concurrent reads unaffected |

    Compare this to PostgreSQL queries that typically take 1-5ms even with connection
    pooling. For metadata registries, ETS provides a **1000x improvement**.

    ## Table Lifecycle Management

    ETS tables are owned by the process that creates them. If that process crashes,
    the table is destroyed. The platform uses two strategies to handle this:

    1. **Supervisor-owned tables**: A dedicated GenServer creates and owns the table.
       The supervisor restarts it on crash, and `ensure_table/0` repopulates data.

    2. **Heir tables**: Using the `:heir` option, table ownership transfers to another
       process on crash, preserving data across restarts.

    For registries with cheap reload costs (filesystem scanning), strategy 1 is
    simpler and preferred. For registries with expensive initialization, strategy 2
    avoids data loss.

    ## When Not to Use ETS

    ETS is not a database replacement. It lacks transactions, persistence across
    restarts, and distributed replication. Use ETS for:

    - Read-heavy metadata registries
    - Caching layers with known invalidation patterns
    - Counters and rate limiting
    - Lookup tables loaded at startup

    Use PostgreSQL (via Ecto) for data that must survive restarts, requires ACID
    transactions, or needs complex querying beyond key-value patterns.
    """
  end

  defp umbrella_at_scale_content do
    """
    ## Why Umbrella?

    The Prismatic Platform started as a single Phoenix application. As features grew
    -- OSINT tools, due diligence pipelines, authentication, storage adapters,
    telemetry, compliance engines -- the codebase became difficult to navigate and
    test. Converting to an umbrella project provided clear domain boundaries while
    keeping everything in a single repository.

    Today the platform runs **94 applications** in one umbrella, spanning domains
    from cryptographic storage to AI agent orchestration.

    ## Domain Boundary Design

    Each umbrella app owns a specific domain. The naming convention signals the
    domain clearly:

    | Prefix | Domain | Example Apps |
    |--------|--------|-------------|
    | `prismatic_storage_*` | Storage adapters | `prismatic_storage_ecto`, `prismatic_storage_ets` |
    | `prismatic_osint_*` | Intelligence tools | `prismatic_osint_core`, `prismatic_osint_sources` |
    | `prismatic_*_web` | Web interfaces | `prismatic_web`, `prismatic_perimeter_web` |
    | `prismatic_dd*` | Due diligence | `prismatic_dd`, `prismatic_dd_dataroom` |

    The key rule: **apps depend downward, never upward**. Storage apps never depend
    on web apps. Core business logic never depends on presentation. This is enforced
    by the dependency graph in each app's `mix.exs`.

    ## Dependency Management

    With 94 apps, dependency conflicts are a real risk. The platform uses several
    strategies:

    **Shared dependencies in root `mix.exs`**: Common dependencies like `jason`,
    `telemetry`, and `plug` are declared in the root project to ensure version
    consistency.

    **Explicit inter-app dependencies**: Each app declares exactly which sibling
    apps it depends on. This makes the dependency graph explicit and auditable:

    ```elixir
    # apps/prismatic_dd/mix.exs
    defp deps do
      [
        {:prismatic, in_umbrella: true},
        {:prismatic_storage_core, in_umbrella: true},
        {:prismatic_osint_core, in_umbrella: true}
      ]
    end
    ```

    **The DEPS doctrine**: Version constraints are mandatory. No `~> 0.0` or git
    dependencies pointing to unstable branches. Override dependencies require
    written justification in comments.

    ## Cross-App Communication

    Apps communicate through three mechanisms:

    ### 1. Direct Function Calls

    When app A depends on app B, it calls B's public API directly. This is the
    simplest and most common pattern:

    ```elixir
    # From prismatic_dd, calling prismatic_osint_core
    PrismaticOsintCore.search(:czech_ares, %{ico: "12345678"})
    ```

    ### 2. Phoenix PubSub

    For decoupled, event-driven communication, apps publish and subscribe to topics
    without direct dependencies:

    ```elixir
    # Publisher (prismatic_dd)
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "dd:pipeline", {:entity_loaded, entity})

    # Subscriber (prismatic_web) - no dependency on prismatic_dd
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd:pipeline")
    ```

    ### 3. Storage Traits

    The `prismatic_storage_core` app defines behaviour callbacks that storage
    adapters implement. Any app can use storage without knowing which adapter
    is active:

    ```elixir
    PrismaticStorageCore.store(:default, key, value)
    PrismaticStorageCore.fetch(:default, key)
    ```

    ## Compilation and Testing at Scale

    Compiling 94 apps takes time. The platform uses several optimizations:

    - **Incremental compilation**: Only recompile changed apps and their dependents
    - **Parallel compilation**: `mix compile` compiles independent apps in parallel
    - **Targeted testing**: `mix test apps/prismatic_dd` runs only one app's tests
    - **Changed-file testing**: Pre-commit hooks identify changed apps and test only those

    The full test suite (6,330 test files) takes several minutes to run. CI runs the
    full suite; local development uses targeted testing.

    ## Challenges and Solutions

    ### Challenge: Circular Dependencies

    Two apps that depend on each other create a compilation deadlock. The solution is
    to extract the shared interface into a third app. The platform has several
    `-core` apps (`prismatic_osint_core`, `prismatic_storage_core`) that exist
    solely to break cycles.

    ### Challenge: Configuration Sprawl

    With 94 apps, `config/config.exs` could become enormous. Each app owns its own
    configuration namespace, and the root config only sets cross-cutting concerns
    like logger level and PubSub configuration.

    ### Challenge: Knowing Where Code Lives

    New developers struggle to find code in 94 apps. The platform addresses this with
    the RDME doctrine (every app has a README), the Knowledge Index (21,000+ document
    cross-reference), and the `/agents` command that routes questions to the right
    domain expert.

    ## Is Umbrella Right for You?

    Umbrella projects shine when you have clear domain boundaries, a single team
    (or tightly coordinated teams), and shared infrastructure. They struggle when
    apps need independent deployment schedules or when teams cannot coordinate
    releases. For the Prismatic Platform, the umbrella structure has been a net
    positive, enabling code reuse and consistent quality enforcement across all
    94 applications.
    """
  end

  defp liveview_performance_content do
    """
    ## The 250ms Budget

    The Prismatic Platform enforces a strict performance budget: every page must
    load in under 250 milliseconds, with server-side rendering completing in under
    100ms and LiveView mounts finishing in under 150ms. These are not aspirational
    targets -- they are enforced by performance gates in CI.

    Achieving these targets across 30+ LiveView pages requires systematic
    optimization at every layer.

    ## Mount Optimization

    The `mount/3` callback is the most critical performance path. Every millisecond
    spent here delays the initial page render. The key principles:

    **Do the minimum in mount, defer the rest:**

    ```elixir
    def mount(_params, session, socket) do
      socket =
        socket
        |> assign_defaults(session)
        |> assign(:loading, true)
        |> assign(:data, [])

      if connected?(socket) do
        send(self(), :load_data)
      end

      {:ok, socket}
    end

    def handle_info(:load_data, socket) do
      data = fetch_data()
      {:noreply, assign(socket, data: data, loading: false)}
    end
    ```

    This pattern renders a loading skeleton on the initial static render, then
    populates data over the WebSocket. Users see content in two phases but the
    perceived load time drops significantly.

    **Use try/rescue for production resilience:**

    ```elixir
    def mount(params, session, socket) do
      try do
        {:ok, do_mount(params, session, socket)}
      rescue
        e in [Ecto.QueryError, ArgumentError] ->
          Logger.error("Mount failed: \#{Exception.message(e)}")
          {:ok, assign(socket, :error, "Failed to load page")}
      end
    end
    ```

    Never let a mount crash take down the LiveView process. Catch specific
    exceptions and render an error state instead.

    ## ETS Caching for Render Data

    Data that changes infrequently (navigation items, feature flags, configuration)
    should be cached in ETS rather than fetched on every mount:

    ```elixir
    defmodule PrismaticWeb.Cache.NavItems do
      @table :nav_items_cache
      @ttl_ms :timer.minutes(5)

      def get_nav_items do
        case :ets.lookup(@table, :items) do
          [{:items, items, inserted_at}] ->
            if System.monotonic_time(:millisecond) - inserted_at < @ttl_ms do
              items
            else
              refresh_and_return()
            end
          [] ->
            refresh_and_return()
        end
      end
    end
    ```

    This eliminates database queries for data that changes once every few minutes.

    ## Lazy Loading Patterns

    Large datasets should never be loaded all at once. The platform uses three
    lazy loading strategies:

    ### Paginated Loading

    ```elixir
    def handle_event("load-more", _params, socket) do
      page = socket.assigns.page + 1
      new_items = fetch_page(page, socket.assigns.per_page)
      {:noreply, assign(socket, items: socket.assigns.items ++ new_items, page: page)}
    end
    ```

    ### Tab-Based Loading

    Only load data for the active tab. When the user switches tabs, fetch that
    tab's data:

    ```elixir
    def handle_event("switch-tab", %{"tab" => tab}, socket) do
      data = load_tab_data(tab)
      {:noreply, assign(socket, active_tab: tab, tab_data: data)}
    end
    ```

    ### Viewport-Based Loading

    Use a JavaScript hook to detect when elements enter the viewport and trigger
    server-side data loading via `pushEvent`.

    ## WebSocket Optimization

    LiveView communicates over WebSockets. Every `assign/2` call that changes a
    value triggers a diff to be sent to the client. Minimize unnecessary assigns:

    ```elixir
    # Avoid: assigns unchanged data on every tick
    def handle_info(:tick, socket) do
      {:noreply, assign(socket, data: fetch_data(), timestamp: DateTime.utc_now())}
    end

    # Better: only assign if data actually changed
    def handle_info(:tick, socket) do
      new_data = fetch_data()
      if new_data != socket.assigns.data do
        {:noreply, assign(socket, data: new_data, timestamp: DateTime.utc_now())}
      else
        {:noreply, socket}
      end
    end
    ```

    ## Measuring Performance

    The platform uses `:telemetry` to measure mount times and render durations:

    ```elixir
    :telemetry.execute(
      [:prismatic, :liveview, :mount],
      %{duration: duration_ms},
      %{view: __MODULE__, action: :mount}
    )
    ```

    These measurements feed into performance dashboards and CI gates that reject
    deployments exceeding the 250ms budget.

    ## Results

    With these patterns applied consistently, the Prismatic Platform achieves:

    | Metric | Target | Actual |
    |--------|--------|--------|
    | Page load | < 250ms | ~180ms average |
    | Server render | < 100ms | ~65ms average |
    | LiveView mount | < 150ms | ~90ms average |
    | WebSocket reconnect | < 500ms | ~300ms average |
    """
  end

  defp pubsub_at_scale_content do
    """
    ## Event-Driven Architecture in Elixir

    Phoenix PubSub provides a lightweight publish-subscribe mechanism built on top
    of Erlang's distributed process groups. Unlike external message brokers (Kafka,
    RabbitMQ), PubSub is in-process, zero-latency, and requires no infrastructure
    beyond your BEAM node.

    The Prismatic Platform uses PubSub as the backbone for real-time features across
    94 umbrella applications, enabling loose coupling between domains that would
    otherwise require direct dependencies.

    ## Topic Naming Conventions

    Consistent topic naming is critical when dozens of subsystems publish events.
    The platform follows a hierarchical naming scheme:

    ```
    domain:resource:action
    ```

    Examples from production:

    | Topic | Publisher | Purpose |
    |-------|----------|---------|
    | `dd:pipeline` | prismatic_dd | DD pipeline stage transitions |
    | `dd:entity:updated` | prismatic_dd | Entity data changes |
    | `system_events` | prismatic_telemetry | Platform-wide system events |
    | `error_patterns` | prismatic_quality_intelligence | Error pattern detection |
    | `osint:run:{id}` | prismatic_osint_core | Individual OSINT tool execution |

    The `{id}` suffix pattern creates **scoped topics** for individual operations.
    When a user runs an OSINT tool, a unique topic is created for that execution.
    Only the requesting LiveView subscribes, preventing broadcast storms.

    ## Subscriber Patterns

    ### LiveView Subscribers

    The most common subscriber is a LiveView process that updates its UI in
    real-time:

    ```elixir
    def mount(_params, _session, socket) do
      if connected?(socket) do
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd:pipeline")
      end
      {:ok, assign(socket, events: [])}
    end

    def handle_info({:pipeline_event, event}, socket) do
      events = [event | socket.assigns.events] |> Enum.take(50)
      {:noreply, assign(socket, events: events)}
    end
    ```

    The `Enum.take(50)` is important: without bounding the event list, a busy
    pipeline could accumulate thousands of events in the LiveView's memory.

    ### GenServer Subscribers

    Background processes subscribe to events for aggregation, logging, or
    triggering side effects:

    ```elixir
    def init(state) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "error_patterns")
      {:ok, state}
    end

    def handle_info({:pattern_detected, pattern}, state) do
      state = update_statistics(state, pattern)
      maybe_trigger_alert(pattern)
      {:noreply, state}
    end
    ```

    ## Publishing Patterns

    ### Structured Events

    All PubSub messages use tagged tuples for pattern matching:

    ```elixir
    # Good: structured, matchable
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "dd:pipeline",
      {:stage_completed, %{stage: :fetch, group: "ares", count: 42}}
    )

    # Avoid: unstructured maps are harder to match
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "dd:pipeline",
      %{type: "stage_completed", stage: "fetch"}
    )
    ```

    ### Broadcast vs Direct Send

    PubSub broadcasts to all subscribers. For one-to-one communication, use
    `Phoenix.PubSub.direct_child_spec/1` or simply `send/2` if you have the PID:

    ```elixir
    # Broadcast: all subscribers receive the message
    Phoenix.PubSub.broadcast(pubsub, topic, message)

    # Local broadcast: only subscribers on this node
    Phoenix.PubSub.local_broadcast(pubsub, topic, message)
    ```

    `local_broadcast/3` is useful when events are node-specific (like LiveView
    updates) and should not cross cluster boundaries.

    ## Backpressure Handling

    PubSub has no built-in backpressure. If a publisher sends faster than
    subscribers can process, subscriber mailboxes grow unbounded. The platform
    handles this at three levels:

    ### 1. Publisher Rate Limiting

    ```elixir
    defmodule PrismaticDD.Pipeline.Broadcaster do
      use GenServer

      def broadcast_batch(events) do
        GenServer.cast(__MODULE__, {:broadcast_batch, events})
      end

      def handle_cast({:broadcast_batch, events}, state) do
        events
        |> Enum.chunk_every(10)
        |> Enum.each(fn chunk ->
          Phoenix.PubSub.broadcast(Prismatic.PubSub, "dd:pipeline", {:batch, chunk})
          Process.sleep(10)
        end)
        {:noreply, state}
      end
    end
    ```

    ### 2. Subscriber Debouncing

    LiveView subscribers debounce rapid updates to avoid excessive re-renders:

    ```elixir
    def handle_info({:entity_updated, _entity}, socket) do
      if socket.assigns[:debounce_timer] do
        Process.cancel_timer(socket.assigns.debounce_timer)
      end
      timer = Process.send_after(self(), :flush_updates, 100)
      {:noreply, assign(socket, debounce_timer: timer)}
    end
    ```

    ### 3. Mailbox Monitoring

    A dedicated process monitors subscriber mailbox sizes and logs warnings
    when they exceed thresholds, enabling proactive intervention before
    memory pressure becomes critical.

    ## Testing PubSub

    Testing PubSub interactions requires subscribing in the test process:

    ```elixir
    test "pipeline broadcasts stage completion" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd:pipeline")

      PrismaticDD.Pipeline.run_stage(:fetch, "ares")

      assert_receive {:stage_completed, %{stage: :fetch, group: "ares"}}, 5000
    end
    ```

    The `assert_receive` macro with a timeout ensures tests do not hang if the
    event is never published.
    """
  end

  defp property_testing_content do
    """
    ## The Limits of Example-Based Tests

    Traditional unit tests verify behavior for specific inputs: "given input X,
    expect output Y." This works well for known edge cases but leaves vast regions
    of the input space unexplored. Property-based testing inverts the approach:
    define **properties** that must hold for all valid inputs, then let the
    framework generate hundreds of random inputs to verify them.

    The Prismatic Platform's TACH doctrine mandates property-based tests for all
    pure, stateless modules -- validators, parsers, encoders, and type constructors.

    ## ExUnitProperties Basics

    Elixir's property testing library is `ExUnitProperties`, backed by `StreamData`
    for data generation:

    ```elixir
    defmodule PrismaticDD.Scoring.ValidatorPropertyTest do
      use ExUnit.Case, async: true
      use ExUnitProperties

      property "confidence scores are always between 0.0 and 1.0" do
        check all score <- float(min: 0.0, max: 1.0),
                  label <- string(:alphanumeric, min_length: 1) do
          result = Validator.validate_confidence(%{score: score, label: label})
          assert {:ok, validated} = result
          assert validated.score >= 0.0
          assert validated.score <= 1.0
        end
      end
    end
    ```

    The `check all` macro generates random values matching the generators and
    runs the block for each combination. By default, it runs 100 iterations,
    configurable via `max_runs`.

    ## Writing Good Generators

    StreamData provides primitive generators that compose into complex structures:

    ```elixir
    # Primitive generators
    integer()                    # any integer
    float(min: 0.0, max: 1.0)  # bounded float
    string(:alphanumeric)        # alphanumeric string
    binary()                     # random binary data

    # Composite generators
    list_of(integer())           # list of integers
    map_of(atom(:alphanumeric), string(:utf8))  # map with atom keys

    # Custom generators for domain types
    def entity_generator do
      gen all name <- string(:alphanumeric, min_length: 1, max_length: 100),
              type <- member_of([:person, :company, :domain, :address]),
              confidence <- float(min: 0.0, max: 1.0) do
        %{name: name, type: type, confidence: confidence}
      end
    end
    ```

    The `gen all` macro (from StreamData) creates a generator that produces
    maps matching your domain model. These generators are reusable across tests.

    ## Properties Worth Testing

    ### Roundtrip Properties

    Encoding followed by decoding should return the original value:

    ```elixir
    property "JSON roundtrip preserves data" do
      check all data <- map_of(string(:alphanumeric), string(:utf8)) do
        assert data == data |> Jason.encode!() |> Jason.decode!()
      end
    end
    ```

    ### Idempotency Properties

    Applying an operation twice should produce the same result as applying it once:

    ```elixir
    property "normalizing a slug is idempotent" do
      check all input <- string(:alphanumeric, min_length: 1) do
        once = Slug.normalize(input)
        twice = Slug.normalize(once)
        assert once == twice
      end
    end
    ```

    ### Invariant Properties

    Certain conditions must always hold regardless of input:

    ```elixir
    property "validated entities always have a non-empty name" do
      check all entity <- entity_generator() do
        case Validator.validate(entity) do
          {:ok, validated} -> assert String.length(validated.name) > 0
          {:error, _} -> :ok
        end
      end
    end
    ```

    ## Shrinking: Finding Minimal Failing Cases

    When a property test fails, StreamData automatically **shrinks** the failing
    input to the smallest value that still triggers the failure. This makes
    debugging dramatically easier.

    For example, if a parser fails on a 200-character string, shrinking might
    reduce it to a 3-character string that exposes the same bug. Custom generators
    inherit shrinking behavior from their component generators.

    ## TACH Doctrine Integration

    The TACH doctrine classifies modules by their testing requirements:

    | Module Type | Required Tests | Example |
    |-------------|---------------|---------|
    | Pure/stateless | Property tests (ExUnitProperties) | Validators, parsers, encoders |
    | Stateful (GenServer) | Unit tests + state transition tests | Registries, caches |
    | LiveView/Controller | Unit + E2E (Wallaby) | Page components |
    | Cross-app | Integration tests (@tag :integration) | Pipeline coordinators |

    Pure modules are identified by having no side effects: no database calls, no
    PubSub broadcasts, no file I/O. These are the best candidates for property
    testing because they are deterministic and fast.

    ## Performance Considerations

    Property tests run 100 iterations by default. For computationally expensive
    properties, reduce iterations:

    ```elixir
    property "expensive validation holds", max_runs: 25 do
      check all input <- complex_generator() do
        assert expensive_validation(input)
      end
    end
    ```

    For CI, the platform runs property tests with `max_runs: 200` to increase
    confidence. Local development uses the default 100 for faster feedback.

    ## Real Impact

    Property-based testing has caught bugs in the Prismatic Platform that
    example-based tests missed entirely: Unicode normalization edge cases in
    slug generation, floating-point precision issues in confidence score
    aggregation, and off-by-one errors in pagination boundary calculations.
    These bugs would have reached production without property testing.
    """
  end

  defp type_safe_apis_content do
    """
    ## Dynamic Typing Is Not Enough

    Elixir is dynamically typed, which gives it flexibility and rapid development
    speed. But for a platform with 94 apps and thousands of inter-module function
    calls, dynamic typing creates a problem: errors surface at runtime instead of
    compile time. A misspelled map key or a function returning an unexpected type
    can propagate silently until it crashes in production.

    The Prismatic Platform addresses this through a comprehensive type system
    built on `@type`, `@spec`, and Dialyzer analysis.

    ## The Type Architecture

    The platform defines domain-specific type modules that centralize type
    definitions:

    ```elixir
    defmodule PrismaticWeb.Types.ApiResponseTypes do
      @moduledoc "Comprehensive type definitions for API responses."

      @type api_response :: %{
        status: :ok | :error,
        data: term(),
        meta: response_meta(),
        version: String.t()
      }

      @type response_meta :: %{
        request_id: String.t(),
        timestamp: DateTime.t(),
        duration_ms: non_neg_integer()
      }

      @type paginated_response :: %{
        status: :ok,
        data: [term()],
        meta: response_meta(),
        pagination: pagination()
      }

      @type pagination :: %{
        page: pos_integer(),
        per_page: pos_integer(),
        total_pages: pos_integer(),
        total_count: non_neg_integer()
      }
    end
    ```

    By centralizing types, all modules that produce or consume API responses
    reference the same definitions. Changes to the type structure are caught
    by Dialyzer across the entire codebase.

    ## @spec for Every Public Function

    The DOCS doctrine requires `@spec` on every public function. Specs serve
    two purposes: documentation for developers and contracts for Dialyzer:

    ```elixir
    @spec create_entity(map()) :: {:ok, Entity.t()} | {:error, Ecto.Changeset.t()}
    def create_entity(attrs) do
      %Entity{}
      |> Entity.changeset(attrs)
      |> Repo.insert()
    end

    @spec list_entities(keyword()) :: [Entity.t()]
    def list_entities(opts \\\\ []) do
      limit = Keyword.get(opts, :limit, 100)
      Entity
      |> limit(^limit)
      |> Repo.all()
    end
    ```

    When a caller passes incorrect types or ignores an error tuple, Dialyzer
    flags the issue at compile time.

    ## Type Constructors and Validation

    Raw maps are error-prone because any key can be added or omitted. The
    platform uses constructor functions that validate structure:

    ```elixir
    defmodule PrismaticDD.Types.Finding do
      @type t :: %__MODULE__{
        id: String.t(),
        severity: :critical | :high | :medium | :low,
        description: String.t(),
        evidence: [String.t()],
        confidence: float()
      }

      @enforce_keys [:id, :severity, :description]
      defstruct [:id, :severity, :description, evidence: [], confidence: 0.0]

      @spec new(map()) :: {:ok, t()} | {:error, String.t()}
      def new(attrs) when is_map(attrs) do
        with {:ok, id} <- validate_id(attrs),
             {:ok, severity} <- validate_severity(attrs),
             {:ok, description} <- validate_description(attrs) do
          {:ok, %__MODULE__{
            id: id,
            severity: severity,
            description: description,
            evidence: Map.get(attrs, :evidence, []),
            confidence: Map.get(attrs, :confidence, 0.0)
          }}
        end
      end
    end
    ```

    The `@enforce_keys` attribute ensures that struct creation without required
    fields raises a compile-time error. The `new/1` constructor adds runtime
    validation for data coming from external sources.

    ## Dialyzer Integration

    Dialyzer performs **success typing** analysis: it infers types from code
    and checks them against `@spec` annotations. The platform runs Dialyzer
    in CI with zero tolerance for warnings:

    ```bash
    mix dialyzer --format github
    ```

    Common Dialyzer catches in the platform:

    - Functions that claim to return `{:ok, t()}` but have code paths returning
      `nil`
    - Pattern matches that can never succeed based on the input type
    - Callback implementations that do not match the behaviour's spec

    ## Avoiding Common Pitfalls

    ### The `any()` Escape Hatch

    Using `@spec foo(any()) :: any()` defeats the purpose of type checking.
    The platform's DOCS doctrine treats `any()` in specs as a code smell that
    requires justification.

    ### Opaque Types

    For types that should not be pattern-matched externally, use `@opaque`:

    ```elixir
    @opaque t :: %__MODULE__{internal: map()}
    ```

    This tells Dialyzer to flag any code outside the module that inspects the
    struct's internal structure.

    ### Union Types for Error Handling

    Explicit error types make error handling exhaustive:

    ```elixir
    @type create_error ::
      :duplicate_slug
      | :invalid_category
      | {:validation_failed, [String.t()]}

    @spec create(map()) :: {:ok, t()} | {:error, create_error()}
    ```

    Callers can then pattern match on specific error variants rather than
    catching a generic `{:error, term()}`.

    ## The Type Safety Pyramid

    The platform's type safety operates at three levels:

    | Level | Mechanism | When Checked |
    |-------|-----------|-------------|
    | **Compile-time** | @enforce_keys, Dialyzer | `mix compile` / `mix dialyzer` |
    | **Startup-time** | Constructor validation, ETS loading | Application boot |
    | **Runtime** | Boundary validation, changeset checks | Request handling |

    Internal functions trust their callers (validated at compile time). Boundary
    functions (HTTP handlers, PubSub receivers) validate all input. This layered
    approach provides strong safety guarantees without the overhead of validating
    every function call.

    ## Results

    Since stabilizing the type system, the Prismatic Platform has seen a
    measurable reduction in runtime type errors. Dialyzer catches an average
    of 3-5 type mismatches per week during development that would have otherwise
    reached production. The investment in comprehensive `@spec` annotations
    pays for itself through faster debugging and more confident refactoring.
    """
  end
end
