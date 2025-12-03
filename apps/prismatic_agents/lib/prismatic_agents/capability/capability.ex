defmodule PrismaticAgents.Capability do
  @moduledoc """
  Core capability definition for agent discovery and routing.

  A capability represents a specific skill or function that an agent can perform.
  Capabilities are matched against tasks for intelligent routing.

  ## Capability Attributes

  - `:domain` - Primary domain (e.g., :osint, :analysis, :web, :storage)
  - `:action` - Specific action (e.g., :investigate, :transform, :query)
  - `:input_types` - List of accepted input types
  - `:output_types` - List of produced output types
  - `:confidence` - Agent's confidence level (0.0 to 1.0)
  - `:complexity` - Capability complexity (:low, :medium, :high, :extreme)
  - `:constraints` - Map of constraints (max_input_size, timeout, etc.)
  - `:metadata` - Additional metadata for routing decisions

  ## Example

      Capability.new(%{
        domain: :osint,
        action: :investigate,
        input_types: [:email, :domain],
        output_types: [:report, :findings],
        confidence: 0.95,
        complexity: :medium
      })
  """

  @type complexity :: :low | :medium | :high | :extreme
  @type confidence :: float()

  @type t :: %__MODULE__{
          domain: atom(),
          action: atom(),
          input_types: [atom()],
          output_types: [atom()],
          confidence: confidence(),
          complexity: complexity(),
          constraints: map(),
          metadata: map(),
          created_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @enforce_keys [:domain, :action]
  defstruct [
    :domain,
    :action,
    input_types: [],
    output_types: [],
    confidence: 1.0,
    complexity: :medium,
    constraints: %{},
    metadata: %{},
    created_at: nil,
    updated_at: nil
  ]

  @valid_complexities [:low, :medium, :high, :extreme]
  @complexity_weights %{low: 1.0, medium: 0.75, high: 0.5, extreme: 0.25}

  @doc """
  Creates a new capability with validation.

  ## Options

  - `:domain` (required) - Primary domain atom
  - `:action` (required) - Action atom
  - `:input_types` - List of input type atoms (default: [])
  - `:output_types` - List of output type atoms (default: [])
  - `:confidence` - Confidence level 0.0-1.0 (default: 1.0)
  - `:complexity` - Complexity level (default: :medium)
  - `:constraints` - Map of constraints (default: %{})
  - `:metadata` - Additional metadata (default: %{})

  ## Returns

  - `{:ok, capability}` on success
  - `{:error, reason}` on validation failure
  """
  @spec new(map()) :: {:ok, t()} | {:error, term()}
  def new(attrs) when is_map(attrs) do
    now = DateTime.utc_now()

    with {:ok, domain} <- validate_atom(attrs, :domain),
         {:ok, action} <- validate_atom(attrs, :action),
         {:ok, input_types} <- validate_atom_list(attrs, :input_types),
         {:ok, output_types} <- validate_atom_list(attrs, :output_types),
         {:ok, confidence} <- validate_confidence(attrs),
         {:ok, complexity} <- validate_complexity(attrs) do
      capability = %__MODULE__{
        domain: domain,
        action: action,
        input_types: input_types,
        output_types: output_types,
        confidence: confidence,
        complexity: complexity,
        constraints: Map.get(attrs, :constraints, %{}),
        metadata: Map.get(attrs, :metadata, %{}),
        created_at: now,
        updated_at: now
      }

      {:ok, capability}
    end
  end

  @doc """
  Creates a new capability, raising on validation failure.
  """
  @spec new!(map()) :: t()
  def new!(attrs) do
    case new(attrs) do
      {:ok, capability} -> capability
      {:error, reason} -> raise ArgumentError, "Invalid capability: #{inspect(reason)}"
    end
  end

  @doc """
  Checks if this capability matches a task requirement.

  Returns true if:
  - Domains match
  - Actions match (or task action is nil/any)
  - At least one input type overlaps (if task specifies input types)
  - At least one output type overlaps (if task specifies output types)
  """
  @spec matches?(t(), map()) :: boolean()
  def matches?(%__MODULE__{} = capability, task) when is_map(task) do
    domain_matches?(capability, task) and
      action_matches?(capability, task) and
      input_types_match?(capability, task) and
      output_types_match?(capability, task) and
      constraints_satisfied?(capability, task)
  end

  @doc """
  Calculates a match score between this capability and a task.

  Returns a score from 0.0 to 1.0 where higher is better.

  Scoring factors:
  - Domain match: 0.4 weight
  - Action match: 0.3 weight
  - Type overlap: 0.2 weight
  - Confidence: 0.1 weight
  """
  @spec match_score(t(), map()) :: float()
  def match_score(%__MODULE__{} = capability, task) when is_map(task) do
    if matches?(capability, task) do
      domain_score = if domain_matches?(capability, task), do: 1.0, else: 0.0
      action_score = if action_matches?(capability, task), do: 1.0, else: 0.0
      type_score = calculate_type_overlap_score(capability, task)
      confidence_score = capability.confidence

      domain_score * 0.4 + action_score * 0.3 + type_score * 0.2 + confidence_score * 0.1
    else
      0.0
    end
  end

  @doc """
  Updates capability metrics based on execution results.
  """
  @spec update_metrics(t(), :success | :failure, non_neg_integer()) :: t()
  def update_metrics(%__MODULE__{} = capability, result, latency_ms) do
    metadata =
      capability.metadata
      |> update_execution_count(result)
      |> update_latency_stats(latency_ms)

    %{capability | metadata: metadata, updated_at: DateTime.utc_now()}
  end

  @doc """
  Returns the complexity weight for scoring.
  """
  @spec complexity_weight(t()) :: float()
  def complexity_weight(%__MODULE__{complexity: complexity}) do
    Map.get(@complexity_weights, complexity, 0.5)
  end

  @doc """
  Generates a unique identifier for this capability.
  """
  @spec capability_id(t()) :: String.t()
  def capability_id(%__MODULE__{domain: domain, action: action}) do
    "#{domain}:#{action}"
  end

  # Private Functions

  defp validate_atom(attrs, key) do
    case Map.get(attrs, key) do
      nil -> {:error, {:missing_required, key}}
      value when is_atom(value) -> {:ok, value}
      value when is_binary(value) -> {:ok, normalize_atom(value)}
      _ -> {:error, {:invalid_type, key, :atom}}
    end
  end

  defp validate_atom_list(attrs, key) do
    case Map.get(attrs, key, []) do
      list when is_list(list) ->
        atoms =
          Enum.map(list, fn
            a when is_atom(a) -> a
            s when is_binary(s) -> normalize_atom(s)
          end)

        {:ok, atoms}

      _ ->
        {:error, {:invalid_type, key, :list}}
    end
  end

  defp validate_confidence(attrs) do
    confidence = Map.get(attrs, :confidence, 1.0)

    cond do
      not is_number(confidence) -> {:error, {:invalid_type, :confidence, :float}}
      confidence < 0.0 or confidence > 1.0 -> {:error, {:out_of_range, :confidence, {0.0, 1.0}}}
      true -> {:ok, confidence / 1.0}
    end
  end

  defp validate_complexity(attrs) do
    case Map.get(attrs, :complexity, :medium) do
      c when c in @valid_complexities -> {:ok, c}
      c when is_binary(c) -> validate_complexity(%{complexity: normalize_atom(c)})
      _ -> {:error, {:invalid_value, :complexity, @valid_complexities}}
    end
  end

  # Memory Safety: Known capability domains and actions (whitelist)
  # These are the valid values from AIAD agent specifications
  @known_capability_atoms ~w(
    osint intelligence analysis security research development testing
    documentation coordination quality automation integration monitoring
    code review architecture deployment operations storage web agents
    low medium high extreme critical normal any unknown
  )a

  defp normalize_atom(string) when is_binary(string) do
    try do
      String.to_existing_atom(string)
    rescue
      ArgumentError ->
        # Memory Safety: Sanitize and validate against known capabilities
        normalized =
          string
          |> String.downcase()
          |> String.replace(~r/[^a-z0-9_]/, "_")

        # Try to match against known capability atoms
        try do
          atom = String.to_existing_atom(normalized)
          if atom in @known_capability_atoms, do: atom, else: :unknown
        rescue
          ArgumentError -> :unknown
        end
    end
  end

  defp domain_matches?(%__MODULE__{domain: domain}, task) do
    task_domain = Map.get(task, :domain)
    is_nil(task_domain) or task_domain == :any or domain == task_domain
  end

  defp action_matches?(%__MODULE__{action: action}, task) do
    task_action = Map.get(task, :action)
    is_nil(task_action) or task_action == :any or action == task_action
  end

  defp input_types_match?(%__MODULE__{input_types: input_types}, task) do
    task_input_types = Map.get(task, :input_types, [])

    if Enum.empty?(task_input_types) do
      true
    else
      Enum.any?(task_input_types, &(&1 in input_types))
    end
  end

  defp output_types_match?(%__MODULE__{output_types: output_types}, task) do
    task_output_types = Map.get(task, :output_types, [])

    if Enum.empty?(task_output_types) do
      true
    else
      Enum.any?(task_output_types, &(&1 in output_types))
    end
  end

  defp constraints_satisfied?(%__MODULE__{constraints: constraints}, task) do
    task_constraints = Map.get(task, :constraints, %{})

    Enum.all?(task_constraints, fn {key, value} ->
      case Map.get(constraints, key) do
        nil -> true
        constraint_value -> constraint_satisfied?(key, value, constraint_value)
      end
    end)
  end

  defp constraint_satisfied?(:max_input_size, task_size, max_size), do: task_size <= max_size
  defp constraint_satisfied?(:timeout, task_timeout, max_timeout), do: task_timeout <= max_timeout
  defp constraint_satisfied?(_, _, _), do: true

  defp calculate_type_overlap_score(%__MODULE__{} = capability, task) do
    input_overlap = calculate_overlap(capability.input_types, Map.get(task, :input_types, []))
    output_overlap = calculate_overlap(capability.output_types, Map.get(task, :output_types, []))

    (input_overlap + output_overlap) / 2.0
  end

  defp calculate_overlap([], _), do: 1.0
  defp calculate_overlap(_, []), do: 1.0

  defp calculate_overlap(list1, list2) do
    set1 = MapSet.new(list1)
    set2 = MapSet.new(list2)
    intersection = MapSet.intersection(set1, set2)
    union = MapSet.union(set1, set2)

    if MapSet.size(union) == 0 do
      1.0
    else
      MapSet.size(intersection) / MapSet.size(union)
    end
  end

  defp update_execution_count(metadata, result) do
    key = if result == :success, do: :success_count, else: :failure_count
    Map.update(metadata, key, 1, &(&1 + 1))
  end

  defp update_latency_stats(metadata, latency_ms) do
    latencies = Map.get(metadata, :latencies, [])
    recent_latencies = Enum.take([latency_ms | latencies], 100)

    avg_latency =
      if Enum.empty?(recent_latencies) do
        0
      else
        Enum.sum(recent_latencies) / length(recent_latencies)
      end

    metadata
    |> Map.put(:latencies, recent_latencies)
    |> Map.put(:avg_latency_ms, avg_latency)
  end
end
