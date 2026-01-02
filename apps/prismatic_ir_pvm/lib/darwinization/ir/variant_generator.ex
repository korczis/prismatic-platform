defmodule Darwinization.IR.VariantGenerator do
  @moduledoc """
  Safe IR case variant generation for evolutionary optimization.

  The Variant Generator creates modified versions of IR cases for evolutionary
  selection. All variants are validated through TypeGuards, FlowAnalysis, and
  Linter before being accepted.

  ## Mutation Types

  ### Parameter Tweaks
  - Adjust timeouts, retry counts, and other numeric constraints
  - Modify operation-specific parameters
  - Scale resource allocations

  ### Flow Tweaks
  - Reorder independent nodes for parallelism optimization
  - Add/remove optional edges for data flow changes
  - Adjust edge conditions

  ### Tool/Agent Substitution
  - Replace agent tags with alternatives
  - Substitute MCP server bindings
  - Swap equivalent operations

  ## Safety Guarantees

  All generated variants:
  - Pass IR.TypeGuards validation
  - Pass IR.FlowAnalysis (acyclic DAG)
  - Pass IR.Linter with no errors
  - Maintain semantic equivalence where required

  ## Deterministic Behavior

  When provided with explicit random seed, variant generation is fully
  reproducible for audit and replay purposes.

  ## Examples

      # Generate variants from base case
      {:ok, variants} = VariantGenerator.generate_variants(ir_case, count: 5)

      # Apply specific mutation
      {:ok, mutated} = VariantGenerator.mutate(ir_case, %{
        type: :parameter_tweak,
        target: {:node, "n1_fetch"},
        mutation: {:timeout_ms, :multiply, 1.5}
      })

      # Generate with seed for reproducibility
      {:ok, variants} = VariantGenerator.generate_variants(ir_case,
        count: 10,
        seed: 12345
      )
  """

  require Logger

  alias IR.{Case, Edge, TypeGuards, Linter, FlowAnalysis}

  # Mutation type definitions
  @type mutation_type :: :parameter_tweak | :flow_tweak | :substitution
  @type mutation_target :: {:node, String.t()} | {:edge, String.t(), String.t()} | :global
  @type mutation_op :: {atom(), atom(), term()} | {atom(), term()}

  @type mutation_spec :: %{
    type: mutation_type(),
    target: mutation_target(),
    mutation: mutation_op()
  }

  @type generation_opts :: [
    count: pos_integer(),
    seed: integer() | nil,
    mutation_types: [mutation_type()],
    max_mutations_per_variant: pos_integer(),
    validate: boolean(),
    strict_lint: boolean()
  ]

  @type variant_result :: %{
    ir_case: Case.t(),
    mutations_applied: [mutation_spec()],
    generation_id: String.t(),
    parent_case_id: String.t()
  }

  # Default configuration
  @default_opts [
    count: 5,
    seed: nil,
    mutation_types: [:parameter_tweak, :flow_tweak, :substitution],
    max_mutations_per_variant: 3,
    validate: true,
    strict_lint: true
  ]

  # Safe mutation ranges
  @timeout_range {1_000, 300_000}      # 1s to 5min
  @retry_range {0, 5}                   # 0 to 5 retries
  @timeout_multipliers [0.5, 0.75, 1.25, 1.5, 2.0]
  @retry_deltas [-1, 1]

  # Substitutable operation categories
  @operation_substitutes %{
    "osint_email_investigation" => ["osint_email_analysis", "osint_email_scan"],
    "risk_assessment" => ["risk_evaluation", "risk_analysis"],
    "data_enrichment" => ["data_augmentation", "data_enhancement"],
    "report_generation" => ["summary_generation", "findings_compilation"]
  }

  @doc """
  Generates multiple safe variants of an IR case.

  ## Parameters

  - `ir_case` - Base IR.Case to generate variants from
  - `opts` - Generation options:
    - `:count` - Number of variants to generate (default: 5)
    - `:seed` - Random seed for reproducibility (default: nil)
    - `:mutation_types` - Types of mutations to apply (default: all)
    - `:max_mutations_per_variant` - Maximum mutations per variant (default: 3)
    - `:validate` - Whether to validate variants (default: true)
    - `:strict_lint` - Reject variants with lint warnings (default: true)

  ## Returns

  - `{:ok, [variant_result()]}` - List of valid variants
  - `{:error, reason}` - Generation failed

  ## Examples

      {:ok, variants} = VariantGenerator.generate_variants(ir_case, count: 10)
      length(variants)
      # => 10
  """
  @spec generate_variants(Case.t(), generation_opts()) ::
    {:ok, [variant_result()]} | {:error, term()}
  def generate_variants(%Case{} = ir_case, opts \\ []) do
    opts = Keyword.merge(@default_opts, opts)

    # Initialize random state
    random_state = initialize_random_state(Map.get(opts, :seed))

    # Generate requested number of variants
    {variants, _final_state} = Enum.reduce(1..opts[:count], {[], random_state}, fn i, {acc, state} ->
      {variant_result, new_state} = generate_single_variant(ir_case, opts, state, i)

      case variant_result do
        {:ok, variant} -> {[variant | acc], new_state}
        {:error, _reason} -> {acc, new_state}  # Skip failed variants
      end
    end)

    # Reverse to maintain generation order
    variants = Enum.reverse(variants)

    if variants == [] do
      {:error, :no_valid_variants_generated}
    else
      Logger.info("Generated #{length(variants)}/#{opts[:count]} valid variants")
      {:ok, variants}
    end
  end

  @doc """
  Applies a specific mutation to an IR case.

  ## Parameters

  - `ir_case` - Base IR.Case to mutate
  - `mutation_spec` - Specification of mutation to apply

  ## Returns

  - `{:ok, mutated_case}` - Successfully mutated case
  - `{:error, reason}` - Mutation failed or validation failed

  ## Examples

      mutation = %{
        type: :parameter_tweak,
        target: {:node, "n1_fetch"},
        mutation: {:timeout_ms, :multiply, 1.5}
      }

      {:ok, mutated} = VariantGenerator.mutate(ir_case, mutation)
  """
  @spec mutate(Case.t(), mutation_spec()) :: {:ok, Case.t()} | {:error, term()}
  def mutate(%Case{} = ir_case, %{type: type, target: target, mutation: mutation}) do
    result = case type do
      :parameter_tweak -> apply_parameter_tweak(ir_case, target, mutation)
      :flow_tweak -> apply_flow_tweak(ir_case, target, mutation)
      :substitution -> apply_substitution(ir_case, target, mutation)
    end

    case result do
      {:ok, mutated_case} -> validate_mutated_case(mutated_case)
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Lists available mutation types for an IR case.

  Analyzes the case structure to determine which mutations are applicable.

  ## Parameters

  - `ir_case` - IR.Case to analyze

  ## Returns

  - `[mutation_spec()]` - List of applicable mutations
  """
  @spec available_mutations(Case.t()) :: [mutation_spec()]
  @doc """
  Executes available mutations.

    iex> Darwinization.IR.VariantGenerator.available_mutations(match_1)
    result

    iex> Darwinization.IR.VariantGenerator.available_mutations(match_2)
    result

    iex> Darwinization.IR.VariantGenerator.available_mutations(match_3)
    result
  """
  def available_mutations(%Case{} = ir_case) do
    parameter_mutations = discover_parameter_mutations(ir_case)
    flow_mutations = discover_flow_mutations(ir_case)
    substitution_mutations = discover_substitution_mutations(ir_case)

    parameter_mutations ++ flow_mutations ++ substitution_mutations
  end

  @doc """
  Validates a mutation spec before application.

  ## Parameters

  - `ir_case` - IR.Case to validate against
  - `mutation_spec` - Mutation to validate

  ## Returns

  - `:ok` - Mutation is valid and applicable
  - `{:error, reason}` - Mutation is invalid
  """
  @spec validate_mutation(Case.t(), mutation_spec()) :: :ok | {:error, term()}
  def validate_mutation(%Case{} = ir_case, %{type: type, target: target} = spec) do
    with :ok <- validate_mutation_type(type),
         :ok <- validate_mutation_target(ir_case, target),
         :ok <- validate_mutation_op(spec) do
      :ok
    end
  end

  # Private implementation

  defp initialize_random_state(nil) do
    # Use system time for non-deterministic generation
    :rand.seed(:exsss, {:erlang.phash2(System.monotonic_time()), 0, 0})
    :rand.export_seed()
  end

  defp initialize_random_state(seed) when is_integer(seed) do
    :rand.seed(:exsss, {seed, seed * 2, seed * 3})
    :rand.export_seed()
  end

  defp generate_single_variant(ir_case, opts, random_state, index) do
    # Restore random state for determinism
    :rand.seed(random_state)

    # Determine number of mutations for this variant
    num_mutations = :rand.uniform(Map.get(opts, :max_mutations_per_variant))

    # Select mutations based on allowed types
    available = available_mutations(ir_case)
    |> Enum.filter(fn %{type: t} -> t in Map.get(opts, :mutation_types) end)

    if available == [] do
      new_state = :rand.export_seed()
      {{:error, :no_mutations_available}, new_state}
    else
      # Apply mutations sequentially
      {final_case, applied_mutations, success} =
        Enum.reduce_while(1..num_mutations, {ir_case, [], true}, fn _, {current_case, mutations, _} ->
          # Pick a random mutation
          mutation = Enum.random(available)

          case mutate(current_case, mutation) do
            {:ok, mutated_case} ->
              {:cont, {mutated_case, [mutation | mutations], true}}
            {:error, _reason} ->
              # Skip failed mutation but continue
              {:cont, {current_case, mutations, true}}
          end
        end)

      new_state = :rand.export_seed()

      if success and applied_mutations != [] do
        # Create variant result
        variant = %{
          ir_case: final_case,
          mutations_applied: Enum.reverse(applied_mutations),
          generation_id: generate_variant_id(ir_case.case_id, index),
          parent_case_id: ir_case.case_id
        }

        # Validate if required
        if Map.get(opts, :validate) do
          case validate_variant(variant, Map.get(opts, :strict_lint)) do
            :ok -> {{:ok, variant}, new_state}
            {:error, reason} -> {{:error, reason}, new_state}
          end
        else
          {{:ok, variant}, new_state}
        end
      else
        {{:error, :no_mutations_applied}, new_state}
      end
    end
  end

  defp generate_variant_id(parent_id, index) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    "#{parent_id}_variant_#{index}_#{timestamp}"
  end

  # Parameter Tweak Implementation

  defp apply_parameter_tweak(ir_case, {:node, node_id}, mutation) do
    case find_node(ir_case, node_id) do
      nil -> {:error, {:node_not_found, node_id}}
      node ->
        case apply_node_mutation(node, mutation) do
          {:ok, mutated_node} ->
            updated_nodes = replace_node(ir_case.nodes, node_id, mutated_node)
            {:ok, %{ir_case | nodes: updated_nodes}}
          {:error, reason} -> {:error, reason}
        end
    end
  end

  defp apply_parameter_tweak(ir_case, :global, {:timeout_ms, :scale, factor}) do
    # Apply timeout scaling to all nodes
    updated_nodes = Enum.map(ir_case.nodes, fn node ->
      current_timeout = node.constraints.timeout_ms
      new_timeout = clamp_timeout(round(current_timeout * factor))
      updated_constraints = %{node.constraints | timeout_ms: new_timeout}
      %{node | constraints: updated_constraints}
    end)

    {:ok, %{ir_case | nodes: updated_nodes}}
  end

  defp apply_parameter_tweak(_ir_case, target, _mutation) do
    {:error, {:invalid_parameter_tweak_target, target}}
  end

  defp apply_node_mutation(node, {:timeout_ms, :multiply, factor}) do
    current_timeout = node.constraints.timeout_ms
    new_timeout = clamp_timeout(round(current_timeout * factor))
    updated_constraints = %{node.constraints | timeout_ms: new_timeout}
    {:ok, %{node | constraints: updated_constraints}}
  end

  defp apply_node_mutation(node, {:timeout_ms, :set, value}) when is_integer(value) do
    new_timeout = clamp_timeout(value)
    updated_constraints = %{node.constraints | timeout_ms: new_timeout}
    {:ok, %{node | constraints: updated_constraints}}
  end

  defp apply_node_mutation(node, {:max_retries, :delta, delta}) do
    current_retries = node.constraints.max_retries
    new_retries = clamp_retries(current_retries + delta)
    updated_constraints = %{node.constraints | max_retries: new_retries}
    {:ok, %{node | constraints: updated_constraints}}
  end

  defp apply_node_mutation(node, {:max_retries, :set, value}) when is_integer(value) do
    new_retries = clamp_retries(value)
    updated_constraints = %{node.constraints | max_retries: new_retries}
    {:ok, %{node | constraints: updated_constraints}}
  end

  defp apply_node_mutation(node, {:required, :toggle}) do
    updated_constraints = %{node.constraints | required: not node.constraints.required}
    {:ok, %{node | constraints: updated_constraints}}
  end

  defp apply_node_mutation(node, {:params, :merge, params_patch}) when is_map(params_patch) do
    current_params = node.params || %{}
    updated_params = Map.merge(current_params, params_patch)
    {:ok, %{node | params: updated_params}}
  end

  defp apply_node_mutation(_node, mutation) do
    {:error, {:unsupported_node_mutation, mutation}}
  end

  # Flow Tweak Implementation

  defp apply_flow_tweak(ir_case, {:edge, from, to}, {:add_condition, condition}) do
    case find_edge(ir_case, from, to) do
      nil -> {:error, {:edge_not_found, from, to}}
      edge ->
        current_conditions = edge.conditions || []
        updated_edge = %{edge | conditions: [condition | current_conditions]}
        updated_edges = replace_edge(ir_case.edges, from, to, updated_edge)
        {:ok, %{ir_case | edges: updated_edges}}
    end
  end

  defp apply_flow_tweak(ir_case, {:edge, from, to}, :remove_conditions) do
    case find_edge(ir_case, from, to) do
      nil -> {:error, {:edge_not_found, from, to}}
      edge ->
        updated_edge = %{edge | conditions: nil}
        updated_edges = replace_edge(ir_case.edges, from, to, updated_edge)
        {:ok, %{ir_case | edges: updated_edges}}
    end
  end

  defp apply_flow_tweak(ir_case, :global, {:reorder_independent, node_ids}) when is_list(node_ids) do
    # Verify nodes are actually independent (no edges between them)
    if nodes_are_independent?(ir_case, node_ids) do
      # Reordering independent nodes doesn't change edges, just node order
      # This affects execution scheduling but not correctness
      {:ok, ir_case}
    else
      {:error, :nodes_not_independent}
    end
  end

  defp apply_flow_tweak(_ir_case, target, _mutation) do
    {:error, {:invalid_flow_tweak_target, target}}
  end

  # Substitution Implementation

  defp apply_substitution(ir_case, {:node, node_id}, {:op, new_op}) do
    case find_node(ir_case, node_id) do
      nil -> {:error, {:node_not_found, node_id}}
      node ->
        # Verify new operation is a valid substitute
        if valid_substitute?(node.op, new_op) do
          updated_node = %{node | op: new_op}
          updated_nodes = replace_node(ir_case.nodes, node_id, updated_node)
          {:ok, %{ir_case | nodes: updated_nodes}}
        else
          {:error, {:invalid_substitution, node.op, new_op}}
        end
    end
  end

  defp apply_substitution(ir_case, {:node, node_id}, {:tag, old_tag, new_tag}) do
    case find_node(ir_case, node_id) do
      nil -> {:error, {:node_not_found, node_id}}
      node ->
        current_tags = node.tags || []
        if old_tag in current_tags do
          updated_tags = (current_tags -- [old_tag]) ++ [new_tag]
          updated_node = %{node | tags: updated_tags}
          updated_nodes = replace_node(ir_case.nodes, node_id, updated_node)
          {:ok, %{ir_case | nodes: updated_nodes}}
        else
          {:error, {:tag_not_found, old_tag}}
        end
    end
  end

  defp apply_substitution(_ir_case, target, _mutation) do
    {:error, {:invalid_substitution_target, target}}
  end

  # Discovery Functions

  defp discover_parameter_mutations(%Case{nodes: nodes}) do
    Enum.flat_map(nodes, fn node ->
      [
        # Timeout mutations
        %{type: :parameter_tweak, target: {:node, node.id},
          mutation: {:timeout_ms, :multiply, Enum.random(@timeout_multipliers)}},
        # Retry mutations
        %{type: :parameter_tweak, target: {:node, node.id},
          mutation: {:max_retries, :delta, Enum.random(@retry_deltas)}},
        # Required toggle (only for non-critical nodes)
        if !node.constraints.required do
          %{type: :parameter_tweak, target: {:node, node.id},
            mutation: {:required, :toggle}}
        end
      ]
      |> Enum.reject(&is_nil/1)
    end)
  end

  defp discover_flow_mutations(%Case{edges: edges}) do
    Enum.flat_map(edges, fn edge ->
      [
        # Add conditions to unconditional edges
        if Edge.unconditional?(edge) do
          %{type: :flow_tweak, target: {:edge, edge.from, edge.to},
            mutation: {:add_condition, "data_valid"}}
        end,
        # Remove conditions from conditional edges
        if Edge.conditional?(edge) do
          %{type: :flow_tweak, target: {:edge, edge.from, edge.to},
            mutation: :remove_conditions}
        end
      ]
      |> Enum.reject(&is_nil/1)
    end)
  end

  defp discover_substitution_mutations(%Case{nodes: nodes}) do
    Enum.flat_map(nodes, fn node ->
      # Find operation substitutes
      case Map.get(@operation_substitutes, node.op) do
        nil -> []
        substitutes ->
          Enum.map(substitutes, fn sub_op ->
            %{type: :substitution, target: {:node, node.id},
              mutation: {:op, sub_op}}
          end)
      end
    end)
  end

  # Validation Functions

  defp validate_mutated_case(%Case{} = ir_case) do
    with true <- TypeGuards.valid_case?(ir_case),
         {:ok, _analysis} <- FlowAnalysis.analyze(ir_case),
         {:ok, issues} <- Linter.lint(ir_case) do
      # Check for errors (reject) vs warnings (allow with strict_lint=false)
      errors = Enum.filter(issues, &(&1.severity == :error))
      if errors == [] do
        {:ok, ir_case}
      else
        {:error, {:lint_errors, errors}}
      end
    else
      false -> {:error, :invalid_case_structure}
      {:error, reason} -> {:error, {:validation_failed, reason}}
    end
  end

  defp validate_variant(%{ir_case: ir_case}, strict_lint) do
    {:ok, issues} = Linter.lint(ir_case)
    errors = Enum.filter(issues, &(&1.severity == :error))
    warnings = Enum.filter(issues, &(&1.severity == :warning))

    cond do
      errors != [] -> {:error, {:lint_errors, errors}}
      strict_lint and warnings != [] -> {:error, {:lint_warnings, warnings}}
      true -> :ok
    end
  end

  defp validate_mutation_type(type) when type in [:parameter_tweak, :flow_tweak, :substitution], do: :ok
  defp validate_mutation_type(type), do: {:error, {:invalid_mutation_type, type}}

  defp validate_mutation_target(%Case{nodes: nodes}, {:node, node_id}) do
    if Enum.any?(nodes, &(&1.id == node_id)) do
      :ok
    else
      {:error, {:node_not_found, node_id}}
    end
  end

  defp validate_mutation_target(%Case{edges: edges}, {:edge, from, to}) do
    if Enum.any?(edges, &(&1.from == from and &1.to == to)) do
      :ok
    else
      {:error, {:edge_not_found, from, to}}
    end
  end

  defp validate_mutation_target(_ir_case, :global), do: :ok
  defp validate_mutation_target(_ir_case, target), do: {:error, {:invalid_target, target}}

  defp validate_mutation_op(%{mutation: mutation}) when is_tuple(mutation), do: :ok
  defp validate_mutation_op(_), do: {:error, :invalid_mutation_op}

  # Helper Functions

  defp find_node(%Case{nodes: nodes}, node_id) do
    Enum.find(nodes, &(&1.id == node_id))
  end

  defp find_edge(%Case{edges: edges}, from, to) do
    Enum.find(edges, &(&1.from == from and &1.to == to))
  end

  defp replace_node(nodes, node_id, new_node) do
    Enum.map(nodes, fn node ->
      if node.id == node_id, do: new_node, else: node
    end)
  end

  defp replace_edge(edges, from, to, new_edge) do
    Enum.map(edges, fn edge ->
      if edge.from == from and edge.to == to, do: new_edge, else: edge
    end)
  end

  defp clamp_timeout(value) do
    {min_val, max_val} = @timeout_range
    max(min_val, min(max_val, value))
  end

  defp clamp_retries(value) do
    {min_val, max_val} = @retry_range
    max(min_val, min(max_val, value))
  end

  defp valid_substitute?(current_op, new_op) do
    substitutes = Map.get(@operation_substitutes, current_op, [])
    new_op in substitutes
  end

  defp nodes_are_independent?(%Case{edges: edges}, node_ids) do
    # Check no edges exist between any pair of nodes
    node_set = MapSet.new(node_ids)

    not Enum.any?(edges, fn edge ->
      MapSet.member?(node_set, edge.from) and MapSet.member?(node_set, edge.to)
    end)
  end
end
