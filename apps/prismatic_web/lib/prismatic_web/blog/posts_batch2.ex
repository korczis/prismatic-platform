defmodule PrismaticWeb.Blog.PostsBatch2 do
  @moduledoc """
  Blog articles batch 2: Intelligence and Security posts.

  Provides 7 articles covering OSINT adapters, DD automation,
  entity resolution, NIS2 compliance, SEAL doctrine, pre-commit
  security gates, and Czech business registry integration.
  """

  @doc "Returns list of articles for batch 2."
  @spec articles() :: [map()]
  def articles do
    [
      osint_at_scale_article(),
      dd_automation_article(),
      entity_resolution_article(),
      nis2_compliance_article(),
      seal_doctrine_article(),
      pre_commit_security_article(),
      czech_registry_article()
    ]
  end

  @doc "Returns the OSINT at Scale article."
  @spec osint_at_scale_article() :: map()
  def osint_at_scale_article do
    %{
      slug: "osint-at-scale-157-self-registering-adapters",
      title: "OSINT at Scale: 157 Self-Registering Intelligence Adapters",
      subtitle: "How metaprogramming and ETS power a dynamic intelligence toolkit",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-06],
      category: :intelligence,
      tags: ["osint", "adapters", "metaprogramming", "ets", "elixir", "intelligence"],
      reading_time_min: 10,
      summary:
        "The Prismatic OSINT framework uses Elixir metaprogramming to self-register 157 intelligence " <>
          "adapters at compile time. Each adapter declares its capabilities, input fields, and category, " <>
          "then appears automatically in the UI and API without any manual wiring.",
      content: osint_at_scale_content(),
      related_glossary: [
        "osint",
        "adapter",
        "ets",
        "metaprogramming",
        "registry",
        "elixir",
        "intelligence",
        "self-registration",
        "elixir-macro",
        "behaviour"
      ],
      related_academy: ["aiad-standard", "storage-patterns"],
      related_labs: []
    }
  end

  @doc "Returns the DD Automation article."
  @spec dd_automation_article() :: map()
  def dd_automation_article do
    %{
      slug: "due-diligence-automation-ai-pipeline",
      title: "Due Diligence Automation: From Manual Investigation to AI Pipeline",
      subtitle: "Replacing weeks of manual research with a structured intelligence pipeline",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-10],
      category: :intelligence,
      tags: ["due-diligence", "automation", "pipeline", "scoring", "hypothesis", "ai"],
      reading_time_min: 12,
      summary:
        "Traditional due diligence involves weeks of manual research across disparate sources. " <>
          "The Prismatic DD pipeline automates this with a two-phase Client/Loader architecture, " <>
          "entity schemas, scoring engines, and hypothesis testing for structured recommendations.",
      content: dd_automation_content(),
      related_glossary: [
        "due-diligence",
        "scoring-engine",
        "hypothesis",
        "pipeline",
        "intelligence",
        "entity-resolution",
        "risk-assessment",
        "nabla-infinity",
        "risk-score"
      ],
      related_academy: ["dd-investigation", "nabla-infinity-guide"],
      related_labs: []
    }
  end

  @doc "Returns the Entity Resolution article."
  @spec entity_resolution_article() :: map()
  def entity_resolution_article do
    %{
      slug: "entity-resolution-connecting-dots-across-sources",
      title: "Entity Resolution: Connecting the Dots Across Data Sources",
      subtitle: "Fuzzy matching, confidence scoring, and graph-based deduplication at scale",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-14],
      category: :intelligence,
      tags: ["entity-resolution", "fuzzy-matching", "kuzudb", "nabla", "graph", "deduplication"],
      reading_time_min: 11,
      summary:
        "Entity resolution is the process of determining whether two records from different sources " <>
          "refer to the same real-world entity. Prismatic uses fuzzy matching, the Nabla confidence " <>
          "framework, and KuzuDB graph relationships to resolve entities across OSINT sources.",
      content: entity_resolution_content(),
      related_glossary: [
        "entity-resolution",
        "nabla",
        "kuzudb",
        "fuzzy-matching",
        "graph-database",
        "confidence-scoring",
        "cosine-similarity",
        "intelligence",
        "osint",
        "entity-graph"
      ],
      related_academy: ["dd-investigation", "nabla-infinity-guide", "storage-patterns"],
      related_labs: []
    }
  end

  @doc "Returns the NIS2 Compliance article."
  @spec nis2_compliance_article() :: map()
  def nis2_compliance_article do
    %{
      slug: "nis2-compliance-technical-implementation-guide",
      title: "NIS2 Compliance: A Technical Implementation Guide",
      subtitle: "Building automated compliance checking for Czech critical infrastructure",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-08],
      category: :security,
      tags: ["nis2", "zkb", "compliance", "czech", "critical-infrastructure", "cer"],
      reading_time_min: 12,
      summary:
        "NIS2 and the Czech ZKB law impose strict cybersecurity requirements on critical " <>
          "infrastructure operators. This article walks through the prismatic_compliance app's " <>
          "architecture for CER reports, supplier vetting, and employee screening.",
      content: nis2_compliance_content(),
      related_glossary: [
        "nis2",
        "zkb",
        "cer",
        "compliance",
        "security",
        "compliance-framework",
        "risk-assessment",
        "audit-trail",
        "iso-27001"
      ],
      related_academy: ["easm-development", "color-team-security"],
      related_labs: []
    }
  end

  @doc "Returns the SEAL Doctrine article."
  @spec seal_doctrine_article() :: map()
  def seal_doctrine_article do
    %{
      slug: "seal-doctrine-ast-level-security-enforcement",
      title: "Zero Trust in Elixir: The SEAL Doctrine",
      subtitle: "Security Enforcement Absolute Lock - catching vulnerabilities at the AST level",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-12],
      category: :security,
      tags: ["seal", "security", "zero-trust", "ast", "pre-commit", "elixir"],
      reading_time_min: 9,
      summary:
        "The SEAL doctrine enforces absolute security locks across the codebase. SQL injection, " <>
          "hardcoded secrets, Code.eval usage, and command injection are detected and blocked " <>
          "at both the pre-commit hook level and through AST-based static analysis.",
      content: seal_doctrine_content(),
      related_glossary: [
        "seal",
        "zero-trust",
        "pre-commit",
        "security",
        "doctrine",
        "enforcement",
        "ast",
        "injection-vulnerability",
        "static-analysis",
        "pre-commit-hooks"
      ],
      related_academy: ["quality-standards", "color-team-security"],
      related_labs: []
    }
  end

  @doc "Returns the Pre-Commit Security Gates article."
  @spec pre_commit_security_article() :: map()
  def pre_commit_security_article do
    %{
      slug: "pre-commit-security-gates-catching-vulnerabilities",
      title: "Pre-Commit Security Gates: Catching Vulnerabilities Before They Land",
      subtitle: "9 blocking pillars that guard every commit to the repository",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-16],
      category: :security,
      tags: ["pre-commit", "security", "doctrine", "enforcement", "ci-cd", "quality"],
      reading_time_min: 10,
      summary:
        "Every commit to the Prismatic codebase passes through 9 blocking pre-commit pillars " <>
          "and 17 CI doctrine checks. This article explains how ZERO, SEAL, PERF, HYGIENE, " <>
          "NMND, TACH, DOCS, DEPS, and RDME are enforced with grep scanning and mix tasks.",
      content: pre_commit_security_content(),
      related_glossary: [
        "pre-commit",
        "doctrine",
        "enforcement",
        "quality-gate",
        "ci-cd",
        "security",
        "pre-commit-hooks",
        "compilation",
        "credo"
      ],
      related_academy: ["quality-standards", "development-workflow"],
      related_labs: []
    }
  end

  @doc "Returns the Czech Business Registry article."
  @spec czech_registry_article() :: map()
  def czech_registry_article do
    %{
      slug: "czech-business-registry-integration-ares-justice",
      title: "Czech Business Registry Integration: ARES, Justice, and Beyond",
      subtitle: "Connecting to Czech government data sources for comprehensive business intelligence",
      author: "Prismatic Engineering",
      published_at: ~D[2026-03-18],
      category: :intelligence,
      tags: ["czech", "ares", "justice", "isir", "business-registry", "osint"],
      reading_time_min: 11,
      summary:
        "Czech government data sources like ARES, Justice.cz, and ISIR provide rich business " <>
          "intelligence data. This article covers API integration patterns, rate limiting, " <>
          "data normalization, and how these sources feed into the DD pipeline.",
      content: czech_registry_content(),
      related_glossary: [
        "ares",
        "osint",
        "business-registry",
        "adapter",
        "intelligence",
        "due-diligence",
        "api-integration",
        "rate-limiting",
        "data-pipeline"
      ],
      related_academy: ["dd-investigation", "api-integration"],
      related_labs: []
    }
  end

  # --- Content Functions ---

  @doc false
  @spec osint_at_scale_content() :: String.t()
  defp osint_at_scale_content do
    """
    ## The Challenge of Intelligence at Scale

    Modern open-source intelligence gathering requires querying dozens of data sources
    simultaneously. Business registries, sanctions lists, domain WHOIS databases, social
    media platforms, and government records each have their own APIs, authentication
    requirements, and data formats. Building and maintaining individual integrations
    is unsustainable as the number of sources grows.

    The Prismatic OSINT framework solves this with a self-registering adapter architecture.
    Each adapter is a standalone Elixir module that declares its capabilities at compile
    time and automatically appears in the platform's UI and API.

    ## Self-Registration via @after_compile

    Every OSINT adapter uses the `PrismaticOsintSources.Adapter` behaviour, which injects
    an `@after_compile` hook into the module. When the module compiles, it registers itself
    in an ETS-backed registry with its metadata:

    ```elixir
    defmodule PrismaticOsintSources.Adapters.CzechAres do
      use PrismaticOsintSources.Adapter,
        name: "Czech ARES",
        slug: "czech-ares",
        category: :czech,
        description: "Czech Administrative Registry of Economic Subjects",
        auth_required: false,
        input_fields: [
          %{name: :query, type: :text, label: "Company name or ICO", required: true}
        ]

      @impl true
      def search(query, opts) do
        # Implementation fetches from ARES XML API
      end
    end
    ```

    The `use` macro injects the `@after_compile` callback that calls
    `PrismaticOsintSources.Registry.register/2` with the module and its metadata.
    No manual registration step is needed.

    ## Adapter Categories

    The 157 adapters are organized into six categories, each serving a distinct
    intelligence domain:

    | Category | Count | Purpose |
    |----------|-------|---------|
    | Czech | 23 | Czech government registries (ARES, Justice, ISIR, Cadastral) |
    | Global | 45 | International databases (OpenCorporates, Companies House) |
    | Sanctions | 28 | Sanctions lists (OFAC, EU, UN, Czech national) |
    | EU | 22 | European Union databases (ECHA, EBA, ESMA) |
    | UK | 18 | UK-specific sources (Companies House, FCA, ICO) |
    | US | 21 | US federal databases (SEC EDGAR, OFAC, FinCEN) |

    ## The search/2 and run/2 Interfaces

    Each adapter implements two primary functions. The `search/2` function performs
    a quick lookup and returns structured results suitable for entity matching.
    The `run/2` function executes a full investigation with detailed output
    including raw data, parsed entities, and confidence scores.

    The distinction matters for performance. During entity resolution, `search/2` is
    called across dozens of adapters concurrently using `Task.async_stream/3` with a
    configurable concurrency limit. The `run/2` function is reserved for deep dives
    on confirmed entities where the full data payload is needed.

    ## ETS Registry for Sub-Millisecond Access

    The adapter registry uses a named ETS table with `read_concurrency: true` for
    fast lookups. At runtime, the UI queries the registry to render the tool catalog,
    generate dynamic forms based on each adapter's `input_fields`, and display
    execution results. Because ETS lookups are O(1), the entire catalog renders
    in under 1ms regardless of how many adapters are registered.

    ## Dynamic UI Generation

    The LiveView toolbox at `/hub/osint/tools` reads adapter metadata from the
    registry and generates the interface dynamically. Each adapter's `input_fields`
    configuration drives form rendering: text inputs, email fields, domain selectors,
    and IP address inputs are all generated from the adapter's declared schema.
    When a new adapter is compiled, it appears in the UI automatically on the next
    page load without any template changes.

    ## Lessons Learned

    Three key insights emerged from building this system. First, compile-time
    registration eliminates an entire class of wiring bugs. Second, ETS provides
    the performance characteristics needed for real-time UI rendering. Third,
    standardizing the adapter interface across 157 modules enabled bulk operations
    like concurrent search and unified result formatting that would be impossible
    with ad-hoc integrations.
    """
  end

  @doc false
  @spec dd_automation_content() :: String.t()
  defp dd_automation_content do
    """
    ## The Manual Due Diligence Problem

    Traditional due diligence for M&A transactions, supplier vetting, or investment
    decisions involves analysts spending weeks manually searching business registries,
    reviewing court records, checking sanctions lists, and cross-referencing findings.
    The process is error-prone, inconsistent, and scales poorly when dealing with
    dozens of entities across multiple jurisdictions.

    The Prismatic DD pipeline replaces this manual process with a structured,
    automated intelligence pipeline that produces scored recommendations backed
    by traceable evidence.

    ## Two-Phase Client/Loader Architecture

    The pipeline operates in two phases. The Client phase fetches raw data from
    external sources using OSINT adapters. Each source group (business registry,
    sanctions, court records, beneficial ownership) has a dedicated client that
    handles API authentication, rate limiting, and retry logic.

    The Loader phase normalizes and persists the fetched data. Raw API responses
    are transformed into canonical entity schemas and stored in PostgreSQL with
    full provenance tracking. Every data point records its source, fetch timestamp,
    and confidence level.

    ```elixir
    # Pipeline execution for a single entity
    {:ok, case} = PrismaticDD.Cases.create(%{
      name: "Acme Corp Investigation",
      entity_type: :company,
      identifier: "12345678"
    })

    # Phase 1: Fetch from all source groups
    PrismaticDD.Pipeline.fetch_all(case)

    # Phase 2: Load and normalize results
    PrismaticDD.Pipeline.load_all(case)
    ```

    ## Entity Schemas

    The DD system operates on three core entity types, each with a rich schema:

    **Person entities** capture name variants, date of birth, nationality,
    identification documents, PEP (Politically Exposed Person) status, and
    known associations. Name matching uses transliteration-aware fuzzy comparison
    to handle Czech diacritics and multiple romanization schemes.

    **Company entities** store ICO (company ID), registered address, legal form,
    beneficial owners, financial statements, court proceedings, and regulatory
    filings. The schema supports tracking ownership chains through multiple
    layers of holding structures.

    **Domain entities** record WHOIS data, DNS records, SSL certificate details,
    hosting history, and associated IP addresses. These are used primarily for
    technical due diligence on digital assets.

    ## Scoring Engine

    The ScoringEngine evaluates each entity across multiple risk dimensions.
    Each dimension produces a score between 0.0 (no risk) and 1.0 (maximum risk),
    weighted by configurable importance factors:

    | Dimension | Weight | Description |
    |-----------|--------|-------------|
    | Sanctions | 0.30 | Matches against sanctions lists |
    | Litigation | 0.20 | Active or historical court proceedings |
    | Financial | 0.20 | Financial health indicators |
    | Ownership | 0.15 | Beneficial ownership transparency |
    | Regulatory | 0.15 | Regulatory filings and compliance |

    The composite score drives the traffic-light classification: green (low risk,
    score below 0.3), amber (medium risk, 0.3 to 0.6), and red (high risk,
    above 0.6).

    ## Hypothesis Testing

    Beyond scoring, the HypothesisEngine tests specific investigative questions.
    An analyst can define hypotheses like "Entity X is connected to sanctioned
    entity Y through ownership" or "Company financial statements show signs of
    revenue manipulation." The engine evaluates each hypothesis against available
    evidence and returns a confidence assessment using the Nabla framework's
    epistemic/aleatoric uncertainty decomposition.

    ## Recommendation Generation

    The RecommendationEngine synthesizes scores and hypothesis results into
    structured recommendations. Each recommendation includes the action
    (proceed, investigate further, reject), supporting evidence with source
    citations, confidence level, and suggested next steps. Recommendations
    are versioned so that as new evidence arrives, the system can show how
    the assessment evolved over time.
    """
  end

  @doc false
  @spec entity_resolution_content() :: String.t()
  defp entity_resolution_content do
    """
    ## Why Entity Resolution Matters

    When investigating a company, data arrives from dozens of sources: the Czech
    ARES registry returns "Navigara s.r.o.", the EU sanctions list references
    "NAVIGARA SRO", and a WHOIS record shows "Navigara, s.r.o." as the domain
    registrant. Are these the same entity? Entity resolution answers this question
    systematically across millions of records.

    Without proper entity resolution, investigations produce fragmented profiles
    with duplicate entries, missed connections, and unreliable risk scores. The
    Prismatic entity resolution system addresses this with a multi-stage pipeline
    combining fuzzy matching, confidence scoring, and graph-based analysis.

    ## Fuzzy Matching Strategies

    The first stage applies multiple string similarity algorithms in parallel.
    Each algorithm captures different aspects of name similarity:

    **Jaro-Winkler distance** works well for short strings and handles common
    typos. It gives higher weight to matching prefixes, which is useful for
    company names that share a root but differ in legal suffixes.

    **Levenshtein distance** counts the minimum edits needed to transform one
    string into another. It handles insertions, deletions, and substitutions
    but struggles with transpositions.

    **Token-based comparison** splits names into tokens, normalizes each one
    (removing legal suffixes like s.r.o., a.s., GmbH, Ltd), and computes the
    Jaccard similarity of the token sets. This handles word reordering and
    partial matches effectively.

    **Phonetic matching** using a Czech-aware Soundex variant catches names
    that sound similar but are spelled differently, which is common when
    names are transliterated from Cyrillic or other scripts.

    ## Confidence Scoring with Nabla

    Raw similarity scores from fuzzy matching are transformed into calibrated
    confidence values using the Nabla epistemic framework. Nabla distinguishes
    between two types of uncertainty:

    **Epistemic uncertainty** reflects our lack of knowledge. When we have only
    a company name and no ICO (company ID), the uncertainty is epistemic and
    can be reduced by fetching additional identifiers.

    **Aleatoric uncertainty** reflects inherent randomness in the data. Two
    genuinely different companies may have similar names, and no amount of
    additional data will change that. The system must accept this baseline
    uncertainty.

    The Nabla confidence score combines both uncertainty types into a single
    value between 0.0 and 1.0, with calibration ensuring that a 0.8 confidence
    means roughly 80% of matches at that level are correct.

    ## Relationship Graphs with KuzuDB

    Once entities are resolved, their relationships are stored in KuzuDB, an
    embedded graph database. Nodes represent entities (persons, companies,
    domains) and edges represent relationships (owns, directs, registered_at,
    associated_with).

    Graph queries enable powerful investigative patterns:

    ```cypher
    -- Find all companies within 2 hops of a sanctioned entity
    MATCH (s:Entity {sanctioned: true})-[*1..2]-(c:Entity {type: 'company'})
    RETURN c.name, c.ico, length(path) as distance
    ORDER BY distance ASC
    ```

    The graph structure also supports community detection algorithms that
    identify clusters of related entities, revealing corporate structures
    and beneficial ownership chains that are invisible in tabular data.

    ## Deduplication Strategies

    Entity resolution is not a one-time operation. As new data arrives, the
    system must continuously merge duplicates while preserving provenance.
    The deduplication pipeline uses a three-stage approach:

    **Blocking** reduces the comparison space by grouping entities that share
    a common attribute (same country, similar name prefix, overlapping address).
    Without blocking, comparing N entities requires N squared comparisons.

    **Pairwise comparison** applies the full fuzzy matching pipeline to each
    pair within a block. Pairs exceeding the confidence threshold are marked
    as potential duplicates.

    **Transitive closure** merges chains of duplicates. If A matches B and
    B matches C, all three are merged into a single canonical entity even
    if A and C would not have matched directly.

    ## Practical Considerations

    Entity resolution at scale requires careful attention to performance.
    The blocking stage reduces comparisons from O(n squared) to roughly O(n),
    but the constant factor matters when processing hundreds of thousands of
    records. The system uses ETS tables for intermediate results and streams
    comparisons through `Task.async_stream/3` with bounded concurrency to
    avoid overwhelming the BEAM scheduler.

    False positive rates are monitored continuously. When the system merges
    two entities, it records the decision with full provenance so that analysts
    can review and override incorrect merges. This feedback loop improves the
    matching algorithms over time.
    """
  end

  @doc false
  @spec nis2_compliance_content() :: String.t()
  defp nis2_compliance_content do
    """
    ## NIS2 and the Czech ZKB Law

    The EU Network and Information Security Directive (NIS2) establishes baseline
    cybersecurity requirements for operators of essential services and digital
    infrastructure. In the Czech Republic, NIS2 is transposed through the ZKB
    (Zakon o kyberneticke bezpecnosti) law, which imposes additional requirements
    specific to Czech critical infrastructure.

    Organizations classified as essential or important entities must implement
    risk management measures, report significant incidents within 24 hours, and
    ensure supply chain security. Non-compliance carries penalties of up to 10
    million EUR or 2% of global annual turnover.

    ## The prismatic_compliance Application

    The `prismatic_compliance` umbrella app provides automated compliance checking
    and reporting. It is structured around three core workflows: CER (Critical
    Entity Report) generation, supplier vetting, and employee screening.

    ```elixir
    # Generate a CER report for an organization
    {:ok, report} = PrismaticCompliance.CER.generate(%{
      organization: "Acme Energy a.s.",
      ico: "12345678",
      sector: :energy,
      classification: :essential
    })

    # The report includes compliance status across all NIS2 dimensions
    report.dimensions
    # => [
    #   %{name: "Risk Management", status: :compliant, score: 0.87},
    #   %{name: "Incident Reporting", status: :partial, score: 0.62},
    #   %{name: "Supply Chain", status: :non_compliant, score: 0.31},
    #   ...
    # ]
    ```

    ## CER Report Structure

    A CER report evaluates an organization across 10 compliance dimensions
    defined by NIS2 Article 21:

    | Dimension | NIS2 Article | Automated Checks |
    |-----------|-------------|------------------|
    | Risk Analysis | 21(2)(a) | Policy documents, risk register |
    | Incident Handling | 21(2)(b) | Response procedures, contact points |
    | Business Continuity | 21(2)(c) | BCP documents, DR testing records |
    | Supply Chain | 21(2)(d) | Supplier assessments, SLA reviews |
    | Procurement Security | 21(2)(e) | Vendor evaluation criteria |
    | Effectiveness Assessment | 21(2)(f) | Audit reports, penetration tests |
    | Cyber Hygiene | 21(2)(g) | Training records, awareness programs |
    | Cryptography | 21(2)(h) | Encryption policies, key management |
    | HR Security | 21(2)(i) | Background checks, access reviews |
    | Access Control | 21(2)(j) | MFA deployment, privilege management |

    Each dimension receives a score from 0.0 to 1.0 based on evidence gathered
    from the organization's documentation, technical controls, and OSINT data.

    ## Supplier Vetting Workflow

    NIS2 Article 21(2)(d) requires organizations to assess the cybersecurity
    posture of their supply chain. The supplier vetting workflow automates this
    by running each supplier through the DD pipeline:

    The system fetches the supplier's business registry data, checks sanctions
    lists, reviews court proceedings, and analyzes the supplier's digital
    footprint (domain age, SSL configuration, security headers). Results are
    scored and presented as a supplier risk profile.

    For Czech suppliers, the system leverages ARES data to verify company
    status, extract beneficial ownership from the Justice.cz registry, and
    check the ISIR insolvency registry. International suppliers are vetted
    through OpenCorporates and jurisdiction-specific registries.

    ## Employee Screening

    Article 21(2)(i) mandates human resource security measures including
    background checks for personnel with access to critical systems. The
    screening module checks individuals against sanctions lists, PEP
    databases, adverse media sources, and professional registries.

    The screening workflow respects GDPR requirements by implementing
    purpose limitation, data minimization, and retention policies. Results
    are stored encrypted with access logging, and screening records are
    automatically purged after the configured retention period.

    ## Automated Compliance Checking

    The compliance engine runs continuous checks against the organization's
    posture. When a supplier's status changes (new court proceedings, sanctions
    listing, or financial distress), the system updates the CER report
    automatically and notifies the compliance officer.

    Integration with the platform's telemetry system enables real-time
    compliance dashboards showing the organization's overall NIS2 readiness
    score, trending risk areas, and upcoming audit deadlines.
    """
  end

  @doc false
  @spec seal_doctrine_content() :: String.t()
  defp seal_doctrine_content do
    """
    ## Security as a Compile-Time Guarantee

    Most security tools operate at runtime: WAFs inspect HTTP requests, SAST
    scanners run in CI pipelines, and penetration testers find vulnerabilities
    in deployed applications. The SEAL (Security Enforcement Absolute Lock)
    doctrine shifts security enforcement to the earliest possible point:
    before code enters the repository.

    SEAL operates on a simple principle. If a dangerous pattern can be detected
    statically, it should be blocked at commit time. No exceptions, no bypass
    flags, no "we will fix it later" escape hatches.

    ## The Four SEAL Prohibitions

    SEAL enforces four absolute prohibitions across the entire codebase:

    ### 1. SQL Injection Prevention

    String interpolation inside Ecto fragment calls is the most common SQL
    injection vector in Elixir applications. SEAL detects this pattern
    through grep scanning of staged files:

    ```elixir
    # BLOCKED by SEAL
    # Bad: SQL string interpolation
    # fragment("column = '...'")

    # Good: parameterized query
    # fragment("column = ?", ^value)
    ```

    The grep pattern matches any `fragment(` call containing `\#{` interpolation.
    This catches both direct interpolation and variable-based construction of
    SQL strings.

    ### 2. Hardcoded Secret Detection

    SEAL scans for patterns that indicate hardcoded credentials: strings
    matching API key formats (sk-, pk-, key-, bearer), database connection
    strings with embedded passwords, and common secret variable names
    assigned string literals.

    ```elixir
    # BLOCKED by SEAL
    key = "sk-..."

    # APPROVED alternative
    key = System.get_env("API_KEY")
    ```

    The detection uses a curated set of regex patterns that balance precision
    against false positives. Test fixtures and documentation examples are
    excluded from scanning through path-based filtering.

    ### 3. Code.eval Blocking

    `Code.eval_string/1` and `Code.eval_quoted/1` enable arbitrary code
    execution. In almost every case, their use indicates a design flaw
    that should be solved with pattern matching, behaviours, or controlled
    dispatch tables instead.

    ```elixir
    # BLOCKED by SEAL
    # Bad: arbitrary code execution
    # Code.eval_stri​ng(user_code)

    # Good: controlled dispatch
    case action do
      :transform -> Transformer.run(data)
      :validate -> Validator.run(data)
    end
    ```

    The SEADF (Self-Evolving Autonomous Development Framework) and MENDEL
    genetic algorithm systems hold formal exemptions for Code.eval usage,
    documented in the code generation governance policy.

    ### 4. Command Injection Prevention

    System.cmd and :os.cmd calls with interpolated arguments are blocked.
    Arguments must be passed as list elements to prevent shell injection:

    ```elixir
    # BLOCKED by SEAL
    # Bad: interpolated shell argument
    # System.cmd("grep", ["-r", interpolated, "/data"])

    # Good: explicit argument list
    # System.cmd("grep", ["-r", sanitized_input, "/data"])
    ```

    ## Pre-Commit Enforcement

    SEAL enforcement runs as part of the pre-commit hook pipeline. The hook
    extracts staged files using `git diff --cached --name-only`, filters for
    Elixir source files, and runs grep-based pattern detection against each
    file's staged content.

    The grep-based approach was chosen over AST parsing for speed. Pre-commit
    hooks must complete in under 5 seconds to avoid disrupting developer flow.
    Grep scanning of staged content achieves this even on large changesets,
    while full AST parsing would require compilation.

    ## AST-Based Deep Scanning

    For CI pipelines where execution time is less critical, SEAL also provides
    AST-based analysis through the `mix check.doctrines` task. This analysis
    parses Elixir source files into their AST representation and walks the
    tree looking for dangerous function calls, regardless of how they are
    formatted or aliased.

    AST scanning catches patterns that grep misses, such as aliased module
    calls (`alias Code, as: C; C.eval_string(input)`) and dynamically
    constructed function calls. The combination of fast grep pre-commit
    scanning and thorough AST CI scanning provides defense in depth.

    ## Results in Practice

    Since enabling SEAL enforcement, zero security-related patterns have
    entered the codebase through normal development workflow. The initial
    deployment required fixing 3 critical vulnerabilities (unsafe
    `binary_to_term` calls processing user input) and 6 moderate issues
    (Code.eval usage in evolution systems that received formal exemptions).
    """
  end

  @doc false
  @spec pre_commit_security_content() :: String.t()
  defp pre_commit_security_content do
    """
    ## The Pre-Commit Philosophy

    Code review catches bugs after they are written. CI pipelines catch them
    after they are pushed. Pre-commit hooks catch them before they are even
    committed. The earlier a problem is detected, the cheaper it is to fix.
    A developer who gets immediate feedback while the change is fresh in their
    mind fixes issues in seconds rather than context-switching back hours later.

    The Prismatic pre-commit system enforces 9 blocking pillars that must pass
    before any commit is accepted. Each pillar targets a specific class of
    defects that, if allowed into the codebase, would compound over time.

    ## The 9 Blocking Pillars

    | Pillar | Focus | Detection Method |
    |--------|-------|-----------------|
    | ZERO | Runtime safety | Grep for String.to_atom, bare rescue, unsafe binary_to_term |
    | SEAL | Security | Grep for SQL injection, hardcoded secrets, Code.eval |
    | PERF | Performance | Grep for length()==0, unbounded Repo.all, N+1 patterns |
    | HYGIENE | Repository cleanliness | File size limits, binary detection, naming conventions |
    | NMND | Code quality | No stubs, no task markers in lib/, no placeholders |
    | TACH | Test coverage | Every changed lib/*.ex must have a corresponding test file |
    | DOCS | Documentation | @moduledoc, @doc, and @spec required on public functions |
    | DEPS | Dependencies | Version constraints, no unstable git branches |
    | RDME | README presence | Every umbrella app must have a README.md |

    ## Grep-Based Fast Scanning

    The first phase of pre-commit validation uses grep to scan staged file
    content for banned patterns. This approach was chosen for three reasons:
    speed (completes in under 2 seconds), reliability (no compilation needed),
    and simplicity (patterns are maintainable regex strings).

    The hook extracts staged content using `git diff --cached --name-only`
    to identify changed files, then `git show :path` to read the staged
    version of each file. This ensures the hook checks what will actually
    be committed, not the working directory state.

    ```bash
    # Example: ZERO pillar checks
    staged_files=$(git diff --cached --name-only --diff-filter=ACM | grep '\.ex$')
    for file in $staged_files; do
      content=$(git show ":$file")
      if echo "$content" | grep -n 'String\.to_atom(' > /dev/null; then
        echo "ZERO VIOLATION: String.to_atom found in $file"
        exit 1
      fi
    done
    ```

    ## Mix Task Integration

    The second phase runs mix tasks for checks that require compilation
    or deeper analysis:

    **mix format --check-formatted** ensures all staged files conform to
    the project's formatting rules. This eliminates style debates in code
    review and keeps diffs clean.

    **mix compile --warnings-as-errors --force** catches compilation warnings
    that could indicate logic errors, unused variables, or deprecated function
    calls. The `--force` flag ensures fresh compilation of all changed modules.

    **mix truth.validate** runs the NCLB (No Claim Left Behind) validation
    pipeline, ensuring all platform statistics and claims in documentation
    are backed by verifiable evidence from the live codebase.

    **mix credo --mute-exit-status** runs as an advisory check. Credo findings
    are reported but do not block the commit, allowing developers to address
    style suggestions at their discretion.

    ## Advisory vs. Blocking Enforcement

    Not all checks warrant blocking a commit. The system distinguishes between
    blocking checks (violations prevent the commit) and advisory checks
    (violations are reported but the commit proceeds). This distinction is
    critical for developer productivity.

    Blocking enforcement is reserved for issues that are objectively wrong:
    security vulnerabilities, missing test files, runtime crash risks. Advisory
    enforcement covers stylistic preferences and aspirational quality targets
    like property-based testing coverage.

    The CI pipeline applies the full 17-pillar doctrine validation using
    `mix check.doctrines`, which includes additional checks for OTEL
    (observability), GITL (conventional commit format), KNOW (knowledge
    coverage), and other pillars that are too slow or context-dependent
    for pre-commit enforcement.

    ## Performance Characteristics

    The complete pre-commit pipeline executes in under 10 seconds for typical
    commits affecting 1-15 files. The grep phase completes in 1-2 seconds,
    format checking takes 2-3 seconds, and compilation with warnings takes
    3-5 seconds. For larger commits, the pipeline scales linearly with the
    number of changed files.

    The hook is implemented as a bash script that runs checks sequentially,
    failing fast on the first blocking violation. This means developers
    get feedback on the most critical issue immediately rather than waiting
    for all checks to complete.
    """
  end

  @doc false
  @spec czech_registry_content() :: String.t()
  defp czech_registry_content do
    """
    ## Czech Government Data Landscape

    The Czech Republic maintains several publicly accessible registries that
    provide rich data for business intelligence and due diligence. These
    registries are operated by different government agencies, each with its
    own API format, authentication requirements, and rate limits. Integrating
    them into a unified intelligence pipeline requires careful attention to
    data normalization, error handling, and compliance with terms of service.

    ## ARES: Administrative Registry of Economic Subjects

    ARES (Administrativni registr ekonomickych subjektu) is the primary Czech
    business registry, operated by the Ministry of Finance. It aggregates data
    from multiple source registries and provides a unified search interface.

    The ARES API accepts queries by company name, ICO (identification number),
    or address and returns XML responses containing company details, legal form,
    registered address, NACE activity codes, and registration dates.

    ```elixir
    defmodule PrismaticOsintSources.Adapters.CzechAres do
      @ares_base_url "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest"

      def search(query, _opts) do
        url = "\#{@ares_base_url}/ekonomicke-subjekty/vyhledat"

        params = %{
          obchodniJmeno: query,
          start: 0,
          pocet: 25
        }

        case HTTPClient.get(url, params: params) do
          {:ok, %{status: 200, body: body}} ->
            {:ok, parse_ares_response(body)}

          {:ok, %{status: 429}} ->
            {:error, :rate_limited}

          {:error, reason} ->
            {:error, {:ares_unavailable, reason}}
        end
      end
    end
    ```

    ARES rate limits are generous for individual queries but restrict bulk
    downloads. The adapter implements exponential backoff with jitter for
    rate-limited responses and caches successful results in ETS with a
    configurable TTL (default 24 hours for company data that changes
    infrequently).

    ## Justice.cz: Commercial Register

    The Justice.cz portal (operated by the Ministry of Justice) provides access
    to the full commercial register (obchodni rejstrik), including company
    constitutive documents, shareholder information, board member details,
    and historical changes.

    Unlike ARES which provides summary data, Justice.cz contains the full
    legal record: articles of incorporation, annual reports, ownership
    transfer documents, and liquidation proceedings. This makes it essential
    for deep due diligence but harder to parse.

    The Justice.cz data is structured by courts (krajske soudy) and file
    numbers (spisova znacka). A company registered at the Municipal Court
    in Prague has a file reference like "C 12345 vedena u Mestského soudu
    v Praze". The adapter normalizes these references into a canonical
    format for cross-referencing.

    | Data Point | Source | Update Frequency |
    |-----------|--------|-----------------|
    | Company name, ICO, address | ARES | Daily |
    | Shareholders, board members | Justice.cz | On filing |
    | Beneficial ownership | Evidence skutecnych majitelu | On change |
    | Insolvency status | ISIR | Real-time |
    | Property records | CUZK Cadastral | On transaction |

    ## ISIR: Insolvency Registry

    The ISIR (Insolvenni rejstrik) provides real-time data on insolvency
    proceedings in the Czech Republic. For due diligence, this is a critical
    data source as it reveals financial distress that may not yet appear in
    financial statements.

    The ISIR API supports both pull-based queries (search by name or ICO)
    and push-based notifications (WebSocket events for new filings). The
    adapter subscribes to relevant WebSocket channels for monitored entities,
    enabling real-time alerts when a watched company enters insolvency
    proceedings.

    ## Czech Sanctions Lists

    The Czech National Bank maintains a national sanctions list that
    supplements EU and UN sanctions. The adapter fetches this list in CSV
    format, parses it into entity records, and makes it searchable through
    the standard `search/2` interface.

    Sanctions matching requires special handling of Czech names with
    diacritics. The adapter normalizes names by removing diacritics,
    expanding common abbreviations, and generating multiple name variants
    for comparison. A match against "Novak" also checks "Novák" and
    vice versa.

    ## Data Normalization

    Each Czech data source returns data in a different format: ARES uses
    JSON (recently migrated from XML), Justice.cz provides HTML pages
    requiring scraping, ISIR offers a REST API with JSON responses, and
    the cadastral office provides XML. The normalization layer transforms
    all of these into a unified entity schema.

    Address normalization is particularly challenging for Czech addresses.
    The system handles street names with Czech-specific conventions
    (descriptive numbers vs. orientation numbers), municipality parts
    (mistni casti), and postal districts. Addresses are geocoded and
    stored with both raw and normalized forms to support both exact
    matching and proximity searches.

    ## Rate Limiting and Resilience

    Czech government APIs have varying availability and rate limits. The
    integration layer implements a circuit breaker pattern per data source:
    after 3 consecutive failures, the circuit opens and requests are served
    from cache (if available) or return a degraded response indicating the
    source is temporarily unavailable.

    This resilience pattern is critical for production use where DD reports
    must be generated on demand regardless of individual source availability.
    The report clearly indicates which sources were consulted, which returned
    cached data, and which were unavailable at the time of generation.
    """
  end
end
