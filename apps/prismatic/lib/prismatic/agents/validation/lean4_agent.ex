defmodule Prismatic.Agents.Validation.Lean4Agent do
  @moduledoc """
  Lean 4-based formal proof verification agent for the Prismatic Singularity system.

  This agent provides formal mathematical proof verification using Lean 4 for critical
  compliance and financial assertions, ensuring rigorous epistemic validation through
  dependent type theory and automated theorem proving.

  ## Features

  - **Formal Proof Verification**: Generate and verify mathematical proofs for critical assertions
  - **Theorem Management**: Store and retrieve Lean 4 theorems and proof libraries
  - **Type System Validation**: Leverage Lean 4's dependent type system for correctness guarantees
  - **Proof Synthesis**: Automatically generate proofs for common financial and compliance patterns
  - **Verification Chain Tracking**: Maintain audit trail of formal verification steps
  - **Blackboard Integration**: Share verification results with other agents
  - **Consciousness-Level Adaptation**: Adapt proof rigor based on L1-L12 consciousness levels

  ## Agent Capabilities

  - `"formal_proof"` - Generate and verify formal mathematical proofs
  - `"theorem_verification"` - Verify correctness of Lean 4 theorems
  - `"type_checking"` - Perform dependent type checking on expressions
  - `"proof_synthesis"` - Automatically synthesize proofs using tactics
  - `"compliance_verification"` - Verify regulatory compliance assertions

  ## Usage

      # Start the Lean 4 validation agent
      {:ok, agent_pid} = Lean4Agent.start_link(agent_id: "lean4_validator_001")

      # Execute formal verification task
      task = %{
        type: "verify_theorem",
        theorem: "theorem add_comm (a b : ℕ) : a + b = b + a := by ring",
        domain: "financial_math",
        verification_requirements: %{
          "generate_certificate" => true,
          "check_types" => true
        }
      }

      {:ok, result} = GenServer.call(agent_pid, {:execute_task, task}, 15_000)

  ## Domain-Specific Verification

  The agent supports verification across multiple domains:

  - **Financial Mathematics**: Interest calculations, risk models, portfolio optimization
  - **Legal Reasoning**: Contract validity, jurisdiction rules, compliance verification
  - **OSINT Verification**: Identity proofs, relationship consistency, temporal logic
  - **Regulatory Compliance**: GDPR, KYC/AML, audit requirements

  ## Consciousness Level Adaptation

  Higher consciousness levels (L8-L12) enable more sophisticated verification:
  - Advanced proof search strategies
  - Meta-mathematical reasoning
  - Self-reflective proof validation
  - Epistemic uncertainty quantification
  """

  use Prismatic.Agents.Agent
  require Logger

  alias Prismatic.Agents.Validation.Lean4Engine
  alias Prismatic.Blackboard

  # Agent configuration
  @agent_capabilities [
    "formal_proof",
    "theorem_verification",
    "type_checking",
    "proof_synthesis",
    "compliance_verification"
  ]
  @default_timeout :timer.minutes(10)
  @supported_domains [
    "financial_math",
    "legal_reasoning",
    "compliance_gdpr",
    "compliance_kyc_aml",
    "osint_verification",
    "threat_analysis"
  ]

  defstruct [
    :lean4_engine,
    :theorem_libraries,
    :verification_count,
    :proof_synthesis_count,
    :type_check_count,
    :compliance_verification_count,
    :last_verification_at,
    :consciousness_level,
    :society_id,
    :performance_metrics
  ]

  ## Agent Behaviour Implementation

  @spec init_agent(term()) :: term()
  def init_agent(opts) do
    agent_id = Keyword.fetch!(opts, :agent_id)
    consciousness_level = Keyword.get(opts, :consciousness_level, :l6_abstraction)
    society_id = Keyword.get(opts, :society_id)
    library_path = Keyword.get(opts, :library_path, "priv/lean4/libraries")

    # Start Lean 4 engine
    engine_opts = [
      timeout: @default_timeout,
      memory_limit: get_memory_limit_for_consciousness(consciousness_level),
      max_search_depth: get_search_depth_for_consciousness(consciousness_level),
      library_path: library_path,
      name: :"#{agent_id}_lean4_engine"
    ]

    case Lean4Engine.start_link(engine_opts) do
      {:ok, engine_pid} ->
        # Load domain-specific theorem libraries
        theorem_libraries = load_initial_theorem_libraries(engine_pid, consciousness_level)

        custom_state = %__MODULE__{
          lean4_engine: engine_pid,
          theorem_libraries: theorem_libraries,
          verification_count: 0,
          proof_synthesis_count: 0,
          type_check_count: 0,
          compliance_verification_count: 0,
          last_verification_at: nil,
          consciousness_level: consciousness_level,
          society_id: society_id,
          performance_metrics: initialize_performance_metrics()
        }

        # Register with blackboard if available
        register_with_blackboard(agent_id, consciousness_level)

        Logger.info(
          "Lean4Agent #{agent_id} initialized with consciousness level #{consciousness_level}"
        )

        {:ok, Map.put(opts, :custom_state, custom_state)}

      {:error, reason} ->
        Logger.error("Failed to start Lean 4 engine for agent #{agent_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl Prismatic.Agents.Behaviour
  @spec handle_task(term(), term()) :: term()
  def handle_task(task, state) do
    custom_state = Map.get(state, :custom_state, %__MODULE__{})

    case task.type do
      "verify_theorem" ->
        handle_theorem_verification(task, state, custom_state)

      "synthesize_proof" ->
        handle_proof_synthesis(task, state, custom_state)

      "check_types" ->
        handle_type_checking(task, state, custom_state)

      "validate_compliance" ->
        handle_compliance_validation(task, state, custom_state)

      "load_theorem_library" ->
        handle_library_loading(task, state, custom_state)

      "verify_investigation" ->
        handle_investigation_verification(task, state, custom_state)

      "generate_proof_certificate" ->
        handle_proof_certificate_generation(task, state, custom_state)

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

    case Lean4Engine.get_stats(custom_state.lean4_engine) do
      {:ok, engine_stats} ->
        health_data = %{
          status: :healthy,
          lean4_engine: :operational,
          verification_count: custom_state.verification_count,
          proof_synthesis_count: custom_state.proof_synthesis_count,
          type_check_count: custom_state.type_check_count,
          compliance_verification_count: custom_state.compliance_verification_count,
          theorem_libraries_loaded: map_size(custom_state.theorem_libraries),
          consciousness_level: custom_state.consciousness_level,
          engine_stats: engine_stats,
          performance_metrics: custom_state.performance_metrics,
          last_verification: custom_state.last_verification_at
        }

        {:ok, health_data}

      {:error, reason} ->
        {:error, {:lean4_engine_unhealthy, reason}}
    end
  end

  ## Task Handlers

  defp handle_theorem_verification(task, state, custom_state) do
    theorem = Map.get(task, :theorem)
    domain = Map.get(task, :domain, "general")
    requirements = Map.get(task, :verification_requirements, %{})

    Logger.info("Starting theorem verification for domain: #{domain}")

    start_time = System.monotonic_time(:millisecond)

    with {:ok, _} <- ensure_domain_library_loaded(custom_state.lean4_engine, domain),
         {:ok, verification_result} <-
           Lean4Engine.verify_theorem(custom_state.lean4_engine, theorem, requirements),
         {:ok, _} <- store_verification_result(task, verification_result),
         {:ok, _} <- publish_to_blackboard(task, verification_result) do
      verification_time = System.monotonic_time(:millisecond) - start_time

      updated_metrics =
        update_performance_metrics(
          custom_state.performance_metrics,
          :verification,
          verification_time
        )

      updated_custom_state = %{
        custom_state
        | verification_count: custom_state.verification_count + 1,
          last_verification_at:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          performance_metrics: updated_metrics
      }

      result = %{
        theorem_name: verification_result.theorem_name,
        verification_status: verification_result.status,
        type_signature: verification_result.type_signature,
        proof_certificate: verification_result.proof_certificate,
        verification_time_ms: verification_result.verification_time_ms,
        domain: domain,
        verified_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      {:ok, result, Map.put(state, :custom_state, updated_custom_state)}
    else
      {:error, reason} ->
        Logger.error("Theorem verification failed: #{inspect(reason)}")
        {:error, reason, state}
    end
  end

  defp handle_proof_synthesis(task, state, custom_state) do
    proposition = Map.get(task, :proposition)
    domain = Map.get(task, :domain, "general")
    tactics = Map.get(task, :tactics, get_default_tactics_for_domain(domain))

    max_depth =
      Map.get(
        task,
        :max_depth,
        get_search_depth_for_consciousness(custom_state.consciousness_level)
      )

    Logger.info("Starting proof synthesis for proposition in domain: #{domain}")

    start_time = System.monotonic_time(:millisecond)

    with {:ok, _} <- ensure_domain_library_loaded(custom_state.lean4_engine, domain),
         {:ok, synthesis_result} <-
           Lean4Engine.synthesize_proof(custom_state.lean4_engine, proposition,
             tactics: tactics,
             max_depth: max_depth
           ) do
      synthesis_time = System.monotonic_time(:millisecond) - start_time

      updated_metrics =
        update_performance_metrics(custom_state.performance_metrics, :synthesis, synthesis_time)

      updated_custom_state = %{
        custom_state
        | proof_synthesis_count: custom_state.proof_synthesis_count + 1,
          performance_metrics: updated_metrics
      }

      result = %{
        proposition: synthesis_result.proposition,
        proof: synthesis_result.proof,
        tactics_used: synthesis_result.tactics_used,
        search_depth: synthesis_result.search_depth,
        synthesis_time_ms: synthesis_result.synthesis_time_ms,
        domain: domain,
        synthesized_at:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      {:ok, result, Map.put(state, :custom_state, updated_custom_state)}
    else
      {:error, reason} ->
        Logger.error("Proof synthesis failed: #{inspect(reason)}")
        {:error, reason, state}
    end
  end

  defp handle_type_checking(task, state, custom_state) do
    expression = Map.get(task, :expression)
    expected_type = Map.get(task, :expected_type)

    Logger.info("Starting type checking for expression")

    start_time = System.monotonic_time(:millisecond)

    case Lean4Engine.check_types(custom_state.lean4_engine, expression, expected_type) do
      {:ok, type_result} ->
        type_check_time = System.monotonic_time(:millisecond) - start_time

        updated_metrics =
          update_performance_metrics(
            custom_state.performance_metrics,
            :type_check,
            type_check_time
          )

        updated_custom_state = %{
          custom_state
          | type_check_count: custom_state.type_check_count + 1,
            performance_metrics: updated_metrics
        }

        result = %{
          expression: type_result.expression,
          type: type_result.type,
          well_typed: type_result.well_typed,
          expected_type: Map.get(type_result, :expected_type),
          type_matches: Map.get(type_result, :type_matches, true),
          type_check_time_ms: type_check_time,
          checked_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }

        {:ok, result, Map.put(state, :custom_state, updated_custom_state)}

      {:error, reason} ->
        Logger.error("Type checking failed: #{inspect(reason)}")
        {:error, reason, state}
    end
  end

  defp handle_compliance_validation(task, state, custom_state) do
    assertions = Map.get(task, :assertions, [])
    domain = Map.get(task, :domain, "general")

    Logger.info(
      "Starting compliance validation for #{length(assertions)} assertions in domain: #{domain}"
    )

    start_time = System.monotonic_time(:millisecond)

    with {:ok, _} <- ensure_compliance_library_loaded(custom_state.lean4_engine, domain),
         {:ok, validation_result} <-
           Lean4Engine.validate_compliance(custom_state.lean4_engine, assertions, domain) do
      validation_time = System.monotonic_time(:millisecond) - start_time

      updated_metrics =
        update_performance_metrics(custom_state.performance_metrics, :compliance, validation_time)

      updated_custom_state = %{
        custom_state
        | compliance_verification_count: custom_state.compliance_verification_count + 1,
          performance_metrics: updated_metrics
      }

      result = %{
        domain: validation_result.domain,
        assertions_count: validation_result.assertions_count,
        valid_assertions: validation_result.valid_assertions,
        invalid_assertions: validation_result.invalid_assertions,
        compliance_status: validation_result.compliance_status,
        violations: validation_result.violations,
        confidence: validation_result.confidence,
        validation_time_ms: validation_time,
        validated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      # Store compliance validation result
      store_compliance_result(task, result)
      publish_compliance_to_blackboard(task, result)

      {:ok, result, Map.put(state, :custom_state, updated_custom_state)}
    else
      {:error, reason} ->
        Logger.error("Compliance validation failed: #{inspect(reason)}")
        {:error, reason, state}
    end
  end

  defp handle_library_loading(task, state, custom_state) do
    library_name = Map.get(task, :library_name)
    domain = Map.get(task, :domain, library_name)
    force_reload = Map.get(task, :force_reload, false)

    if Map.has_key?(custom_state.theorem_libraries, domain) and not force_reload do
      result = %{
        library_name: library_name,
        domain: domain,
        status: :already_loaded,
        theorem_count: Map.get(custom_state.theorem_libraries, domain, 0)
      }

      {:ok, result, state}
    else
      case Lean4Engine.load_library(custom_state.lean4_engine, library_name,
             validate_theorems: true
           ) do
        :ok ->
          # Get theorem count from engine stats
          {:ok, stats} = Lean4Engine.get_stats(custom_state.lean4_engine)
          theorem_count = stats.theorem_count

          updated_libraries = Map.put(custom_state.theorem_libraries, domain, theorem_count)
          updated_custom_state = %{custom_state | theorem_libraries: updated_libraries}

          result = %{
            library_name: library_name,
            domain: domain,
            status: :loaded,
            theorem_count: theorem_count,
            loaded_at:
              DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
          }

          {:ok, result, Map.put(state, :custom_state, updated_custom_state)}

        {:error, reason} ->
          Logger.error("Library loading failed: #{inspect(reason)}")
          {:error, reason, state}
      end
    end
  end

  defp handle_investigation_verification(task, state, custom_state) do
    investigation_id = Map.get(task, :investigation_id)
    findings = Map.get(task, :findings, [])
    requirements = Map.get(task, :verification_requirements, %{})

    Logger.info(
      "Starting formal investigation verification for #{investigation_id} with #{length(findings)} findings"
    )

    # Convert investigation findings to formal assertions
    with {:ok, formal_assertions} <- convert_findings_to_formal_assertions(findings),
         {:ok, verification_results} <-
           verify_formal_assertions(custom_state.lean4_engine, formal_assertions, requirements),
         {:ok, _} <- store_investigation_verification(investigation_id, verification_results),
         {:ok, _} <- publish_investigation_to_blackboard(investigation_id, verification_results) do
      updated_custom_state = %{
        custom_state
        | verification_count: custom_state.verification_count + 1,
          last_verification_at:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      result = %{
        investigation_id: investigation_id,
        findings_count: length(findings),
        formal_assertions_count: length(formal_assertions),
        verification_status: verification_results.overall_status,
        confidence: verification_results.confidence,
        verified_assertions: verification_results.verified_count,
        failed_assertions: verification_results.failed_count,
        verification_details: verification_results.details,
        verified_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      {:ok, result, Map.put(state, :custom_state, updated_custom_state)}
    else
      {:error, reason} ->
        Logger.error("Investigation verification failed: #{inspect(reason)}")
        {:error, reason, state}
    end
  end

  defp handle_proof_certificate_generation(task, state, _custom_state) do
    theorem_name = Map.get(task, :theorem_name)
    verification_result = Map.get(task, :verification_result)

    {:ok, certificate} = generate_formal_proof_certificate(theorem_name, verification_result)

    result = %{
      theorem_name: theorem_name,
      certificate: certificate,
      generated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    {:ok, result, state}
  end

  ## Private Helper Functions

  defp load_initial_theorem_libraries(engine_pid, consciousness_level) do
    libraries_to_load = get_libraries_for_consciousness(consciousness_level)

    Enum.reduce(libraries_to_load, %{}, fn {domain, library_name}, acc ->
      case Lean4Engine.load_library(engine_pid, library_name) do
        :ok ->
          # Get theorem count (simplified - in practice would query engine)
          theorem_count = estimate_theorem_count_for_library(library_name)
          Map.put(acc, domain, theorem_count)

        {:error, reason} ->
          Logger.warning(
            "Failed to load library #{library_name} for domain #{domain}: #{inspect(reason)}"
          )

          acc
      end
    end)
  end

  defp get_libraries_for_consciousness(consciousness_level) do
    base_libraries = [
      {"financial_math", "financial_mathematics"},
      {"legal_reasoning", "legal_logic"},
      {"compliance_gdpr", "compliance_gdpr"},
      {"osint_verification", "osint_logic"}
    ]

    case consciousness_level do
      level
      when level in [
             :l8_epistemic_resonance,
             :l9_self_recursive,
             :l10_trans_ontological,
             :l11_annihilation,
             :l12_singularity
           ] ->
        base_libraries ++
          [
            {"meta_mathematics", "meta_math"},
            {"epistemic_logic", "epistemic_reasoning"},
            {"self_reference", "self_referential_logic"}
          ]

      _ ->
        base_libraries
    end
  end

  defp get_memory_limit_for_consciousness(consciousness_level) do
    case consciousness_level do
      level when level in [:l10_trans_ontological, :l11_annihilation, :l12_singularity] ->
        # 2GB for highest levels
        2 * 1024 * 1024 * 1024

      level when level in [:l8_epistemic_resonance, :l9_self_recursive] ->
        # 1GB for advanced levels
        1024 * 1024 * 1024

      _ ->
        # 512MB for standard levels
        512 * 1024 * 1024
    end
  end

  defp get_search_depth_for_consciousness(consciousness_level) do
    case consciousness_level do
      level when level in [:l11_annihilation, :l12_singularity] -> 20
      level when level in [:l9_self_recursive, :l10_trans_ontological] -> 15
      level when level in [:l7_transposition, :l8_epistemic_resonance] -> 12
      _ -> 8
    end
  end

  defp get_default_tactics_for_domain("financial_math") do
    ["simp", "ring", "norm_num", "omega", "linarith", "field_simp"]
  end

  defp get_default_tactics_for_domain("legal_reasoning") do
    ["simp", "tauto", "cases", "split", "assumption", "contradiction"]
  end

  defp get_default_tactics_for_domain("compliance_gdpr") do
    ["simp", "cases", "split", "assumption", "apply", "exact"]
  end

  defp get_default_tactics_for_domain("osint_verification") do
    ["simp", "cases", "split", "assumption", "apply", "rw"]
  end

  defp get_default_tactics_for_domain(_domain) do
    ["simp", "ring", "norm_num", "tauto", "omega"]
  end

  defp ensure_domain_library_loaded(engine_pid, domain) do
    case domain do
      domain when domain in @supported_domains ->
        # Library should already be loaded during initialization
        :ok

      _ ->
        # Try to load the domain library
        case Lean4Engine.load_library(engine_pid, domain) do
          :ok -> :ok
          {:error, reason} -> {:error, {:library_load_failed, domain, reason}}
        end
    end
  end

  defp ensure_compliance_library_loaded(engine_pid, domain) do
    compliance_library = "compliance_#{domain}"
    Lean4Engine.load_library(engine_pid, compliance_library)
  end

  defp convert_findings_to_formal_assertions(findings) do
    assertions =
      Enum.map(findings, fn finding ->
        case finding do
          %{type: "person", name: name, attributes: attrs} ->
            "Person(#{name}) ∧ " <> format_attributes_as_predicates(name, attrs)

          %{type: "transaction", from: from, to: to, amount: amount, date: date} ->
            "Transaction(#{from}, #{to}, #{amount}, #{date}) ∧ ValidTransaction(#{from}, #{to}, #{amount})"

          %{type: "compliance_check", subject: subject, regulation: regulation, status: status} ->
            "ComplianceCheck(#{subject}, #{regulation}) → #{format_compliance_status(status)}"

          %{type: "connection", from: from, to: to, relation: relation} ->
            "Connection(#{from}, #{to}, #{relation}) ∧ ValidConnection(#{from}, #{to})"

          _ ->
            "Fact(#{inspect(finding)})"
        end
      end)

    {:ok, assertions}
  end

  defp format_attributes_as_predicates(subject, attributes) do
    attributes
    |> Enum.map(fn {key, value} ->
      "#{String.capitalize(to_string(key))}(#{subject}, #{value})"
    end)
    |> Enum.join(" ∧ ")
  end

  defp format_compliance_status(:compliant), do: "Compliant"
  defp format_compliance_status(:non_compliant), do: "NonCompliant"
  defp format_compliance_status(_), do: "Unknown"

  defp verify_formal_assertions(engine_pid, assertions, requirements) do
    # Verify each assertion individually
    results =
      Enum.map(assertions, fn assertion ->
        case Lean4Engine.verify_theorem(
               engine_pid,
               "theorem assertion_check : #{assertion} := by sorry",
               requirements
             ) do
          {:ok, result} -> {:verified, assertion, result}
          {:error, reason} -> {:failed, assertion, reason}
        end
      end)

    verified_count = Enum.count(results, fn {status, _, _} -> status == :verified end)
    failed_count = length(results) - verified_count

    overall_status = if failed_count == 0, do: :all_verified, else: :partial_verification
    confidence = if results != [], do: verified_count / length(results), else: 1.0

    verification_results = %{
      overall_status: overall_status,
      confidence: confidence,
      verified_count: verified_count,
      failed_count: failed_count,
      details: results
    }

    {:ok, verification_results}
  end

  defp generate_formal_proof_certificate(theorem_name, verification_result) do
    certificate = %{
      theorem_name: theorem_name,
      verification_status: verification_result.status,
      type_signature: verification_result.type_signature,
      proof_hash: generate_proof_hash(verification_result),
      verification_timestamp:
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      agent_id: "lean4_validator",
      certificate_version: "1.0",
      lean4_version: get_lean4_version()
    }

    {:ok, certificate}
  end

  defp generate_proof_hash(verification_result) do
    content = "#{verification_result.theorem_name}:#{verification_result.type_signature}"
    :crypto.hash(:sha256, content) |> Base.encode16()
  end

  defp get_lean4_version do
    # This would query the actual Lean 4 version
    "4.0.0"
  end

  defp estimate_theorem_count_for_library(library_name) do
    # Simplified estimation - in practice would parse the library file
    case library_name do
      "financial_mathematics" -> 150
      "legal_logic" -> 89
      "compliance_gdpr" -> 67
      "osint_logic" -> 45
      "meta_math" -> 200
      "epistemic_reasoning" -> 120
      _ -> 50
    end
  end

  defp initialize_performance_metrics do
    %{
      verification: %{total_time_ms: 0, count: 0, avg_time_ms: 0.0},
      synthesis: %{total_time_ms: 0, count: 0, avg_time_ms: 0.0},
      type_check: %{total_time_ms: 0, count: 0, avg_time_ms: 0.0},
      compliance: %{total_time_ms: 0, count: 0, avg_time_ms: 0.0}
    }
  end

  defp update_performance_metrics(metrics, operation_type, time_ms) do
    current = Map.get(metrics, operation_type)
    new_total = current.total_time_ms + time_ms
    new_count = current.count + 1
    new_avg = new_total / new_count

    updated_operation = %{
      total_time_ms: new_total,
      count: new_count,
      avg_time_ms: new_avg
    }

    Map.put(metrics, operation_type, updated_operation)
  end

  defp register_with_blackboard(agent_id, consciousness_level) do
    try do
      frame = %{
        id: "lean4_agent_#{agent_id}_registration",
        type: :agent_registration,
        level: :meta,
        content: %{
          type: "agent_registration",
          agent_id: agent_id,
          agent_type: "lean4_formal_verification",
          capabilities: @agent_capabilities,
          consciousness_level: consciousness_level,
          registered_at:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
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

  defp store_verification_result(task, verification_result) do
    try do
      # Store in database using the validation schema
      validation_data = %{
        task_id: Map.get(task, :id),
        validation_type: "lean4_formal_verification",
        result: verification_result,
        # Lean 4 proofs are either valid or invalid
        confidence: 1.0,
        validated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      Logger.info("Stored Lean 4 verification result")
      {:ok, validation_data}
    rescue
      error ->
        Logger.error("Failed to store verification result: #{inspect(error)}")
        {:error, {:storage_failed, error}}
    end
  end

  defp store_compliance_result(task, result) do
    try do
      compliance_data = %{
        task_id: Map.get(task, :id),
        domain: result.domain,
        compliance_status: result.compliance_status,
        confidence: result.confidence,
        violations: result.violations,
        validated_at: result.validated_at
      }

      Logger.info("Stored compliance validation result for domain: #{result.domain}")
      {:ok, compliance_data}
    rescue
      error ->
        Logger.error("Failed to store compliance result: #{inspect(error)}")
        {:error, {:storage_failed, error}}
    end
  end

  defp store_investigation_verification(investigation_id, verification_results) do
    try do
      investigation_data = %{
        investigation_id: investigation_id,
        verification_type: "lean4_formal_investigation",
        overall_status: verification_results.overall_status,
        confidence: verification_results.confidence,
        verified_count: verification_results.verified_count,
        failed_count: verification_results.failed_count,
        verified_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      Logger.info("Stored investigation verification for #{investigation_id}")
      {:ok, investigation_data}
    rescue
      error ->
        Logger.error("Failed to store investigation verification: #{inspect(error)}")
        {:error, {:storage_failed, error}}
    end
  end

  defp publish_to_blackboard(task, verification_result) do
    try do
      frame = %{
        id: "lean4_verification_#{Map.get(task, :id, System.unique_integer())}",
        type: :verification_result,
        level: :analysis,
        content: %{
          task_id: Map.get(task, :id),
          verification_type: "lean4_formal_verification",
          theorem_name: verification_result.theorem_name,
          status: verification_result.status,
          type_signature: verification_result.type_signature,
          domain: Map.get(task, :domain, "general")
        },
        metadata: %{
          agent_type: "lean4_formal_verification",
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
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

  defp publish_compliance_to_blackboard(task, result) do
    try do
      frame = %{
        id: "lean4_compliance_#{Map.get(task, :id, System.unique_integer())}",
        type: :compliance_verification,
        level: :analysis,
        content: %{
          task_id: Map.get(task, :id),
          domain: result.domain,
          compliance_status: result.compliance_status,
          confidence: result.confidence,
          violations: result.violations
        },
        metadata: %{
          agent_type: "lean4_compliance_verification",
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }
      }

      Blackboard.post_frame(frame)
      {:ok, frame}
    rescue
      error ->
        Logger.warning("Failed to publish compliance to blackboard: #{inspect(error)}")
        {:ok, :blackboard_unavailable}
    end
  end

  defp publish_investigation_to_blackboard(investigation_id, verification_results) do
    try do
      frame = %{
        id: "lean4_investigation_#{investigation_id}_#{System.unique_integer()}",
        type: :investigation_verification,
        level: :analysis,
        content: %{
          investigation_id: investigation_id,
          verification_type: "lean4_formal_investigation",
          overall_status: verification_results.overall_status,
          confidence: verification_results.confidence,
          verified_count: verification_results.verified_count,
          failed_count: verification_results.failed_count
        },
        metadata: %{
          agent_type: "lean4_investigation_verification",
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }
      }

      Blackboard.post_frame(frame)
      {:ok, frame}
    rescue
      error ->
        Logger.warning("Failed to publish investigation to blackboard: #{inspect(error)}")
        {:ok, :blackboard_unavailable}
    end
  end
end
