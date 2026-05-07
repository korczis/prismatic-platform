defmodule PrismaticNabla.PrologBridge do
  @moduledoc """
  # NABLA-Prolog Knowledge Base Bridge

  Integrates NABLA cognitive levels with Prolog logical inference for hybrid
  reasoning capabilities. Enables beliefs to be asserted as Prolog facts and
  queried using logical inference.

  ## Overview

  This bridge provides bidirectional integration between NABLA's belief system
  and Prolog's logic programming:

  - **NABLA → Prolog**: Assert beliefs as Prolog facts
  - **Prolog → NABLA**: Query inference results as NABLA beliefs
  - **Hybrid Reasoning**: Combine Bayesian confidence with logical deduction

  ## Architecture

  ```
  NABLA Levels                     Prolog Knowledge Base
  ┌───────────────┐                ┌───────────────────┐
  │ L1: Belief    │──────────────▶ │ belief(Id, Type,  │
  │    Formation  │  assert_belief │   Content, Conf)  │
  ├───────────────┤                ├───────────────────┤
  │ L4: Contra-   │──────────────▶ │ contradiction(    │
  │    diction    │  assert_contra │   A, B, Sev)      │
  ├───────────────┤                ├───────────────────┤
  │ L7: Paradox   │──────────────▶ │ paradox(Id,       │
  │    Mapping    │  assert_paradox│   Type, Beliefs)  │
  ├───────────────┤                ├───────────────────┤
  │ L13: Formal   │◀─────────────  │ theorem(Name,     │
  │    Validation │  query_theorem │   Status, Proof)  │
  └───────────────┘                └───────────────────┘
         │                                  │
         └──────────────────────────────────┘
                  BayesianFeedbackLoop
  ```

  ## Integration with NABLA Levels

  | Level | Name | Prolog Integration |
  |-------|------|-------------------|
  | 1 | Belief Formation | Assert beliefs as facts |
  | 4 | Contradiction Detection | Query for logical conflicts |
  | 5 | Belief Revision | Trigger revision via inference |
  | 7 | Paradox Mapping | Store paradox structures |
  | 13 | Formal Validation | Query Lean4-proven theorems |

  ## Usage Example

  ```elixir
  alias PrismaticNabla.PrologBridge

  # Initialize bridge with Prolog KB
  {:ok, bridge} = PrologBridge.init()

  # Assert NABLA beliefs as Prolog facts
  beliefs = [
    %{id: "b1", type: :fact, content: "company_exists(acme)", confidence: 0.9},
    %{id: "b2", type: :inference, content: "registered_in(acme, czech_republic)", confidence: 0.85}
  ]
  {:ok, bridge} = PrologBridge.assert_beliefs(bridge, beliefs)

  # Query logical inference
  {:ok, results} = PrologBridge.query_inference(bridge, "registered_company(X)")

  # Detect contradictions via Prolog
  {:ok, contradictions} = PrologBridge.detect_logical_contradictions(bridge)

  # Import Prolog inference results as NABLA beliefs
  {:ok, new_beliefs} = PrologBridge.import_inferences(bridge)
  ```

  ## Source Reliability

  Prolog inferences are treated as high-reliability sources (0.85) in the
  Bayesian feedback loop, as they represent logical deduction from known facts.
  """

  require Logger

  alias PrismaticNabla.BayesianFeedbackLoop, as: BFL
  alias PrismaticNabla.Types.{Belief, EpistemicState}

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Bridge state"
  @type t :: %{
          prolog_kb: pid() | nil,
          status: :connected | :disconnected | :error,
          asserted_beliefs: MapSet.t(String.t()),
          inference_cache: %{String.t() => inference_result()},
          statistics: %{
            beliefs_asserted: non_neg_integer(),
            queries_executed: non_neg_integer(),
            inferences_imported: non_neg_integer()
          },
          metadata: map()
        }

  @typedoc "Inference result from Prolog query"
  @type inference_result :: %{
          goal: String.t(),
          solutions: [map()],
          success: boolean(),
          timestamp: DateTime.t()
        }

  @typedoc "Belief suitable for Prolog assertion"
  @type prolog_belief :: %{
          required(:id) => String.t(),
          required(:type) => atom(),
          required(:content) => String.t() | map(),
          optional(:confidence) => float(),
          optional(:provenance) => atom(),
          optional(:timestamp) => DateTime.t()
        }

  # ===========================================================================
  # Constants
  # ===========================================================================

  # Prolog source reliability for Bayesian updates
  @prolog_source_reliability 0.85

  # Maximum inference cache size
  @max_cache_size 1000

  # ===========================================================================
  # Public API - Initialization
  # ===========================================================================

  @doc """
  Initializes the NABLA-Prolog bridge.

  Attempts to connect to the Prolog knowledge base. If PrismaticLogicProlog
  is not available, operates in offline mode.

  ## Options

  - `:prolog_kb` - Existing Prolog KB pid (optional)
  - `:metadata` - Additional metadata

  ## Returns

  - `{:ok, bridge}` - Bridge initialized successfully
  - `{:error, reason}` - Initialization failed
  """
  @spec init(keyword()) :: {:ok, t()} | {:error, term()}
  def init(opts \\ []) do
    prolog_kb = Keyword.get(opts, :prolog_kb)
    metadata = Keyword.get(opts, :metadata, %{})

    bridge = %{
      prolog_kb: nil,
      status: :disconnected,
      asserted_beliefs: MapSet.new(),
      inference_cache: %{},
      statistics: %{
        beliefs_asserted: 0,
        queries_executed: 0,
        inferences_imported: 0
      },
      metadata: metadata
    }

    # Try to connect to Prolog
    case connect_to_prolog(bridge, prolog_kb) do
      {:ok, connected_bridge} ->
        load_nabla_rules(connected_bridge)
        {:ok, connected_bridge}

      {:error, :prolog_unavailable} ->
        Logger.warning("[PrologBridge] Prolog unavailable - operating in offline mode")
        {:ok, bridge}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Checks if the bridge is connected to a Prolog knowledge base.
  """
  @spec connected?(t()) :: boolean()
  def connected?(%{status: :connected}), do: true
  def connected?(_), do: false

  # ===========================================================================
  # Public API - Belief Assertion
  # ===========================================================================

  @doc """
  Asserts NABLA beliefs as Prolog facts.

  Converts belief structures to Prolog-compatible format and asserts them
  into the knowledge base.

  ## Parameters

  - `bridge` - Bridge state
  - `beliefs` - List of beliefs to assert

  ## Returns

  - `{:ok, updated_bridge}` - Beliefs asserted successfully
  - `{:error, reason}` - Assertion failed
  """
  @spec assert_beliefs(t(), [prolog_belief() | Belief.t()]) :: {:ok, t()} | {:error, term()}
  def assert_beliefs(bridge, beliefs) when is_list(beliefs) do
    if not connected?(bridge) do
      # Store beliefs for later assertion when connected
      belief_ids = Enum.map(beliefs, &extract_belief_id/1) |> MapSet.new()
      updated_asserted = MapSet.union(bridge.asserted_beliefs, belief_ids)

      {:ok, %{bridge | asserted_beliefs: updated_asserted}}
    else
      results =
        Enum.map(beliefs, fn belief ->
          assert_single_belief(bridge, belief)
        end)

      successful = Enum.count(results, &match?({:ok, _}, &1))

      updated_bridge =
        bridge
        |> update_in([:statistics, :beliefs_asserted], &(&1 + successful))
        |> update_in([:asserted_beliefs], fn set ->
          belief_ids = Enum.map(beliefs, &extract_belief_id/1) |> MapSet.new()
          MapSet.union(set, belief_ids)
        end)

      {:ok, updated_bridge}
    end
  end

  @doc """
  Asserts a contradiction relationship in Prolog.
  """
  @spec assert_contradiction(t(), String.t(), String.t(), atom()) :: {:ok, t()} | {:error, term()}
  def assert_contradiction(bridge, belief_a_id, belief_b_id, severity \\ :medium) do
    if not connected?(bridge) do
      {:ok, bridge}
    else
      fact = build_contradiction_fact(belief_a_id, belief_b_id, severity)
      assert_prolog_fact(bridge, fact)
      {:ok, bridge}
    end
  end

  @doc """
  Asserts a paradox structure in Prolog.
  """
  @spec assert_paradox(t(), String.t(), atom(), [String.t()]) :: {:ok, t()} | {:error, term()}
  def assert_paradox(bridge, paradox_id, paradox_type, involved_beliefs) do
    if not connected?(bridge) do
      {:ok, bridge}
    else
      fact = build_paradox_fact(paradox_id, paradox_type, involved_beliefs)
      assert_prolog_fact(bridge, fact)
      {:ok, bridge}
    end
  end

  # ===========================================================================
  # Public API - Queries
  # ===========================================================================

  @doc """
  Queries the Prolog knowledge base for logical inferences.

  ## Parameters

  - `bridge` - Bridge state
  - `goal` - Prolog goal to query (string or structured)
  - `opts` - Query options:
    - `:limit` - Maximum solutions (default: 100)
    - `:use_cache` - Use inference cache (default: true)

  ## Returns

  - `{:ok, inference_result}` - Query succeeded
  - `{:error, reason}` - Query failed
  """
  @spec query_inference(t(), String.t() | tuple(), keyword()) ::
          {:ok, inference_result()} | {:error, term()}
  def query_inference(bridge, goal, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    use_cache = Keyword.get(opts, :use_cache, true)
    cache_key = goal_to_cache_key(goal)

    # Check cache first
    if use_cache and Map.has_key?(bridge.inference_cache, cache_key) do
      {:ok, bridge.inference_cache[cache_key]}
    else
      execute_query(bridge, goal, limit, cache_key)
    end
  end

  @doc """
  Detects logical contradictions in the asserted beliefs.

  Uses Prolog inference rules to find beliefs that logically contradict
  each other based on domain rules.
  """
  @spec detect_logical_contradictions(t()) :: {:ok, [map()]} | {:error, term()}
  def detect_logical_contradictions(bridge) do
    if not connected?(bridge) do
      {:ok, []}
    else
      goal = build_contradiction_query()

      case query_inference(bridge, goal, use_cache: false) do
        {:ok, result} ->
          contradictions =
            Enum.map(result.solutions, fn sol ->
              %{
                belief_a: Map.get(sol, "BeliefA"),
                belief_b: Map.get(sol, "BeliefB"),
                severity: Map.get(sol, "Severity", :unknown),
                detected_by: :prolog_inference
              }
            end)

          {:ok, contradictions}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Queries beliefs that support a given hypothesis.
  """
  @spec query_supporting_beliefs(t(), String.t()) :: {:ok, [String.t()]} | {:error, term()}
  def query_supporting_beliefs(bridge, hypothesis) do
    if not connected?(bridge) do
      {:ok, []}
    else
      goal = build_support_query(hypothesis)

      case query_inference(bridge, goal) do
        {:ok, result} ->
          belief_ids =
            result.solutions
            |> Enum.map(&Map.get(&1, "BeliefId"))
            |> Enum.reject(&is_nil/1)

          {:ok, belief_ids}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  # ===========================================================================
  # Public API - Inference Import
  # ===========================================================================

  @doc """
  Imports Prolog inference results as new NABLA beliefs.

  Executes standard inference rules and creates new beliefs from the results,
  including proper confidence scoring based on Prolog source reliability.

  ## Returns

  - `{:ok, {bridge, new_beliefs}}` - Inferences imported
  - `{:error, reason}` - Import failed
  """
  @spec import_inferences(t()) :: {:ok, {t(), [map()]}} | {:error, term()}
  def import_inferences(bridge) do
    if not connected?(bridge) do
      {:ok, {bridge, []}}
    else
      goal = build_inference_export_query()

      case query_inference(bridge, goal, use_cache: false) do
        {:ok, result} ->
          new_beliefs =
            Enum.map(result.solutions, fn sol ->
              %{
                id: generate_inference_belief_id(sol),
                type: :inference,
                content: Map.get(sol, "Conclusion"),
                confidence: @prolog_source_reliability,
                provenance: :prolog_inference,
                supporting_facts: Map.get(sol, "SupportingFacts", []),
                timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
              }
            end)

          updated_bridge =
            update_in(bridge, [:statistics, :inferences_imported], &(&1 + length(new_beliefs)))

          {:ok, {updated_bridge, new_beliefs}}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Syncs Prolog inferences with a Bayesian belief network.

  Queries Prolog for inferences and updates the Bayesian network with
  the results as evidence.
  """
  @spec sync_with_bayesian(t(), BFL.belief_network(), String.t()) ::
          {:ok, {t(), BFL.belief_network()}} | {:error, term()}
  def sync_with_bayesian(bridge, bayesian_network, hypothesis_id) do
    case query_supporting_beliefs(bridge, hypothesis_id) do
      {:ok, supporting_belief_ids} when supporting_belief_ids != [] ->
        # Create evidence from Prolog inference
        evidence_list =
          Enum.map(supporting_belief_ids, fn _belief_id ->
            %{
              source: :prolog,
              confidence: @prolog_source_reliability,
              supports: true,
              timestamp: DateTime.utc_now()
            }
          end)

        # Update Bayesian network
        case BFL.batch_update(bayesian_network, hypothesis_id, evidence_list) do
          {:ok, updated_network} ->
            {:ok, {bridge, updated_network}}

          {:error, reason} ->
            {:error, reason}
        end

      {:ok, []} ->
        # No supporting beliefs found - no update needed
        {:ok, {bridge, bayesian_network}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ===========================================================================
  # Public API - EpistemicState Integration
  # ===========================================================================

  @doc """
  Synchronizes an EpistemicState with the Prolog knowledge base.

  Asserts all beliefs from the state and imports any new inferences.
  """
  @spec sync_epistemic_state(t(), EpistemicState.t()) ::
          {:ok, {t(), EpistemicState.t()}} | {:error, term()}
  def sync_epistemic_state(bridge, %EpistemicState{} = state) do
    # Convert EpistemicState beliefs to Prolog-compatible format
    beliefs =
      state.beliefs
      |> Enum.map(fn {id, belief} ->
        %{
          id: id,
          type: Map.get(belief, :type, :fact),
          content: Map.get(belief, :content, %{}),
          confidence: Map.get(belief, :confidence, 0.5)
        }
      end)

    # Assert beliefs
    {:ok, bridge} = assert_beliefs(bridge, beliefs)

    # Assert contradictions
    Enum.each(state.contradictions, fn contradiction ->
      assert_contradiction(
        bridge,
        contradiction.belief_a,
        contradiction.belief_b,
        contradiction.severity
      )
    end)

    # Import new inferences
    case import_inferences(bridge) do
      {:ok, {updated_bridge, new_beliefs}} ->
        # Add new beliefs to state
        updated_beliefs =
          Enum.reduce(new_beliefs, state.beliefs, fn belief, acc ->
            Map.put(acc, belief.id, belief)
          end)

        updated_state = %{state | beliefs: updated_beliefs}
        {:ok, {updated_bridge, updated_state}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ===========================================================================
  # Public API - Statistics
  # ===========================================================================

  @doc """
  Returns bridge statistics.
  """
  @spec get_statistics(t()) :: map()
  def get_statistics(bridge) do
    %{
      status: bridge.status,
      connected: connected?(bridge),
      beliefs_asserted: bridge.statistics.beliefs_asserted,
      queries_executed: bridge.statistics.queries_executed,
      inferences_imported: bridge.statistics.inferences_imported,
      cache_size: map_size(bridge.inference_cache),
      tracked_beliefs: MapSet.size(bridge.asserted_beliefs)
    }
  end

  # ===========================================================================
  # Private Implementation - Connection
  # ===========================================================================

  defp connect_to_prolog(bridge, nil) do
    # Try to start a new Prolog KB
    prolog_module = Module.concat([PrismaticLogicProlog])

    if Code.ensure_loaded?(prolog_module) do
      try do
        case apply(prolog_module, :start_link, []) do
          {:ok, kb} ->
            {:ok, %{bridge | prolog_kb: kb, status: :connected}}

          {:error, reason} ->
            {:error, reason}
        end
      rescue
        _ -> {:error, :prolog_unavailable}
      end
    else
      {:error, :prolog_unavailable}
    end
  end

  defp connect_to_prolog(bridge, prolog_kb) when is_pid(prolog_kb) do
    if Process.alive?(prolog_kb) do
      {:ok, %{bridge | prolog_kb: prolog_kb, status: :connected}}
    else
      {:error, :prolog_kb_not_alive}
    end
  end

  defp load_nabla_rules(bridge) do
    if connected?(bridge) do
      # Load NABLA-specific inference rules
      rules = nabla_inference_rules()

      Enum.each(rules, fn rule ->
        assert_prolog_rule(bridge, rule)
      end)

      Logger.debug("[PrologBridge] Loaded #{length(rules)} NABLA inference rules")
    end
  end

  # ===========================================================================
  # Private Implementation - Belief Assertion
  # ===========================================================================

  defp assert_single_belief(bridge, belief) do
    fact = build_belief_fact(belief)
    assert_prolog_fact(bridge, fact)
    {:ok, belief}
  rescue
    error -> {:error, error}
  end

  defp build_belief_fact(belief) do
    id = extract_belief_id(belief)
    type = Map.get(belief, :type, :unknown)
    content = Map.get(belief, :content, "")
    confidence = Map.get(belief, :confidence, 0.5)

    content_atom = content_to_prolog(content)

    {:compound, :nabla_belief,
     [
       {:atom, safe_atom(id)},
       {:atom, type},
       content_atom,
       {:number, Float.round(confidence, 3)}
     ]}
  end

  defp build_contradiction_fact(belief_a_id, belief_b_id, severity) do
    {:compound, :nabla_contradiction,
     [
       {:atom, safe_atom(belief_a_id)},
       {:atom, safe_atom(belief_b_id)},
       {:atom, severity}
     ]}
  end

  defp build_paradox_fact(paradox_id, paradox_type, involved_beliefs) do
    beliefs_list = Enum.map(involved_beliefs, &{:atom, safe_atom(&1)})

    {:compound, :nabla_paradox,
     [
       {:atom, safe_atom(paradox_id)},
       {:atom, paradox_type},
       {:list, beliefs_list}
     ]}
  end

  defp assert_prolog_fact(bridge, fact) do
    prolog_module = Module.concat([PrismaticLogicProlog])

    if Code.ensure_loaded?(prolog_module) and function_exported?(prolog_module, :assert, 2) do
      apply(prolog_module, :assert, [bridge.prolog_kb, fact])
    end
  end

  defp assert_prolog_rule(bridge, {head, body}) do
    prolog_module = Module.concat([PrismaticLogicProlog])

    if Code.ensure_loaded?(prolog_module) and function_exported?(prolog_module, :assert_rule, 3) do
      apply(prolog_module, :assert_rule, [bridge.prolog_kb, head, body])
    end
  end

  # ===========================================================================
  # Private Implementation - Queries
  # ===========================================================================

  defp execute_query(bridge, goal, limit, cache_key) do
    if not connected?(bridge) do
      {:ok, %{goal: goal, solutions: [], success: false, timestamp: DateTime.utc_now()}}
    else
      prolog_module = Module.concat([PrismaticLogicProlog])

      if Code.ensure_loaded?(prolog_module) and function_exported?(prolog_module, :find_all, 3) do
        goal_term = parse_goal(goal)
        solutions = apply(prolog_module, :find_all, [bridge.prolog_kb, goal_term, [limit: limit]])

        result = %{
          goal: inspect(goal),
          solutions: solutions,
          success: not Enum.empty?(solutions),
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        # Update cache (with size limit)
        updated_bridge = update_inference_cache(bridge, cache_key, result)

        # Update statistics
        _updated_bridge = update_in(updated_bridge, [:statistics, :queries_executed], &(&1 + 1))

        {:ok, result}
      else
        {:error, :prolog_query_unavailable}
      end
    end
  end

  defp build_contradiction_query do
    {:compound, :nabla_contradiction,
     [
       {:var, "BeliefA"},
       {:var, "BeliefB"},
       {:var, "Severity"}
     ]}
  end

  defp build_support_query(hypothesis) do
    {:compound, :supports_hypothesis,
     [
       {:var, "BeliefId"},
       {:atom, safe_atom(hypothesis)}
     ]}
  end

  defp build_inference_export_query do
    {:compound, :inferred_conclusion,
     [
       {:var, "Conclusion"},
       {:var, "SupportingFacts"},
       {:var, "Confidence"}
     ]}
  end

  defp parse_goal(goal) when is_binary(goal) do
    # Simple string goal parsing
    {:compound, String.to_existing_atom(goal), []}
  rescue
    _ -> {:atom, :unknown_goal}
  end

  defp parse_goal(goal) when is_tuple(goal), do: goal

  defp update_inference_cache(bridge, key, result) do
    cache = bridge.inference_cache

    # Enforce cache size limit
    cache =
      if map_size(cache) >= @max_cache_size do
        # Remove oldest entries (simple LRU)
        cache
        |> Enum.sort_by(fn {_k, v} -> v.timestamp end)
        |> Enum.drop(div(@max_cache_size, 2))
        |> Map.new()
      else
        cache
      end

    %{bridge | inference_cache: Map.put(cache, key, result)}
  end

  # ===========================================================================
  # Private Implementation - NABLA Rules
  # ===========================================================================

  defp nabla_inference_rules do
    [
      # Rule: Derive hypothesis support from belief confidence
      {
        {:compound, :supports_hypothesis,
         [
           {:var, "BeliefId"},
           {:var, "HypothesisId"}
         ]},
        [
          {:compound, :nabla_belief,
           [
             {:var, "BeliefId"},
             {:var, "_Type"},
             {:var, "Content"},
             {:var, "Confidence"}
           ]},
          {:compound, :relevant_to, [{:var, "Content"}, {:var, "HypothesisId"}]},
          {:compound, :>, [{:var, "Confidence"}, {:number, 0.5}]}
        ]
      },

      # Rule: Detect logical inconsistency
      {
        {:compound, :logical_inconsistency,
         [
           {:var, "BeliefA"},
           {:var, "BeliefB"}
         ]},
        [
          {:compound, :nabla_belief,
           [
             {:var, "BeliefA"},
             {:var, "_TypeA"},
             {:var, "ContentA"},
             {:var, "_ConfA"}
           ]},
          {:compound, :nabla_belief,
           [
             {:var, "BeliefB"},
             {:var, "_TypeB"},
             {:var, "ContentB"},
             {:var, "_ConfB"}
           ]},
          {:compound, :not_equal, [{:var, "BeliefA"}, {:var, "BeliefB"}]},
          {:compound, :contradicts, [{:var, "ContentA"}, {:var, "ContentB"}]}
        ]
      },

      # Rule: Generate inference from related beliefs
      {
        {:compound, :inferred_conclusion,
         [
           {:var, "Conclusion"},
           {:var, "SupportingFacts"},
           {:var, "Confidence"}
         ]},
        [
          {:compound, :nabla_belief,
           [
             {:var, "FactId"},
             {:atom, :fact},
             {:var, "FactContent"},
             {:var, "FactConf"}
           ]},
          {:compound, :implies, [{:var, "FactContent"}, {:var, "Conclusion"}]},
          {:compound, :collect_facts, [{:var, "Conclusion"}, {:var, "SupportingFacts"}]},
          {:compound, :aggregate_confidence, [{:var, "SupportingFacts"}, {:var, "Confidence"}]}
        ]
      },

      # Rule: Identify belief requiring revision
      {
        {:compound, :needs_revision,
         [
           {:var, "BeliefId"},
           {:var, "Reason"}
         ]},
        [
          {:compound, :nabla_contradiction,
           [
             {:var, "BeliefId"},
             {:var, "_OtherId"},
             {:atom, :high}
           ]},
          {:compound, :=, [{:var, "Reason"}, {:atom, :high_severity_contradiction}]}
        ]
      }
    ]
  end

  # ===========================================================================
  # Private Implementation - Helpers
  # ===========================================================================

  defp extract_belief_id(%Belief{id: id}), do: id
  defp extract_belief_id(%{id: id}), do: id
  defp extract_belief_id(_), do: UUID.uuid4()

  defp content_to_prolog(content) when is_binary(content) do
    {:atom, safe_atom(content)}
  end

  defp content_to_prolog(content) when is_map(content) do
    {:atom, safe_atom(Jason.encode!(content))}
  end

  defp content_to_prolog(content) when is_atom(content) do
    {:atom, content}
  end

  defp content_to_prolog(_), do: {:atom, :unknown_content}

  defp safe_atom(string) when is_binary(string) do
    # Use hash-based approach to prevent atom table exhaustion
    hash = :crypto.hash(:md5, string) |> Base.encode16(case: :lower) |> binary_part(0, 16)
    atom_string = "id_#{hash}"

    # Use safe atom creation with existence check
    try do
      String.to_existing_atom(atom_string)
    rescue
      ArgumentError ->
        # Atom doesn't exist, create it safely
        :erlang.binary_to_atom(atom_string, :utf8)
    end
  end

  defp safe_atom(atom) when is_atom(atom), do: atom

  defp goal_to_cache_key(goal) when is_binary(goal), do: goal

  defp goal_to_cache_key(goal) when is_tuple(goal) do
    :erlang.term_to_binary(goal) |> Base.encode64()
  end

  defp generate_inference_belief_id(solution) do
    content = Map.get(solution, "Conclusion", "")

    hash =
      :crypto.hash(:md5, inspect(content)) |> Base.encode16(case: :lower) |> binary_part(0, 8)

    "prolog_inference_#{hash}"
  end
end
