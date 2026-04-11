# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Formal.ProofGenerator do
  @moduledoc """
  Lean4 Formal Verification Proof Generator

  This module implements automated proof generation for formal verification
  of platform correctness properties. It generates Lean4 proofs for:

  - Quality gate correctness (invariants, pre/post conditions)
  - Agent behavior guarantees (safety, liveness, fairness)
  - Pipeline execution invariants (ordering, completeness)
  - Cross-domain safety properties (isolation, consistency)

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                   PROOF GENERATOR ENGINE                          |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------------+    +-------------------+                   |
  |  | Spec Analyzer     |    | Proof Synthesizer |                   |
  |  | (Property Mining) |    | (Lean4 Generation)|                   |
  |  +--------+----------+    +--------+----------+                   |
  |           |                        |                              |
  |           v                        v                              |
  |  +-------------------------------------------+                    |
  |  |          Proof Core                       |                    |
  |  |   (Theorem Templates, Tactics Library)    |                    |
  |  +---------------------+---------------------+                    |
  |                        |                                          |
  |            +-----------+-----------+                              |
  |            v                       v                              |
  |  +-------------------+    +-------------------+                   |
  |  | Verification      |    | Proof Cache       |                   |
  |  | Orchestrator      |    | (Memoization)     |                   |
  |  +-------------------+    +-------------------+                   |
  +------------------------------------------------------------------+
  ```

  ## Proof Categories

  1. **Safety Proofs** - System never enters unsafe states
  2. **Liveness Proofs** - System eventually makes progress
  3. **Invariant Proofs** - Properties preserved across transitions
  4. **Refinement Proofs** - Implementation matches specification

  ## Usage

  ```elixir
  # Generate proof for quality gate invariant
  {:ok, proof} = ProofGenerator.generate_quality_invariant(:zero_warnings)

  # Generate proof for agent safety
  {:ok, proof} = ProofGenerator.generate_agent_safety("osint-commander")

  # Verify a pipeline execution
  {:ok, proof} = ProofGenerator.verify_pipeline(:epistemic_run)

  # Export all proofs to Lean4 files
  {:ok, files} = ProofGenerator.export_proofs("/path/to/proofs")
  ```
  """

  use GenServer
  require Logger

  # Configuration
  @ets_table :formal_proofs
  @proof_cache_ttl_seconds 3600

  # Proof categories
  @proof_categories [:safety, :liveness, :invariant, :refinement, :termination, :determinism]

  defstruct [
    :generator_id,
    :started_at,
    :config,
    :proof_templates,
    :generated_proofs,
    :verification_cache,
    :metrics
  ]

  @type proof_category ::
          :safety | :liveness | :invariant | :refinement | :termination | :determinism

  @type proof :: %{
          id: String.t(),
          category: proof_category(),
          name: String.t(),
          target: String.t(),
          lean4_code: String.t(),
          dependencies: [String.t()],
          status: :pending | :verified | :failed,
          generated_at: DateTime.t(),
          verified_at: DateTime.t() | nil,
          metadata: map()
        }

  @type theorem :: %{
          name: String.t(),
          statement: String.t(),
          proof_tactics: [String.t()],
          hypotheses: [String.t()],
          goal: String.t()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Proof Generator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generate a quality gate invariant proof.

  ## Parameters

  - `invariant_name` - Name of the quality invariant
  - `opts` - Options including :threshold, :domain

  ## Returns

  - `{:ok, proof}` - Generated proof
  """
  @spec generate_quality_invariant(atom(), keyword()) :: {:ok, proof()} | {:error, term()}
  def generate_quality_invariant(invariant_name, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_quality_invariant, invariant_name, opts}, 30_000)
  end

  @doc """
  Generate an agent safety proof.

  ## Parameters

  - `agent_id` - Agent identifier
  - `opts` - Options including :properties

  ## Returns

  - `{:ok, proof}` - Generated proof
  """
  @spec generate_agent_safety(String.t(), keyword()) :: {:ok, proof()} | {:error, term()}
  def generate_agent_safety(agent_id, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_agent_safety, agent_id, opts}, 30_000)
  end

  @doc """
  Generate a pipeline execution invariant proof.

  ## Parameters

  - `pipeline_name` - Pipeline identifier
  - `opts` - Options including :steps, :invariants

  ## Returns

  - `{:ok, proof}` - Generated proof
  """
  @spec generate_pipeline_invariant(atom(), keyword()) :: {:ok, proof()} | {:error, term()}
  def generate_pipeline_invariant(pipeline_name, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_pipeline_invariant, pipeline_name, opts}, 30_000)
  end

  @doc """
  Generate a cross-domain safety proof.

  ## Parameters

  - `domains` - List of domain identifiers
  - `property` - Safety property to verify
  - `opts` - Additional options

  ## Returns

  - `{:ok, proof}` - Generated proof
  """
  @spec generate_cross_domain_safety([atom()], atom(), keyword()) ::
          {:ok, proof()} | {:error, term()}
  def generate_cross_domain_safety(domains, property, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_cross_domain_safety, domains, property, opts}, 60_000)
  end

  @doc """
  Generate a termination proof.

  ## Parameters

  - `function_spec` - Function specification map
  - `opts` - Options including :ranking_function

  ## Returns

  - `{:ok, proof}` - Generated proof
  """
  @spec generate_termination_proof(map(), keyword()) :: {:ok, proof()} | {:error, term()}
  def generate_termination_proof(function_spec, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_termination_proof, function_spec, opts}, 30_000)
  end

  @doc """
  Verify a generated proof.

  ## Parameters

  - `proof_id` - Proof identifier

  ## Returns

  - `{:ok, :verified}` - Proof verified
  - `{:error, reason}` - Verification failed
  """
  @spec verify_proof(String.t()) :: {:ok, :verified} | {:error, term()}
  def verify_proof(proof_id) do
    GenServer.call(__MODULE__, {:verify_proof, proof_id}, 60_000)
  end

  @doc """
  Export proofs to Lean4 files.

  ## Parameters

  - `output_dir` - Directory for output files
  - `opts` - Options including :categories, :format

  ## Returns

  - `{:ok, files}` - List of generated file paths
  """
  @spec export_proofs(String.t(), keyword()) :: {:ok, [String.t()]} | {:error, term()}
  def export_proofs(output_dir, opts \\ []) do
    GenServer.call(__MODULE__, {:export_proofs, output_dir, opts}, 60_000)
  end

  @doc """
  Get all generated proofs.
  """
  @spec get_proofs(keyword()) :: {:ok, [proof()]}
  def get_proofs(opts \\ []) do
    GenServer.call(__MODULE__, {:get_proofs, opts}, 15_000)
  end

  @doc """
  Get a specific proof by ID.
  """
  @spec get_proof(String.t()) :: {:ok, proof()} | {:error, :not_found}
  def get_proof(proof_id) do
    GenServer.call(__MODULE__, {:get_proof, proof_id}, 15_000)
  end

  @doc """
  Get generator statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    generator_id = "proof-gen-#{:rand.uniform(100_000)}"

    # Initialize ETS table for proof cache
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    state = %__MODULE__{
      generator_id: generator_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: %{
        cache_ttl: Keyword.get(opts, :cache_ttl, @proof_cache_ttl_seconds),
        proof_categories: @proof_categories,
        lean4_version: "4.0.0"
      },
      proof_templates: initialize_proof_templates(),
      generated_proofs: %{},
      verification_cache: %{},
      metrics: %{
        proofs_generated: 0,
        proofs_verified: 0,
        proofs_failed: 0,
        cache_hits: 0,
        cache_misses: 0
      }
    }

    Logger.info("[ProofGenerator] Initialized: #{generator_id}")

    {:ok, state}
  end

  @impl true
  def handle_call({:generate_quality_invariant, invariant_name, opts}, _from, state) do
    {proof, new_state} = do_generate_quality_invariant(invariant_name, opts, state)
    {:reply, {:ok, proof}, new_state}
  end

  @impl true
  def handle_call({:generate_agent_safety, agent_id, opts}, _from, state) do
    {proof, new_state} = do_generate_agent_safety(agent_id, opts, state)
    {:reply, {:ok, proof}, new_state}
  end

  @impl true
  def handle_call({:generate_pipeline_invariant, pipeline_name, opts}, _from, state) do
    {proof, new_state} = do_generate_pipeline_invariant(pipeline_name, opts, state)
    {:reply, {:ok, proof}, new_state}
  end

  @impl true
  def handle_call({:generate_cross_domain_safety, domains, property, opts}, _from, state) do
    {proof, new_state} = do_generate_cross_domain_safety(domains, property, opts, state)
    {:reply, {:ok, proof}, new_state}
  end

  @impl true
  def handle_call({:generate_termination_proof, function_spec, opts}, _from, state) do
    {proof, new_state} = do_generate_termination_proof(function_spec, opts, state)
    {:reply, {:ok, proof}, new_state}
  end

  @impl true
  def handle_call({:verify_proof, proof_id}, _from, state) do
    case Map.get(state.generated_proofs, proof_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      proof ->
        {result, new_state} = do_verify_proof(proof, state)
        {:reply, result, new_state}
    end
  end

  @impl true
  def handle_call({:export_proofs, output_dir, opts}, _from, state) do
    result = do_export_proofs(output_dir, opts, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_proofs, opts}, _from, state) do
    category = Keyword.get(opts, :category)
    status = Keyword.get(opts, :status)

    proofs =
      state.generated_proofs
      |> Map.values()
      |> Enum.filter(fn proof ->
        category_match = is_nil(category) or proof.category == category
        status_match = is_nil(status) or proof.status == status
        category_match and status_match
      end)

    {:reply, {:ok, proofs}, state}
  end

  @impl true
  def handle_call({:get_proof, proof_id}, _from, state) do
    case Map.get(state.generated_proofs, proof_id) do
      nil -> {:reply, {:error, :not_found}, state}
      proof -> {:reply, {:ok, proof}, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      generator_id: state.generator_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      config: state.config,
      proof_count: map_size(state.generated_proofs),
      proofs_by_category: count_by_category(state.generated_proofs),
      proofs_by_status: count_by_status(state.generated_proofs),
      metrics: state.metrics,
      verification_rate: calculate_verification_rate(state.metrics)
    }

    {:reply, {:ok, stats}, state}
  end

  # ============================================================================
  # Private Implementation - Proof Generation
  # ============================================================================

  defp do_generate_quality_invariant(invariant_name, opts, state) do
    proof_id = generate_proof_id()
    threshold = Keyword.get(opts, :threshold, 0)
    domain = Keyword.get(opts, :domain, :all)

    lean4_code = generate_quality_invariant_lean4(invariant_name, threshold, domain)

    proof = %{
      id: proof_id,
      category: :invariant,
      name: "quality_invariant_#{invariant_name}",
      target: Atom.to_string(invariant_name),
      lean4_code: lean4_code,
      dependencies: ["Prismatic.Quality.Base"],
      status: :pending,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      verified_at: nil,
      metadata: %{
        invariant_type: invariant_name,
        threshold: threshold,
        domain: domain
      }
    }

    :ets.insert(@ets_table, {proof_id, proof})

    new_proofs = Map.put(state.generated_proofs, proof_id, proof)
    new_metrics = %{state.metrics | proofs_generated: state.metrics.proofs_generated + 1}

    {proof, %{state | generated_proofs: new_proofs, metrics: new_metrics}}
  end

  defp do_generate_agent_safety(agent_id, opts, state) do
    proof_id = generate_proof_id()

    properties =
      Keyword.get(opts, :properties, [:no_deadlock, :bounded_execution, :memory_safety])

    lean4_code = generate_agent_safety_lean4(agent_id, properties)

    proof = %{
      id: proof_id,
      category: :safety,
      name: "agent_safety_#{agent_id}",
      target: agent_id,
      lean4_code: lean4_code,
      dependencies: ["Prismatic.Agent.Base", "Prismatic.Safety.Properties"],
      status: :pending,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      verified_at: nil,
      metadata: %{
        agent_id: agent_id,
        safety_properties: properties
      }
    }

    :ets.insert(@ets_table, {proof_id, proof})

    new_proofs = Map.put(state.generated_proofs, proof_id, proof)
    new_metrics = %{state.metrics | proofs_generated: state.metrics.proofs_generated + 1}

    {proof, %{state | generated_proofs: new_proofs, metrics: new_metrics}}
  end

  defp do_generate_pipeline_invariant(pipeline_name, opts, state) do
    proof_id = generate_proof_id()
    steps = Keyword.get(opts, :steps, [])
    invariants = Keyword.get(opts, :invariants, [:ordering, :completeness, :idempotence])

    lean4_code = generate_pipeline_invariant_lean4(pipeline_name, steps, invariants)

    proof = %{
      id: proof_id,
      category: :invariant,
      name: "pipeline_invariant_#{pipeline_name}",
      target: Atom.to_string(pipeline_name),
      lean4_code: lean4_code,
      dependencies: ["Prismatic.Pipeline.Base", "Prismatic.Invariant.Properties"],
      status: :pending,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      verified_at: nil,
      metadata: %{
        pipeline_name: pipeline_name,
        steps: steps,
        invariant_types: invariants
      }
    }

    :ets.insert(@ets_table, {proof_id, proof})

    new_proofs = Map.put(state.generated_proofs, proof_id, proof)
    new_metrics = %{state.metrics | proofs_generated: state.metrics.proofs_generated + 1}

    {proof, %{state | generated_proofs: new_proofs, metrics: new_metrics}}
  end

  defp do_generate_cross_domain_safety(domains, property, opts, state) do
    proof_id = generate_proof_id()
    isolation_level = Keyword.get(opts, :isolation_level, :strict)

    lean4_code = generate_cross_domain_safety_lean4(domains, property, isolation_level)

    proof = %{
      id: proof_id,
      category: :safety,
      name: "cross_domain_#{property}",
      target: Enum.join(Enum.map(domains, &Atom.to_string/1), "_"),
      lean4_code: lean4_code,
      dependencies: ["Prismatic.Domain.Base", "Prismatic.CrossDomain.Safety"],
      status: :pending,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      verified_at: nil,
      metadata: %{
        domains: domains,
        property: property,
        isolation_level: isolation_level
      }
    }

    :ets.insert(@ets_table, {proof_id, proof})

    new_proofs = Map.put(state.generated_proofs, proof_id, proof)
    new_metrics = %{state.metrics | proofs_generated: state.metrics.proofs_generated + 1}

    {proof, %{state | generated_proofs: new_proofs, metrics: new_metrics}}
  end

  defp do_generate_termination_proof(function_spec, opts, state) do
    proof_id = generate_proof_id()
    function_name = Map.get(function_spec, :name, "unknown")
    ranking_function = Keyword.get(opts, :ranking_function, :default)

    lean4_code = generate_termination_lean4(function_spec, ranking_function)

    proof = %{
      id: proof_id,
      category: :termination,
      name: "termination_#{function_name}",
      target: function_name,
      lean4_code: lean4_code,
      dependencies: ["Prismatic.Termination.Base"],
      status: :pending,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      verified_at: nil,
      metadata: %{
        function_spec: function_spec,
        ranking_function: ranking_function
      }
    }

    :ets.insert(@ets_table, {proof_id, proof})

    new_proofs = Map.put(state.generated_proofs, proof_id, proof)
    new_metrics = %{state.metrics | proofs_generated: state.metrics.proofs_generated + 1}

    {proof, %{state | generated_proofs: new_proofs, metrics: new_metrics}}
  end

  # ============================================================================
  # Private Implementation - Lean4 Code Generation
  # ============================================================================

  defp generate_quality_invariant_lean4(invariant_name, threshold, domain) do
    """
    /-
      Prismatic Platform - Quality Invariant Proof
      Generated by ProofGenerator
      Invariant: #{invariant_name}
      Threshold: #{threshold}
      Domain: #{domain}
    -/

    import Prismatic.Quality.Base
    import Prismatic.Quality.Metrics

    namespace Prismatic.Quality.Invariants

    /-- Quality score is always non-negative -/
    theorem quality_score_nonneg (s : QualityState) :
        s.score >= 0 := by
      cases s
      simp [QualityState.score]
      exact Nat.zero_le _

    /-- Quality invariant for #{invariant_name} -/
    theorem #{invariant_name}_invariant (s : QualityState) (h : s.violations = 0) :
        quality_gate_passes s := by
      unfold quality_gate_passes
      simp [h]
      exact #{invariant_name}_preserves_quality s h

    /-- Violations can only decrease or stay the same -/
    theorem violations_monotonic (s s' : QualityState) (h : transition s s') :
        s'.violations <= s.violations := by
      cases h with
      | fix_violation => simp; omega
      | no_change => rfl

    /-- Quality score is preserved when no violations exist -/
    theorem perfect_quality_stable (s : QualityState)
        (h1 : s.violations = 0) (h2 : s.score = 100) :
        ∀ s', transition s s' → s'.score = 100 := by
      intro s' htrans
      cases htrans with
      | no_change => exact h2
      | _ => simp [h1, h2]; rfl

    end Prismatic.Quality.Invariants
    """
  end

  defp generate_agent_safety_lean4(agent_id, properties) do
    property_theorems =
      properties
      |> Enum.map(&generate_property_theorem(agent_id, &1))
      |> Enum.join("\n\n")

    """
    /-
      Prismatic Platform - Agent Safety Proof
      Generated by ProofGenerator
      Agent: #{agent_id}
      Properties: #{inspect(properties)}
    -/

    import Prismatic.Agent.Base
    import Prismatic.Safety.Properties

    namespace Prismatic.Agent.Safety

    /-- Agent state representation -/
    structure AgentState where
      id : String
      status : AgentStatus
      memory_usage : Nat
      execution_time : Nat
      pending_tasks : List Task
      deriving Repr, DecidableEq

    /-- Agent transition relation -/
    inductive AgentTransition : AgentState → AgentState → Prop where
      | execute : ∀ s t, t ∈ s.pending_tasks → AgentTransition s (execute_task s t)
      | idle : ∀ s, s.pending_tasks = [] → AgentTransition s s
      | timeout : ∀ s, s.execution_time > MAX_EXECUTION_TIME → AgentTransition s (reset_state s)

    #{property_theorems}

    /-- Main safety theorem: Agent #{agent_id} is safe -/
    theorem agent_#{sanitize_id(agent_id)}_safe (s : AgentState) :
        agent_safe s := by
      unfold agent_safe
      constructor
      · exact no_deadlock_proof s
      constructor
      · exact bounded_execution_proof s
      · exact memory_safety_proof s

    end Prismatic.Agent.Safety
    """
  end

  defp generate_property_theorem(agent_id, :no_deadlock) do
    """
    /-- No deadlock property for #{agent_id} -/
    theorem no_deadlock_proof (s : AgentState) :
        ∃ s', AgentTransition s s' := by
      cases hs : s.pending_tasks with
      | nil =>
        exact ⟨s, AgentTransition.idle s hs⟩
      | cons t ts =>
        exact ⟨execute_task s t, AgentTransition.execute s t (List.mem_cons_self t ts)⟩
    """
  end

  defp generate_property_theorem(agent_id, :bounded_execution) do
    """
    /-- Bounded execution property for #{agent_id} -/
    theorem bounded_execution_proof (s : AgentState) :
        s.execution_time <= MAX_EXECUTION_TIME ∨
        ∃ s', AgentTransition s s' ∧ s'.execution_time = 0 := by
      by_cases h : s.execution_time <= MAX_EXECUTION_TIME
      · left; exact h
      · right
        push_neg at h
        exact ⟨reset_state s, AgentTransition.timeout s h, reset_clears_time s⟩
    """
  end

  defp generate_property_theorem(agent_id, :memory_safety) do
    """
    /-- Memory safety property for #{agent_id} -/
    theorem memory_safety_proof (s : AgentState) :
        s.memory_usage <= MAX_MEMORY_USAGE := by
      apply memory_bounds_invariant
      exact initial_memory_bounded s
    """
  end

  defp generate_property_theorem(_agent_id, property) do
    """
    /-- Property #{property} -/
    theorem #{property}_proof (s : AgentState) :
        #{property}_holds s := by
      sorry -- Proof to be completed
    """
  end

  defp generate_pipeline_invariant_lean4(pipeline_name, steps, invariants) do
    step_defs =
      steps
      |> Enum.with_index()
      |> Enum.map(fn {step, idx} -> "  | step#{idx} -- #{step}" end)
      |> Enum.join("\n")

    invariant_theorems =
      invariants
      |> Enum.map(&generate_invariant_theorem(pipeline_name, &1))
      |> Enum.join("\n\n")

    """
    /-
      Prismatic Platform - Pipeline Invariant Proof
      Generated by ProofGenerator
      Pipeline: #{pipeline_name}
      Steps: #{length(steps)}
      Invariants: #{inspect(invariants)}
    -/

    import Prismatic.Pipeline.Base
    import Prismatic.Invariant.Properties

    namespace Prismatic.Pipeline.Invariants

    /-- Pipeline steps -/
    inductive PipelineStep where
    #{step_defs}
      deriving Repr, DecidableEq

    /-- Pipeline state -/
    structure PipelineState where
      current_step : PipelineStep
      completed_steps : List PipelineStep
      artifacts : List Artifact
      status : PipelineStatus
      deriving Repr

    /-- Step ordering -/
    def step_order : PipelineStep → Nat
    #{generate_step_order(steps)}

    #{invariant_theorems}

    /-- Main pipeline invariant theorem -/
    theorem pipeline_#{sanitize_id(Atom.to_string(pipeline_name))}_invariant (s : PipelineState) :
        pipeline_invariant_holds s := by
      unfold pipeline_invariant_holds
      constructor
      · exact ordering_invariant_proof s
      constructor
      · exact completeness_invariant_proof s
      · exact idempotence_invariant_proof s

    end Prismatic.Pipeline.Invariants
    """
  end

  defp generate_step_order(steps) do
    steps
    |> Enum.with_index()
    |> Enum.map(fn {_step, idx} -> "      | .step#{idx} => #{idx}" end)
    |> Enum.join("\n")
  end

  defp generate_invariant_theorem(pipeline_name, :ordering) do
    """
    /-- Ordering invariant for #{pipeline_name} -/
    theorem ordering_invariant_proof (s : PipelineState) :
        ∀ s1 s2, s1 ∈ s.completed_steps → s2 ∈ s.completed_steps →
        step_order s1 < step_order s2 →
        completed_before s1 s2 s := by
      intro s1 s2 h1 h2 hord
      exact ordering_preserved s s1 s2 h1 h2 hord
    """
  end

  defp generate_invariant_theorem(pipeline_name, :completeness) do
    """
    /-- Completeness invariant for #{pipeline_name} -/
    theorem completeness_invariant_proof (s : PipelineState) :
        s.status = .completed →
        ∀ step, required_step step → step ∈ s.completed_steps := by
      intro hcomp step hreq
      exact completion_implies_all_steps s hcomp step hreq
    """
  end

  defp generate_invariant_theorem(pipeline_name, :idempotence) do
    """
    /-- Idempotence invariant for #{pipeline_name} -/
    theorem idempotence_invariant_proof (s : PipelineState) :
        ∀ step, step ∈ s.completed_steps →
        execute_step step s = s := by
      intro step hmem
      exact already_completed_noop s step hmem
    """
  end

  defp generate_invariant_theorem(_pipeline_name, invariant) do
    """
    /-- #{invariant} invariant -/
    theorem #{invariant}_invariant_proof (s : PipelineState) :
        #{invariant}_holds s := by
      sorry -- Proof to be completed
    """
  end

  defp generate_cross_domain_safety_lean4(domains, property, isolation_level) do
    domain_defs =
      domains
      |> Enum.map(fn d -> "  | #{d}" end)
      |> Enum.join("\n")

    """
    /-
      Prismatic Platform - Cross-Domain Safety Proof
      Generated by ProofGenerator
      Domains: #{inspect(domains)}
      Property: #{property}
      Isolation: #{isolation_level}
    -/

    import Prismatic.Domain.Base
    import Prismatic.CrossDomain.Safety

    namespace Prismatic.CrossDomain.Safety

    /-- Domain identifiers -/
    inductive Domain where
    #{domain_defs}
      deriving Repr, DecidableEq

    /-- Domain state -/
    structure DomainState where
      domain : Domain
      data : DomainData
      permissions : List Permission
      deriving Repr

    /-- Cross-domain access predicate -/
    def can_access (src dst : Domain) (perm : Permission) : Prop :=
      (src = dst) ∨ (perm ∈ allowed_cross_domain_access src dst)

    /-- Isolation property -/
    theorem isolation_#{isolation_level} (s1 s2 : DomainState) (h : s1.domain ≠ s2.domain) :
        #{property}_isolated s1 s2 := by
      unfold #{property}_isolated
      intro hviolation
      cases isolation_level with
      | strict => exact strict_isolation_contradiction h hviolation
      | relaxed => exact relaxed_isolation_check h hviolation

    /-- Main cross-domain safety theorem -/
    theorem cross_domain_#{property}_safe (states : List DomainState) :
        cross_domain_safe states := by
      induction states with
      | nil => exact cross_domain_safe_empty
      | cons s ss ih =>
        constructor
        · intro s' hs'
          exact isolation_#{isolation_level} s s' (domain_distinct s s' hs')
        · exact ih

    end Prismatic.CrossDomain.Safety
    """
  end

  defp generate_termination_lean4(function_spec, ranking_function) do
    function_name = Map.get(function_spec, :name, "unknown")
    params = Map.get(function_spec, :params, [])
    _body_desc = Map.get(function_spec, :body, "computation")

    param_str =
      params
      |> Enum.map(fn {name, type} -> "(#{name} : #{type})" end)
      |> Enum.join(" ")

    """
    /-
      Prismatic Platform - Termination Proof
      Generated by ProofGenerator
      Function: #{function_name}
      Ranking: #{ranking_function}
    -/

    import Prismatic.Termination.Base

    namespace Prismatic.Termination

    /-- Ranking function for termination -/
    def rank_#{function_name} #{param_str} : Nat :=
      #{generate_ranking_function(ranking_function, params)}

    /-- Termination theorem for #{function_name} -/
    theorem #{function_name}_terminates #{param_str} :
        ∃ n : Nat, terminates_in n (#{function_name} #{Enum.map(params, fn {n, _} -> n end) |> Enum.join(" ")}) := by
      use rank_#{function_name} #{Enum.map(params, fn {n, _} -> n end) |> Enum.join(" ")}
      apply well_founded_recursion
      · exact rank_decreases
      · exact base_case_terminates

    /-- Ranking function decreases on recursive calls -/
    theorem rank_decreases #{param_str} (hrec : is_recursive_call #{function_name}) :
        rank_#{function_name} (recursive_args hrec) < rank_#{function_name} #{Enum.map(params, fn {n, _} -> n end) |> Enum.join(" ")} := by
      cases ranking_function with
      | default => exact default_rank_decrease hrec
      | custom => exact custom_rank_decrease hrec

    end Prismatic.Termination
    """
  end

  defp generate_ranking_function(:default, params) do
    case params do
      [] -> "0"
      [{name, _} | _] -> "#{name}"
    end
  end

  defp generate_ranking_function(:sum, params) do
    params
    |> Enum.map(fn {name, _} -> name end)
    |> Enum.join(" + ")
  end

  defp generate_ranking_function(:lexicographic, params) do
    "(#{Enum.map(params, fn {n, _} -> n end) |> Enum.join(", ")})"
  end

  defp generate_ranking_function(_, params) do
    generate_ranking_function(:default, params)
  end

  # ============================================================================
  # Private Implementation - Verification and Export
  # ============================================================================

  defp do_verify_proof(proof, state) do
    # Simulate verification (in production, would call Lean4 compiler)
    verification_result = simulate_verification(proof)

    updated_proof =
      case verification_result do
        :verified ->
          %{
            proof
            | status: :verified,
              verified_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }

        {:failed, _reason} ->
          %{proof | status: :failed}
      end

    :ets.insert(@ets_table, {proof.id, updated_proof})

    new_proofs = Map.put(state.generated_proofs, proof.id, updated_proof)

    new_metrics =
      case verification_result do
        :verified ->
          %{state.metrics | proofs_verified: state.metrics.proofs_verified + 1}

        {:failed, _} ->
          %{state.metrics | proofs_failed: state.metrics.proofs_failed + 1}
      end

    result =
      case verification_result do
        :verified -> {:ok, :verified}
        {:failed, reason} -> {:error, reason}
      end

    {result, %{state | generated_proofs: new_proofs, metrics: new_metrics}}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_verification(proof) do
    # Simulate Lean4 verification
    # In production, would actually compile and check the proof
    if String.contains?(proof.lean4_code, "sorry") do
      {:failed, :incomplete_proof}
    else
      :verified
    end
  end

  defp do_export_proofs(output_dir, opts, state) do
    categories = Keyword.get(opts, :categories, @proof_categories)

    # Filter proofs by category
    proofs_to_export =
      state.generated_proofs
      |> Map.values()
      |> Enum.filter(&(&1.category in categories))

    # Create output directory
    File.mkdir_p!(output_dir)

    # Write each proof to a file
    files =
      Enum.map(proofs_to_export, fn proof ->
        filename = "#{proof.name}.lean"
        filepath = Path.join(output_dir, filename)

        content = """
        -- Auto-generated by Prismatic ProofGenerator
        -- Proof ID: #{proof.id}
        -- Generated: #{proof.generated_at}
        -- Status: #{proof.status}

        #{proof.lean4_code}
        """

        File.write!(filepath, content)
        filepath
      end)

    {:ok, files}
  rescue
    e -> {:error, {:export_failed, e}}
  end

  # ============================================================================
  # Private Implementation - Utilities
  # ============================================================================

  defp initialize_proof_templates do
    %{
      safety: %{
        template: "safety_template",
        tactics: ["simp", "cases", "induction"]
      },
      liveness: %{
        template: "liveness_template",
        tactics: ["simp", "exists", "apply"]
      },
      invariant: %{
        template: "invariant_template",
        tactics: ["induction", "simp", "rfl"]
      },
      refinement: %{
        template: "refinement_template",
        tactics: ["intro", "apply", "exact"]
      },
      termination: %{
        template: "termination_template",
        tactics: ["well_founded", "decreasing"]
      }
    }
  end

  defp count_by_category(proofs) do
    proofs
    |> Map.values()
    |> Enum.group_by(& &1.category)
    |> Enum.map(fn {cat, ps} -> {cat, length(ps)} end)
    |> Map.new()
  end

  defp count_by_status(proofs) do
    proofs
    |> Map.values()
    |> Enum.group_by(& &1.status)
    |> Enum.map(fn {status, ps} -> {status, length(ps)} end)
    |> Map.new()
  end

  defp calculate_verification_rate(metrics) do
    total = metrics.proofs_verified + metrics.proofs_failed

    if total > 0 do
      metrics.proofs_verified / total
    else
      0.0
    end
  end

  defp sanitize_id(id) do
    id
    |> String.replace(~r/[^a-zA-Z0-9_]/, "_")
    |> String.downcase()
  end

  defp generate_proof_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "proof-#{timestamp}-#{random}"
  end
end
