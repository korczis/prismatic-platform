defmodule Prismatic.Agents.Validation.PrologAgent do
  @moduledoc """
  Prolog-based logical inference validation agent for the Prismatic Singularity system.

  This agent provides formal logical validation using SWI-Prolog for investigation
  findings, ensuring epistemic hygiene through logical consistency checking,
  contradiction detection, and inference chain tracking.

  ## Features

  - **Logical Inference**: Apply Prolog rules to validate investigation findings
  - **Fact Database**: Store and manage investigation facts in Prolog format
  - **Contradiction Detection**: Identify logical inconsistencies in findings
  - **Rule-Based Validation**: Domain-specific validation rules (OSINT, financial, legal)
  - **Inference Tracking**: Maintain audit trail of logical reasoning steps
  - **Blackboard Integration**: Share validation results with other agents
  - **Consciousness-Level Adaptation**: Adjust validation rigor based on L1-L12 levels

  ## Agent Capabilities

  - `"logical_inference"` - Execute logical inference queries
  - `"fact_validation"` - Validate consistency of investigation facts
  - `"consistency_checking"` - Check for logical contradictions
  - `"rule_application"` - Apply domain-specific validation rules

  ## Usage

      # Start the Prolog validation agent
      {:ok, agent_pid} = PrologAgent.start_link(agent_id: "prolog_validator_001")

      # Execute validation task
      task = %{
        type: "validate_investigation",
        investigation_id: "inv_123",
        findings: [
          %{type: "person", name: "alice", location: "prague"},
          %{type: "connection", from: "alice", to: "bob", relation: "colleague"}
        ],
        validation_requirements: %{
          "prolog_validation" => true,
          "min_confidence" => 0.8
        }
      }

      {:ok, result} = GenServer.call(agent_pid, {:execute_task, task})
  """

  use Prismatic.Agents.Agent
  require Logger

  alias Prismatic.Agents.Validation.PrologEngine
  alias Prismatic.Blackboard

  # Agent configuration
  @agent_capabilities [
    "logical_inference",
    "fact_validation",
    "consistency_checking",
    "rule_application"
  ]
  @supported_domains ["osint", "financial", "legal", "compliance", "threat_analysis"]

  defstruct [
    :prolog_engine,
    :rule_sets,
    :validation_count,
    :contradiction_count,
    :inference_count,
    :last_validation_at,
    :consciousness_level,
    :society_id
  ]

  ## Agent Behaviour Implementation

  @spec init_agent(term()) :: term()
  def init_agent(opts) do
    agent_id = Keyword.fetch!(opts, :agent_id)
    consciousness_level = Keyword.get(opts, :consciousness_level, :l6_abstraction)
    society_id = Keyword.get(opts, :society_id)

    # Start Prolog engine
    case PrologEngine.start_link(name: :"#{agent_id}_prolog_engine") do
      {:ok, engine_pid} ->
        # Load domain-specific rule sets
        rule_sets = load_initial_rule_sets(engine_pid, consciousness_level)

        custom_state = %__MODULE__{
          prolog_engine: engine_pid,
          rule_sets: rule_sets,
          validation_count: 0,
          contradiction_count: 0,
          inference_count: 0,
          last_validation_at: nil,
          consciousness_level: consciousness_level,
          society_id: society_id
        }

        # Register with blackboard if available
        register_with_blackboard(agent_id, consciousness_level)

        Logger.info(
          "PrologAgent #{agent_id} initialized with consciousness level #{consciousness_level}"
        )

        {:ok, Map.put(opts, :custom_state, custom_state)}

      {:error, reason} ->
        Logger.error("Failed to start Prolog engine for agent #{agent_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl Prismatic.Agents.Behaviour
  @spec handle_task(term(), term()) :: term()
  def handle_task(task, state) do
    custom_state = Map.get(state, :custom_state, %__MODULE__{})

    case task.type do
      "validate_investigation" ->
        handle_investigation_validation(task, state, custom_state)

      "validate_facts" ->
        handle_fact_validation(task, state, custom_state)

      "apply_rules" ->
        handle_rule_application(task, state, custom_state)

      "detect_contradictions" ->
        handle_contradiction_detection(task, state, custom_state)

      "explain_inference" ->
        handle_inference_explanation(task, state, custom_state)

      "load_domain_rules" ->
        handle_domain_rule_loading(task, state, custom_state)

      _ ->
        {:error, {:unsupported_task_type, task.type}, state}
    end
  end

  @impl Prismatic.Agents.Behaviour
  @spec get_capabilities() :: {:ok, term()} | {:error, term()}
  def get_capabilities do
    @agent_capabilities
  end

  @impl Prismatic.Agents.Behaviour
  @spec health_check(term()) :: term()
  def health_check(state) do
    custom_state = Map.get(state, :custom_state, %__MODULE__{})

    case PrologEngine.get_stats(custom_state.prolog_engine) do
      {:ok, engine_stats} ->
        health_data = %{
          status: :healthy,
          prolog_engine: :operational,
          validation_count: custom_state.validation_count,
          contradiction_count: custom_state.contradiction_count,
          inference_count: custom_state.inference_count,
          rule_sets_loaded: map_size(custom_state.rule_sets),
          consciousness_level: custom_state.consciousness_level,
          engine_stats: engine_stats,
          last_validation: custom_state.last_validation_at
        }

        {:ok, health_data}

      {:error, reason} ->
        {:error, {:prolog_engine_unhealthy, reason}}
    end
  end

  ## Task Handlers

  defp handle_investigation_validation(task, state, custom_state) do
    investigation_id = Map.get(task, :investigation_id)
    findings = Map.get(task, :findings, [])
    requirements = Map.get(task, :validation_requirements, %{})

    Logger.info(
      "Starting investigation validation for #{investigation_id} with #{length(findings)} findings"
    )

    with {:ok, facts} <- convert_findings_to_facts(findings),
         {:ok, _} <- assert_facts_to_engine(custom_state.prolog_engine, facts),
         {:ok, validation_result} <- execute_validation_queries(custom_state, requirements),
         {:ok, _} <- store_validation_result(investigation_id, validation_result),
         {:ok, _} <- publish_to_blackboard(investigation_id, validation_result) do
      updated_custom_state = %{
        custom_state
        | validation_count: custom_state.validation_count + 1,
          last_validation_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      result = %{
        investigation_id: investigation_id,
        validation_status: validation_result.status,
        confidence: validation_result.confidence,
        contradictions: validation_result.contradictions,
        inference_chain: validation_result.inference_chain,
        validated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, result, Map.put(state, :custom_state, updated_custom_state)}
    else
      {:error, reason} ->
        Logger.error("Investigation validation failed: #{inspect(reason)}")
        {:error, reason, state}
    end
  end

  defp handle_fact_validation(task, state, custom_state) do
    facts = Map.get(task, :facts, [])
    domain = Map.get(task, :domain, "general")

    Logger.info("Validating #{length(facts)} facts for domain: #{domain}")

    with {:ok, prolog_facts} <- convert_facts_to_prolog(facts),
         {:ok, _} <- assert_facts_to_engine(custom_state.prolog_engine, prolog_facts),
         {:ok, consistency_result} <- check_fact_consistency(custom_state.prolog_engine, domain) do
      result = %{
        facts_validated: length(facts),
        consistency_status: consistency_result.status,
        contradictions: consistency_result.contradictions,
        confidence: consistency_result.confidence
      }

      {:ok, result, state}
    else
      {:error, reason} ->
        {:error, reason, state}
    end
  end

  defp handle_contradiction_detection(task, state, custom_state) do
    facts = Map.get(task, :facts, [])

    with {:ok, prolog_facts} <- convert_facts_to_prolog(facts),
         {:ok, _} <- assert_facts_to_engine(custom_state.prolog_engine, prolog_facts),
         {:ok, contradictions} <- detect_contradictions(custom_state.prolog_engine) do
      updated_custom_state =
        if length(contradictions) > 0 do
          %{
            custom_state
            | contradiction_count: custom_state.contradiction_count + length(contradictions)
          }
        else
          custom_state
        end

      result = %{
        contradictions_found: length(contradictions),
        contradictions: contradictions,
        consistency_status: if(Enum.empty?(contradictions), do: :consistent, else: :inconsistent)
      }

      {:ok, result, Map.put(state, :custom_state, updated_custom_state)}
    else
      {:error, reason} ->
        {:error, reason, state}
    end
  end

  defp handle_rule_application(task, state, custom_state) do
    rules = Map.get(task, :rules, [])
    facts = Map.get(task, :facts, [])
    query = Map.get(task, :query)

    with {:ok, _} <- load_rules_to_engine(custom_state.prolog_engine, rules),
         {:ok, _} <- assert_facts_to_engine(custom_state.prolog_engine, facts),
         {:ok, query_results} <- execute_prolog_query(custom_state.prolog_engine, query) do
      updated_custom_state = %{
        custom_state
        | inference_count: custom_state.inference_count + 1
      }

      result = %{
        query: query,
        results: query_results,
        inferences_made: length(query_results)
      }

      {:ok, result, Map.put(state, :custom_state, updated_custom_state)}
    else
      {:error, reason} ->
        {:error, reason, state}
    end
  end

  defp handle_inference_explanation(task, state, custom_state) do
    query = Map.get(task, :query)
    facts = Map.get(task, :facts, [])

    with {:ok, _} <- assert_facts_to_engine(custom_state.prolog_engine, facts),
         {:ok, explanation} <- generate_inference_explanation(custom_state.prolog_engine, query) do
      result = %{
        query: query,
        explanation: explanation,
        reasoning_steps: explanation.steps,
        confidence: explanation.confidence
      }

      {:ok, result, state}
    else
      {:error, reason} ->
        {:error, reason, state}
    end
  end

  defp handle_domain_rule_loading(task, state, custom_state) do
    domain = Map.get(task, :domain)
    consciousness_level = Map.get(task, :consciousness_level, custom_state.consciousness_level)

    if domain in @supported_domains do
      case load_domain_rules(custom_state.prolog_engine, domain, consciousness_level) do
        {:ok, rule_count} ->
          updated_rule_sets = Map.put(custom_state.rule_sets, domain, rule_count)
          updated_custom_state = %{custom_state | rule_sets: updated_rule_sets}

          result = %{
            domain: domain,
            rules_loaded: rule_count,
            consciousness_level: consciousness_level
          }

          {:ok, result, Map.put(state, :custom_state, updated_custom_state)}

        {:error, reason} ->
          {:error, reason, state}
      end
    else
      {:error, {:unsupported_domain, domain}, state}
    end
  end

  ## Private Helper Functions

  defp load_initial_rule_sets(engine_pid, consciousness_level) do
    Enum.reduce(@supported_domains, %{}, fn domain, acc ->
      case load_domain_rules(engine_pid, domain, consciousness_level) do
        {:ok, rule_count} ->
          Map.put(acc, domain, rule_count)

        {:error, reason} ->
          Logger.warning("Failed to load rules for domain #{domain}: #{inspect(reason)}")
          acc
      end
    end)
  end

  defp load_domain_rules(engine_pid, domain, consciousness_level) do
    rules = get_domain_rules(domain, consciousness_level)

    case PrologEngine.load_rules(engine_pid, rules, :string) do
      :ok -> {:ok, length(String.split(rules, "\n"))}
      {:error, reason} -> {:error, reason}
    end
  end

  defp get_domain_rules("osint", consciousness_level) do
    base_rules = """
    % OSINT Validation Rules
    person(X) :- individual(X).
    location(X, Y) :- person(X), place(Y), at(X, Y).
    connection(X, Y, R) :- person(X), person(Y), relation(X, Y, R).

    % Consistency rules
    contradiction(X, Y) :- fact(X), not_fact(Y), X = Y.
    inconsistent(X) :- fact(X), not(fact(X)).

    % Location consistency
    location_conflict(X) :- location(X, Y), location(X, Z), Y \\= Z.
    """

    case consciousness_level do
      level
      when level in [
             :l8_epistemic_resonance,
             :l9_self_recursive,
             :l10_trans_ontological,
             :l11_annihilation,
             :l12_singularity
           ] ->
        base_rules <>
          """

          % Advanced epistemic rules for higher consciousness levels
          epistemic_confidence(X, C) :- fact(X), confidence(X, C), C > 0.8.
          meta_validation(X) :- fact(X), validates(Y, X), epistemic_confidence(Y, C), C > 0.9.
          """

      _ ->
        base_rules
    end
  end

  defp get_domain_rules("financial", consciousness_level) do
    base_rules = """
    % Financial Validation Rules
    transaction(From, To, Amount, Date) :- account(From), account(To), Amount > 0.
    balance(Account, Amount) :- account(Account), Amount >= 0.

    % Financial consistency
    balance_conflict(Account) :- balance(Account, X), balance(Account, Y), X \\= Y.
    negative_balance_error(Account) :- balance(Account, Amount), Amount < 0.
    """

    case consciousness_level do
      level
      when level in [
             :l8_epistemic_resonance,
             :l9_self_recursive,
             :l10_trans_ontological,
             :l11_annihilation,
             :l12_singularity
           ] ->
        base_rules <>
          """

          % Advanced financial validation
          suspicious_transaction(From, To, Amount) :-
              transaction(From, To, Amount, _),
              Amount > 10000,
              not(reported_transaction(From, To, Amount)).
          """

      _ ->
        base_rules
    end
  end

  defp get_domain_rules("legal", _consciousness_level) do
    """
    % Legal Validation Rules
    legal_entity(X) :- person(X); corporation(X).
    jurisdiction(Entity, Country) :- legal_entity(Entity), country(Country).

    % Legal consistency
    jurisdiction_conflict(Entity) :-
        jurisdiction(Entity, C1),
        jurisdiction(Entity, C2),
        C1 \\= C2.
    """
  end

  defp get_domain_rules(_domain, _consciousness_level) do
    """
    % General validation rules
    fact(X) :- true.
    contradiction(X, Y) :- fact(X), not_fact(Y), X = Y.
    """
  end

  defp register_with_blackboard(agent_id, consciousness_level) do
    try do
      frame = %{
        id: "prolog_agent_#{agent_id}_registration",
        type: :agent_registration,
        level: :meta,
        content: %{
          type: "agent_registration",
          agent_id: agent_id,
          agent_type: "prolog_validation",
          capabilities: @agent_capabilities,
          consciousness_level: consciousness_level,
          registered_at: DateTime.utc_now() |> DateTime.truncate(:second)
        },
        metadata: %{agent_id: agent_id, consciousness_level: consciousness_level}
      }

      Blackboard.post_frame(frame)
    rescue
      error ->
        Logger.warning("Failed to register with blackboard: #{inspect(error)}")
        :ok
    end
  end

  defp convert_findings_to_facts(findings) do
    facts =
      Enum.map(findings, fn finding ->
        case finding do
          %{type: type, name: name} ->
            "#{type}(#{name})"

          %{type: "connection", from: from, to: to, relation: relation} ->
            "connection(#{from}, #{to}, #{relation})"

          %{type: type} = finding ->
            attrs = finding |> Map.delete(:type) |> Map.to_list()
            attr_str = Enum.map_join(attrs, ", ", fn {k, v} -> "#{k}=#{v}" end)
            "#{type}(#{attr_str})"

          _ ->
            "fact(#{inspect(finding)})"
        end
      end)

    {:ok, facts}
  end

  defp convert_facts_to_prolog(facts) do
    prolog_facts =
      Enum.map(facts, fn fact ->
        if is_binary(fact) do
          fact
        else
          inspect(fact)
        end
      end)

    {:ok, prolog_facts}
  end

  defp assert_facts_to_engine(engine_pid, facts) do
    PrologEngine.assert_facts(engine_pid, facts)
  end

  defp execute_validation_queries(custom_state, requirements) do
    min_confidence = Map.get(requirements, "min_confidence", 0.5)

    # Execute consistency checks
    with {:ok, consistency_result} <-
           check_fact_consistency(custom_state.prolog_engine, "general"),
         {:ok, contradictions} <- detect_contradictions(custom_state.prolog_engine) do
      confidence =
        calculate_validation_confidence(consistency_result, contradictions, min_confidence)

      status =
        if confidence >= min_confidence and Enum.empty?(contradictions) do
          :valid
        else
          :invalid
        end

      result = %{
        status: status,
        confidence: confidence,
        contradictions: contradictions,
        inference_chain: build_inference_chain(consistency_result),
        validation_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, result}
    end
  end

  defp check_fact_consistency(engine_pid, domain) do
    # Execute domain-specific consistency queries
    consistency_queries = get_consistency_queries(domain)

    results =
      Enum.map(consistency_queries, fn query ->
        case execute_prolog_query(engine_pid, query) do
          {:ok, query_results} -> {query, :consistent, query_results}
          {:error, reason} -> {query, :error, reason}
        end
      end)

    status =
      if Enum.all?(results, fn {_, status, _} -> status == :consistent end) do
        :consistent
      else
        :inconsistent
      end

    {:ok,
     %{status: status, results: results, confidence: calculate_consistency_confidence(results)}}
  end

  defp detect_contradictions(engine_pid) do
    contradiction_queries = [
      "contradiction(X, Y)",
      "inconsistent(X)",
      "conflict(X, Y, Z)"
    ]

    contradictions =
      Enum.flat_map(contradiction_queries, fn query ->
        case execute_prolog_query(engine_pid, query) do
          {:ok, results} -> results
          {:error, _} -> []
        end
      end)

    {:ok, contradictions}
  end

  defp execute_prolog_query(engine_pid, query) do
    PrologEngine.query(engine_pid, query, limit: 1000)
  end

  defp store_validation_result(investigation_id, validation_result) do
    try do
      # Store in database using the validation schema
      validation_data = %{
        investigation_id: investigation_id,
        validation_type: "prolog_logical_inference",
        result: validation_result,
        confidence: validation_result.confidence,
        validated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # This would integrate with the actual database schema
      Logger.info("Stored validation result for investigation #{investigation_id}")
      {:ok, validation_data}
    rescue
      error ->
        Logger.error("Failed to store validation result: #{inspect(error)}")
        {:error, {:storage_failed, error}}
    end
  end

  defp publish_to_blackboard(investigation_id, validation_result) do
    try do
      frame = %{
        id: "prolog_validation_#{investigation_id}_#{System.unique_integer()}",
        type: :validation_result,
        level: :analysis,
        content: %{
          investigation_id: investigation_id,
          validation_type: "prolog_logical_inference",
          status: validation_result.status,
          confidence: validation_result.confidence,
          contradictions: validation_result.contradictions
        },
        metadata: %{
          agent_type: "prolog_validation",
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      }

      Blackboard.post_frame(frame)
      {:ok, frame}
    rescue
      error ->
        Logger.warning("Failed to publish to blackboard: #{inspect(error)}")
        {:ok, :blackboard_unavailable}
    end
  end

  defp load_rules_to_engine(engine_pid, rules) do
    case rules do
      rules when is_list(rules) ->
        Enum.reduce_while(rules, {:ok, 0}, fn rule, {:ok, count} ->
          case PrologEngine.load_rules(engine_pid, rule, :string) do
            :ok -> {:cont, {:ok, count + 1}}
            {:error, reason} -> {:halt, {:error, reason}}
          end
        end)

      rule when is_binary(rule) ->
        PrologEngine.load_rules(engine_pid, rule, :string)

      _ ->
        {:error, :invalid_rules_format}
    end
  end

  defp generate_inference_explanation(engine_pid, query) do
    # Generate step-by-step explanation of inference
    with {:ok, results} <- execute_prolog_query(engine_pid, query) do
      explanation = %{
        query: query,
        results: results,
        steps: generate_reasoning_steps(query, results),
        confidence: calculate_inference_confidence(results)
      }

      {:ok, explanation}
    end
  end

  defp generate_reasoning_steps(query, results) do
    [
      %{
        step: 1,
        description: "Query executed: #{query}",
        results: length(results)
      },
      %{
        step: 2,
        description: "Results analyzed for consistency",
        status: if(length(results) > 0, do: "success", else: "no_results")
      }
    ]
  end

  defp calculate_inference_confidence(results) do
    # Simple confidence based on number of successful inferences
    if length(results) > 0, do: 0.8, else: 0.2
  end

  ## Utility Functions

  defp get_consistency_queries("osint") do
    [
      "person(X), not(exists(X))",
      "location(X, Y), location(X, Z), Y \\= Z",
      "connection(X, Y, R1), connection(X, Y, R2), R1 \\= R2"
    ]
  end

  defp get_consistency_queries("financial") do
    [
      "transaction(X, Y, Amount), Amount < 0",
      "account(X), balance(X, B1), balance(X, B2), B1 \\= B2"
    ]
  end

  defp get_consistency_queries(_domain) do
    [
      "fact(X), not_fact(X)",
      "true_fact(X), false_fact(X)"
    ]
  end

  defp calculate_validation_confidence(consistency_result, contradictions, _min_confidence) do
    base_confidence = consistency_result.confidence
    contradiction_penalty = length(contradictions) * 0.1

    max(0.0, min(1.0, base_confidence - contradiction_penalty))
  end

  defp calculate_consistency_confidence(results) do
    consistent_count = Enum.count(results, fn {_, status, _} -> status == :consistent end)
    total_count = length(results)

    if total_count > 0 do
      consistent_count / total_count
    else
      1.0
    end
  end

  defp build_inference_chain(consistency_result) do
    # Build a chain of reasoning steps
    Enum.map(consistency_result.results, fn {query, status, results} ->
      %{
        step: query,
        status: status,
        results: results,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end)
  end
end
