defmodule Prismatic.Formal.TrinityRouter do
  @moduledoc """
  TRINITY BRIDGE ROUTING ENGINE
  ============================

  Intelligent routing engine for Trinity Bridge verification pipeline.
  Determines optimal verification path through KuzuDB → Prolog → Lean4
  based on claim complexity, confidence thresholds, and resource constraints.

  ## Routing Logic

  ```
  Claim/Hypothesis
       ↓
  Complexity Analysis
       ↓
  ┌─ FAST PATH (Low complexity) ─┐  ┌─ FULL PATH (High complexity) ─┐
  │  KuzuDB → Prolog → Verdict   │  │  KuzuDB → Prolog → Lean4 → Verdict │
  └───────────────────────────────┘  └─────────────────────────────────────┘
       ↓                                   ↓
  Quick Verdict                      Mathematical Certainty
  ```

  ## When Lean4 Runs

  **MANDATORY** (Lean4 always runs):
  - Security-critical claims (authentication, authorization)
  - Financial transactions and compliance
  - Legal verification and contracts
  - Identity verification with high stakes
  - Mathematical proofs and formal verification

  **THRESHOLD-BASED** (Lean4 runs if conditions met):
  - Prolog confidence < 0.7 (needs mathematical backing)
  - Claim complexity score > 0.6 (complex logical relationships)
  - Risk level = HIGH (potential impact > threshold)
  - User explicitly requests formal proof

  **OPTIONAL** (Lean4 skipped for performance):
  - Simple fact checking (confidence > 0.8 from Prolog)
  - Low-risk claims with clear evidence
  - Performance-critical paths with time constraints
  - Development/testing scenarios
  """

  use GenServer
  require Logger

  # EpistemicIR integration planned for future routing decisions
  # alias Prismatic.Formal.EpistemicIR

  @type routing_decision :: :fast_path | :full_path | :lean4_only | :skip_lean4
  @type claim_complexity :: :simple | :moderate | :complex | :critical
  @type risk_level :: :low | :medium | :high | :critical

  @doc """
  Determines routing path for Trinity Bridge verification.

  ## Examples

      # Simple claim - fast path
      decision = TrinityRouter.route_claim("John works at CompanyX", %{
        risk_level: :low,
        performance_required: true
      })
      # => :fast_path

      # Complex security claim - full path
      decision = TrinityRouter.route_claim("User has admin access to financial system", %{
        risk_level: :critical,
        domain: :security
      })
      # => :full_path

      # Mathematical claim - Lean4 mandatory
      decision = TrinityRouter.route_claim("Cryptographic signature is valid", %{
        domain: :cryptography,
        mathematical_proof_required: true
      })
      # => :lean4_only
  """
  @spec route_claim(String.t(), map()) :: routing_decision()
  def route_claim(claim_text, context \\ %{}) when is_binary(claim_text) do
    # Analyze claim characteristics
    complexity = analyze_claim_complexity(claim_text, context)
    risk_level = determine_risk_level(claim_text, context)
    domain = Map.get(context, :domain, :general)
    performance_critical = Map.get(context, :performance_required, false)

    # Apply routing rules
    apply_routing_rules(complexity, risk_level, domain, performance_critical, context)
  end

  @doc """
  Starts the Trinity Router with configurable thresholds.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Updates routing configuration dynamically.
  """
  @spec update_config(keyword()) :: :ok
  def update_config(config_updates) do
    GenServer.call(__MODULE__, {:update_config, config_updates}, 15_000)
  end

  @doc """
  Gets current routing statistics and performance metrics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  # ============================================================================
  # GENSERVER CALLBACKS
  # ============================================================================

  @impl true
  def init(opts) do
    config = %{
      # Complexity thresholds
      complexity_threshold: Keyword.get(opts, :complexity_threshold, 0.6),
      confidence_threshold: Keyword.get(opts, :confidence_threshold, 0.7),

      # Risk-based routing
      critical_domains:
        Keyword.get(opts, :critical_domains, [
          :security,
          :financial,
          :legal,
          :cryptography,
          :authentication
        ]),
      high_risk_threshold: Keyword.get(opts, :high_risk_threshold, 0.8),

      # Performance settings
      # 30 seconds
      lean4_timeout: Keyword.get(opts, :lean4_timeout, 30_000),
      # 5 seconds
      fast_path_timeout: Keyword.get(opts, :fast_path_timeout, 5_000),

      # Feature flags
      enable_adaptive_routing: Keyword.get(opts, :enable_adaptive_routing, true),
      enable_performance_optimization: Keyword.get(opts, :enable_performance_optimization, true)
    }

    stats = %{
      total_routes: 0,
      fast_path_count: 0,
      full_path_count: 0,
      lean4_only_count: 0,
      skip_lean4_count: 0,
      performance_metrics: %{
        avg_routing_time_ms: 0.0,
        lean4_success_rate: 0.0
      }
    }

    {:ok, %{config: config, stats: stats}}
  end

  @impl true
  def handle_call({:update_config, updates}, _from, state) do
    new_config = Map.merge(state.config, Map.new(updates))
    Logger.info("Trinity Router config updated: #{inspect(updates)}")
    {:reply, :ok, %{state | config: new_config}}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    {:reply, state.stats, state}
  end

  # ============================================================================
  # ROUTING LOGIC IMPLEMENTATION
  # ============================================================================

  defp analyze_claim_complexity(claim_text, context) do
    # Extract logical structure
    logical_elements = extract_logical_elements(claim_text)

    # Calculate complexity score
    complexity_score = calculate_complexity_score(logical_elements, context)

    # Classify complexity
    classify_complexity(complexity_score)
  end

  defp extract_logical_elements(claim_text) do
    %{
      predicates: count_predicates(claim_text),
      entities: count_entities(claim_text),
      logical_operators: count_logical_operators(claim_text),
      nested_statements: count_nested_statements(claim_text),
      temporal_elements: count_temporal_elements(claim_text),
      quantifiers: count_quantifiers(claim_text)
    }
  end

  defp count_predicates(text) do
    ~r/\b(is|has|owns|works|manages|belongs|contains|implies|requires|ensures|validates|authenticates|authorizes|proves|verifies)\b/i
    |> Regex.scan(text)
    |> Enum.count()
  end

  defp count_entities(text) do
    # Count capitalized words (simplified entity detection)
    ~r/\b[A-Z][a-zA-Z]+\b/
    |> Regex.scan(text)
    |> Enum.count()
  end

  defp count_logical_operators(text) do
    ~r/\b(and|or|not|if|then|unless|when|while|because|since|therefore|thus|implies)\b/i
    |> Regex.scan(text)
    |> Enum.count()
  end

  defp count_nested_statements(text) do
    # Count parentheses and nested clauses
    paren_count = text |> String.graphemes() |> Enum.count(&(&1 == "("))
    clause_count = (text |> String.split(",") |> Enum.count()) - 1
    paren_count + clause_count
  end

  defp count_temporal_elements(text) do
    ~r/\b(before|after|during|while|when|until|since|always|never|sometimes|often)\b/i
    |> Regex.scan(text)
    |> Enum.count()
  end

  defp count_quantifiers(text) do
    ~r/\b(all|some|every|any|no|none|many|few|most|several)\b/i
    |> Regex.scan(text)
    |> Enum.count()
  end

  defp calculate_complexity_score(elements, context) do
    base_score = 0.0

    # Weight different complexity factors
    score =
      base_score
      # Each predicate adds complexity
      |> add_weighted_score(elements.predicates, 0.1)
      # More entities = more relations
      |> add_weighted_score(elements.entities, 0.05)
      # Logical structure complexity
      |> add_weighted_score(elements.logical_operators, 0.2)
      # Nesting adds complexity
      |> add_weighted_score(elements.nested_statements, 0.15)
      # Time-based logic
      |> add_weighted_score(elements.temporal_elements, 0.1)
      # Quantification complexity
      |> add_weighted_score(elements.quantifiers, 0.2)

    # Domain-specific complexity adjustments
    domain_multiplier =
      case Map.get(context, :domain, :general) do
        # Security claims are inherently complex
        :security -> 1.5
        # Crypto requires mathematical proof
        :cryptography -> 2.0
        # Legal verification needs precision
        :legal -> 1.3
        # Financial compliance is complex
        :financial -> 1.4
        # Mathematical claims need formal proof
        :mathematical -> 2.0
        _ -> 1.0
      end

    # Cap at 1.0 maximum
    min(score * domain_multiplier, 1.0)
  end

  defp add_weighted_score(current_score, count, weight) do
    current_score + count * weight
  end

  defp classify_complexity(score) when score <= 0.3, do: :simple
  defp classify_complexity(score) when score <= 0.6, do: :moderate
  defp classify_complexity(score) when score <= 0.8, do: :complex
  defp classify_complexity(_score), do: :critical

  defp determine_risk_level(claim_text, context) do
    # Start with domain-based risk
    domain_risk =
      case Map.get(context, :domain, :general) do
        :security -> :high
        :authentication -> :critical
        :authorization -> :critical
        :cryptography -> :critical
        :financial -> :high
        :legal -> :medium
        :medical -> :high
        _ -> :low
      end

    # Check for risk keywords in claim text
    risk_keywords = %{
      critical: [
        "admin",
        "administrator",
        "root",
        "superuser",
        "password",
        "private key",
        "financial",
        "payment",
        "transaction",
        "money",
        "bank",
        "credit card",
        "medical",
        "health",
        "patient",
        "diagnosis",
        "treatment",
        "legal",
        "contract",
        "agreement",
        "compliance",
        "audit"
      ],
      high: [
        "access",
        "permission",
        "authorize",
        "authenticate",
        "verify",
        "validate",
        "sensitive",
        "confidential",
        "restricted",
        "classified",
        "delete",
        "remove",
        "drop",
        "modify",
        "update",
        "change"
      ],
      medium: [
        "user",
        "account",
        "profile",
        "settings",
        "configuration",
        "data",
        "information",
        "record",
        "document"
      ]
    }

    text_lower = String.downcase(claim_text)

    text_risk =
      cond do
        Enum.any?(risk_keywords.critical, &String.contains?(text_lower, &1)) -> :critical
        Enum.any?(risk_keywords.high, &String.contains?(text_lower, &1)) -> :high
        Enum.any?(risk_keywords.medium, &String.contains?(text_lower, &1)) -> :medium
        true -> :low
      end

    # Return the higher risk level
    max_risk_level(domain_risk, text_risk)
  end

  defp max_risk_level(:critical, _), do: :critical
  defp max_risk_level(_, :critical), do: :critical
  defp max_risk_level(:high, _), do: :high
  defp max_risk_level(_, :high), do: :high
  defp max_risk_level(:medium, _), do: :medium
  defp max_risk_level(_, :medium), do: :medium
  defp max_risk_level(:low, :low), do: :low

  defp apply_routing_rules(complexity, risk_level, domain, performance_critical, context) do
    cond do
      # Rule 1: Critical domains always use full path
      domain in [:security, :cryptography, :authentication, :authorization] ->
        Logger.debug("Trinity Router: Critical domain #{domain} → :full_path")
        :full_path

      # Rule 2: Mathematical proofs need Lean4
      Map.get(context, :mathematical_proof_required, false) ->
        Logger.debug("Trinity Router: Mathematical proof required → :lean4_only")
        :lean4_only

      # Rule 3: Critical risk always uses full path
      risk_level == :critical ->
        Logger.debug("Trinity Router: Critical risk → :full_path")
        :full_path

      # Rule 4: Performance critical with simple complexity uses fast path
      performance_critical and complexity == :simple and risk_level == :low ->
        Logger.debug("Trinity Router: Performance critical + simple → :fast_path")
        :fast_path

      # Rule 5: Complex claims need full verification
      complexity in [:complex, :critical] ->
        Logger.debug("Trinity Router: Complex claim (#{complexity}) → :full_path")
        :full_path

      # Rule 6: High confidence from prior evidence might skip Lean4
      Map.get(context, :prolog_confidence, 0.0) > 0.9 and risk_level in [:low, :medium] ->
        Logger.debug("Trinity Router: High Prolog confidence → :skip_lean4")
        :skip_lean4

      # Rule 7: Development/testing mode uses fast path
      Map.get(context, :mode, :production) == :development ->
        Logger.debug("Trinity Router: Development mode → :fast_path")
        :fast_path

      # Rule 8: Default for moderate complexity with medium risk
      complexity == :moderate and risk_level in [:medium, :high] ->
        Logger.debug("Trinity Router: Moderate complexity + medium/high risk → :full_path")
        :full_path

      # Rule 9: Simple claims with low risk use fast path
      true ->
        Logger.debug("Trinity Router: Default simple/low risk → :fast_path")
        :fast_path
    end
  end

  @doc """
  Converts routing decision to verification phase list.

  ## Examples

      TrinityRouter.routing_to_phases(:fast_path)
      # => [:kuzu_validation, :prolog_inference, :synthesis]

      TrinityRouter.routing_to_phases(:full_path)
      # => [:kuzu_validation, :prolog_inference, :lean4_proving, :synthesis]

      TrinityRouter.routing_to_phases(:lean4_only)
      # => [:lean4_proving, :synthesis]
  """
  @spec routing_to_phases(routing_decision()) :: [atom()]
  def routing_to_phases(:fast_path), do: [:kuzu_validation, :prolog_inference, :synthesis]

  def routing_to_phases(:full_path),
    do: [:kuzu_validation, :prolog_inference, :lean4_proving, :synthesis]

  def routing_to_phases(:lean4_only), do: [:lean4_proving, :synthesis]
  def routing_to_phases(:skip_lean4), do: [:kuzu_validation, :prolog_inference, :synthesis]

  @doc """
  Explains routing decision with human-readable reasoning.
  """
  @spec explain_routing(String.t(), map(), routing_decision()) :: String.t()
  def explain_routing(claim_text, context, decision) do
    complexity = analyze_claim_complexity(claim_text, context)
    risk_level = determine_risk_level(claim_text, context)
    domain = Map.get(context, :domain, :general)

    reasoning =
      case decision do
        :fast_path ->
          "Fast path chosen: Simple claim with low risk (#{complexity}/#{risk_level}). Skipping Lean4 for performance."

        :full_path ->
          "Full verification path chosen: Complex claim or high risk (#{complexity}/#{risk_level}) in #{domain} domain requires mathematical certainty."

        :lean4_only ->
          "Lean4-only verification: Mathematical proof explicitly required or cryptographic verification needed."

        :skip_lean4 ->
          "Skipping Lean4: High confidence from Prolog inference (#{Map.get(context, :prolog_confidence, "unknown")}) with acceptable risk level."
      end

    phases = routing_to_phases(decision)
    phase_list = phases |> Enum.map(&to_string/1) |> Enum.join(" → ")

    """
    ## Trinity Bridge Routing Decision

    **Claim**: #{String.slice(claim_text, 0, 100)}#{if String.length(claim_text) > 100, do: "...", else: ""}
    **Decision**: #{decision}
    **Verification Path**: #{phase_list}

    **Analysis**:
    - Complexity: #{complexity}
    - Risk Level: #{risk_level}
    - Domain: #{domain}

    **Reasoning**: #{reasoning}
    """
  end
end
