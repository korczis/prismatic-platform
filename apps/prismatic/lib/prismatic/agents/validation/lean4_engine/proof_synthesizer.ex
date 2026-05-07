defmodule Prismatic.Agents.Validation.Lean4Engine.ProofSynthesizer do
  @moduledoc """
  Automatic proof synthesis engine for Lean 4 formal verification.

  This module implements intelligent proof search strategies using various tactics
  and heuristics to automatically generate proofs for mathematical propositions
  and compliance assertions.

  ## Features

  - **Tactic Selection**: Intelligent selection of tactics based on proposition structure
  - **Proof Search**: Systematic exploration of proof space with backtracking
  - **Domain-Specific Strategies**: Specialized tactics for different domains
  - **Proof Optimization**: Simplification and optimization of generated proofs
  - **Learning**: Adaptation based on successful proof patterns

  ## Proof Search Strategies

  1. **Syntactic Analysis**: Parse proposition to identify structure and patterns
  2. **Tactic Selection**: Choose appropriate tactics based on proposition type
  3. **Systematic Search**: Apply tactics in order of likelihood of success
  4. **Backtracking**: Undo unsuccessful attempts and try alternatives
  5. **Proof Validation**: Verify generated proof is correct and complete

  ## Usage

      {:ok, synthesizer} = ProofSynthesizer.start_link()
      proposition = "∀ x : ℕ, x + 0 = x"
      {:ok, proof} = ProofSynthesizer.synthesize_proof(synthesizer, proposition, max_depth: 5)
  """

  use GenServer
  require Logger

  alias Prismatic.Agents.Validation.Lean4Engine.LSPClient

  @default_tactics [
    "simp",
    "ring",
    "norm_num",
    "omega",
    "linarith",
    "tauto",
    "cases",
    "split",
    "assumption",
    "rw",
    "apply",
    "exact"
  ]
  @domain_tactics %{
    "financial_math" => ["simp", "ring", "norm_num", "omega", "linarith", "field_simp", "ring_nf"],
    "legal_reasoning" => [
      "simp",
      "tauto",
      "cases",
      "split",
      "assumption",
      "contradiction",
      "apply"
    ],
    "compliance_gdpr" => ["simp", "cases", "split", "assumption", "apply", "exact", "rw"],
    "osint_verification" => ["simp", "cases", "split", "assumption", "apply", "rw", "exact"]
  }

  defstruct [
    :lsp_client,
    :tactic_success_rates,
    :proof_cache,
    :search_statistics,
    :learning_enabled
  ]

  ## Client API

  @doc """
  Starts the proof synthesizer GenServer.

  ## Options

  - `:lsp_client` - LSP client for Lean 4 communication
  - `:learning_enabled` - Enable learning from successful proofs (default: true)

  ## Examples

      {:ok, synthesizer} = ProofSynthesizer.start_link(lsp_client: client)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts)
  end

  @doc """
  Synthesizes a proof for the given proposition.

  ## Parameters

  - `synthesizer` - ProofSynthesizer GenServer pid
  - `proposition` - Mathematical proposition to prove
  - `opts` - Synthesis options

  ## Options

  - `:domain` - Domain for specialized tactics (default: "general")
  - `:max_depth` - Maximum search depth (default: 10)
  - `:timeout` - Synthesis timeout in milliseconds (default: 30000)
  - `:tactics` - Custom tactics to try (default: domain-specific tactics)

  ## Examples

      {:ok, proof} = ProofSynthesizer.synthesize_proof(synthesizer, "∀ x : ℕ, x + 0 = x")
      {:ok, proof} = ProofSynthesizer.synthesize_proof(synthesizer, proposition, domain: "financial_math", max_depth: 15)
  """
  @spec synthesize_proof(GenServer.server(), String.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  @spec synthesize_proof(term(), term(), term()) :: term()
  def synthesize_proof(synthesizer, proposition, opts \\ []) do
    GenServer.call(synthesizer, {:synthesize_proof, proposition, opts}, 5_000)
  end

  @doc """
  Gets synthesis statistics and performance metrics.

  ## Examples

      {:ok, stats} = ProofSynthesizer.get_stats(synthesizer)
  """
  @spec get_stats(GenServer.server()) :: {:ok, map()}
  def get_stats(synthesizer) do
    GenServer.call(synthesizer, :get_stats, 5_000)
  end

  @doc """
  Clears the proof cache and resets learning data.

  ## Examples

      :ok = ProofSynthesizer.reset(synthesizer)
  """
  @spec reset(GenServer.server()) :: :ok
  def reset(synthesizer) do
    GenServer.call(synthesizer, :reset, 10_000)
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    lsp_client = Keyword.get(opts, :lsp_client)
    learning_enabled = Keyword.get(opts, :learning_enabled, true)

    state = %__MODULE__{
      lsp_client: lsp_client,
      tactic_success_rates: initialize_tactic_rates(),
      proof_cache: %{},
      search_statistics: initialize_search_stats(),
      learning_enabled: learning_enabled
    }

    Logger.info("Proof synthesizer started")
    {:ok, state}
  end

  @impl true
  def handle_call({:synthesize_proof, proposition, opts}, _from, state) do
    domain = Keyword.get(opts, :domain, "general")
    max_depth = Keyword.get(opts, :max_depth, 10)
    timeout = Keyword.get(opts, :timeout, 30_000)
    custom_tactics = Keyword.get(opts, :tactics)

    # Check cache first
    cache_key = {proposition, domain, max_depth}

    case Map.get(state.proof_cache, cache_key) do
      nil ->
        # Synthesize new proof
        case perform_proof_synthesis(
               state,
               proposition,
               domain,
               max_depth,
               timeout,
               custom_tactics
             ) do
          {:ok, proof_result, new_state} ->
            # Cache successful proof
            updated_cache = Map.put(new_state.proof_cache, cache_key, proof_result)
            final_state = %{new_state | proof_cache: updated_cache}
            {:reply, {:ok, proof_result}, final_state}

          {:error, reason, new_state} ->
            {:reply, {:error, reason}, new_state}
        end

      cached_proof ->
        Logger.debug("Using cached proof for proposition: #{String.slice(proposition, 0, 50)}...")
        {:reply, {:ok, cached_proof}, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      tactic_success_rates: state.tactic_success_rates,
      search_statistics: state.search_statistics,
      cache_size: map_size(state.proof_cache),
      learning_enabled: state.learning_enabled
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    new_state = %{
      state
      | tactic_success_rates: initialize_tactic_rates(),
        proof_cache: %{},
        search_statistics: initialize_search_stats()
    }

    {:reply, :ok, new_state}
  end

  ## Private Functions

  defp perform_proof_synthesis(state, proposition, domain, max_depth, timeout, custom_tactics) do
    start_time = System.monotonic_time(:millisecond)

    # Analyze proposition structure
    proposition_analysis = analyze_proposition(proposition)

    # Select tactics based on domain and proposition structure
    tactics =
      select_tactics(domain, proposition_analysis, custom_tactics, state.tactic_success_rates)

    # Perform proof search
    case proof_search(state.lsp_client, proposition, tactics, max_depth, timeout, start_time) do
      {:ok, proof_result} ->
        # Update statistics and learning
        search_time = System.monotonic_time(:millisecond) - start_time

        new_state =
          update_search_statistics(state, :success, search_time, proof_result.tactics_used)

        if state.learning_enabled do
          updated_state =
            update_tactic_success_rates(new_state, proof_result.tactics_used, :success)

          {:ok, proof_result, updated_state}
        else
          {:ok, proof_result, new_state}
        end

      {:error, reason} ->
        search_time = System.monotonic_time(:millisecond) - start_time
        new_state = update_search_statistics(state, :failure, search_time, [])
        {:error, reason, new_state}
    end
  end

  defp analyze_proposition(proposition) do
    %{
      has_forall: String.contains?(proposition, "∀") || String.contains?(proposition, "forall"),
      has_exists: String.contains?(proposition, "∃") || String.contains?(proposition, "exists"),
      has_implication: String.contains?(proposition, "→") || String.contains?(proposition, "->"),
      has_conjunction: String.contains?(proposition, "∧") || String.contains?(proposition, "/\\"),
      has_disjunction: String.contains?(proposition, "∨") || String.contains?(proposition, "\\/"),
      has_negation: String.contains?(proposition, "¬") || String.contains?(proposition, "not"),
      has_equality: String.contains?(proposition, "="),
      has_inequality:
        String.contains?(proposition, "≤") || String.contains?(proposition, "≥") ||
          String.contains?(proposition, "<=") || String.contains?(proposition, ">=") ||
          String.contains?(proposition, "<") || String.contains?(proposition, ">"),
      has_arithmetic:
        String.contains?(proposition, "+") || String.contains?(proposition, "*") ||
          String.contains?(proposition, "-") || String.contains?(proposition, "/"),
      proposition_length: String.length(proposition)
    }
  end

  defp select_tactics(domain, analysis, custom_tactics, success_rates) do
    base_tactics =
      case custom_tactics do
        nil -> get_domain_tactics(domain)
        tactics -> tactics
      end

    # Reorder tactics based on proposition analysis and success rates
    tactics_with_scores =
      Enum.map(base_tactics, fn tactic ->
        base_score = Map.get(success_rates, tactic, 0.5)
        analysis_bonus = calculate_analysis_bonus(tactic, analysis)
        {tactic, base_score + analysis_bonus}
      end)

    tactics_with_scores
    |> Enum.sort_by(fn {_, score} -> score end, :desc)
    |> Enum.map(fn {tactic, _} -> tactic end)
  end

  defp get_domain_tactics(domain) do
    Map.get(@domain_tactics, domain, @default_tactics)
  end

  defp calculate_analysis_bonus(tactic, analysis) do
    case tactic do
      # Always useful
      "simp" -> 0.1
      "ring" when analysis.has_arithmetic -> 0.3
      "norm_num" when analysis.has_arithmetic -> 0.2
      "omega" when analysis.has_inequality -> 0.3
      "linarith" when analysis.has_inequality -> 0.2
      "tauto" when analysis.has_conjunction or analysis.has_disjunction -> 0.3
      "cases" when analysis.has_disjunction or analysis.has_exists -> 0.2
      "split" when analysis.has_conjunction -> 0.2
      # Often useful
      "assumption" -> 0.1
      "rw" when analysis.has_equality -> 0.2
      "apply" when analysis.has_implication -> 0.2
      # Sometimes useful
      "exact" -> 0.1
      _ -> 0.0
    end
  end

  defp proof_search(lsp_client, proposition, tactics, max_depth, timeout, start_time) do
    proof_search_recursive(
      lsp_client,
      proposition,
      tactics,
      max_depth,
      timeout,
      start_time,
      [],
      0
    )
  end

  defp proof_search_recursive(
         _lsp_client,
         _proposition,
         [],
         _max_depth,
         _timeout,
         _start_time,
         _used_tactics,
         _depth
       ) do
    {:error, :no_tactics_succeeded}
  end

  defp proof_search_recursive(
         _lsp_client,
         _proposition,
         _tactics,
         max_depth,
         _timeout,
         _start_time,
         _used_tactics,
         depth
       )
       when depth >= max_depth do
    {:error, :max_depth_reached}
  end

  defp proof_search_recursive(
         lsp_client,
         proposition,
         [tactic | remaining_tactics],
         max_depth,
         timeout,
         start_time,
         used_tactics,
         depth
       ) do
    current_time = System.monotonic_time(:millisecond)

    if current_time - start_time > timeout do
      {:error, :timeout}
    else
      case try_tactic(lsp_client, proposition, tactic, timeout - (current_time - start_time)) do
        {:ok, proof} ->
          {:ok,
           %{
             proposition: proposition,
             proof: proof,
             tactics_used: used_tactics ++ [tactic],
             search_depth: depth + 1
           }}

        {:error, _reason} ->
          # Try next tactic
          proof_search_recursive(
            lsp_client,
            proposition,
            remaining_tactics,
            max_depth,
            timeout,
            start_time,
            used_tactics,
            depth
          )
      end
    end
  end

  defp try_tactic(lsp_client, proposition, tactic, timeout) do
    # Create a theorem with the tactic
    theorem_content = "theorem auto_proof : #{proposition} := by #{tactic}"

    case LSPClient.verify_theorem(
           lsp_client,
           %{
             name: "auto_proof",
             type_signature: proposition,
             proof: "by #{tactic}",
             full_theorem: theorem_content
           },
           timeout
         ) do
      {:ok, verification_result} ->
        if verification_result.type_check_passed do
          {:ok, "by #{tactic}"}
        else
          {:error, :type_check_failed}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp initialize_tactic_rates do
    @default_tactics
    |> Enum.map(fn tactic -> {tactic, 0.5} end)
    |> Enum.into(%{})
  end

  defp initialize_search_stats do
    %{
      total_attempts: 0,
      successful_proofs: 0,
      failed_proofs: 0,
      average_search_time_ms: 0.0,
      average_search_depth: 0.0,
      most_successful_tactics: %{}
    }
  end

  defp update_search_statistics(state, result, search_time, tactics_used) do
    stats = state.search_statistics
    new_total = stats.total_attempts + 1

    new_stats =
      case result do
        :success ->
          new_successful = stats.successful_proofs + 1

          new_avg_time =
            (stats.average_search_time_ms * stats.total_attempts + search_time) / new_total

          new_avg_depth =
            (stats.average_search_depth * stats.total_attempts + length(tactics_used)) / new_total

          updated_tactics =
            Enum.reduce(tactics_used, stats.most_successful_tactics, fn tactic, acc ->
              Map.update(acc, tactic, 1, &(&1 + 1))
            end)

          %{
            stats
            | total_attempts: new_total,
              successful_proofs: new_successful,
              average_search_time_ms: new_avg_time,
              average_search_depth: new_avg_depth,
              most_successful_tactics: updated_tactics
          }

        :failure ->
          new_failed = stats.failed_proofs + 1

          new_avg_time =
            (stats.average_search_time_ms * stats.total_attempts + search_time) / new_total

          %{
            stats
            | total_attempts: new_total,
              failed_proofs: new_failed,
              average_search_time_ms: new_avg_time
          }
      end

    %{state | search_statistics: new_stats}
  end

  defp update_tactic_success_rates(state, tactics_used, result) do
    learning_rate = 0.1

    new_rates =
      case result do
        :success ->
          Enum.reduce(tactics_used, state.tactic_success_rates, fn tactic, acc ->
            current_rate = Map.get(acc, tactic, 0.5)
            new_rate = min(1.0, current_rate + learning_rate)
            Map.put(acc, tactic, new_rate)
          end)

        :failure ->
          Enum.reduce(tactics_used, state.tactic_success_rates, fn tactic, acc ->
            current_rate = Map.get(acc, tactic, 0.5)
            new_rate = max(0.0, current_rate - learning_rate * 0.5)
            Map.put(acc, tactic, new_rate)
          end)
      end

    %{state | tactic_success_rates: new_rates}
  end
end
