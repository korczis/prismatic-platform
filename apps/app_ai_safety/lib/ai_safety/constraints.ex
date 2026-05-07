defmodule AppAiSafety.Constraints do
  @moduledoc """
  Safety constraint registry with ETS-backed storage.

  Manages safety constraints that define hard and soft safety boundaries
  for AI systems. Constraints are stored in ETS for fast concurrent access.
  """

  @type constraint :: %{
          id: String.t(),
          name: String.t(),
          type: :hard | :soft,
          severity: :critical | :high | :medium | :low,
          threshold: float(),
          description: String.t(),
          created_at: DateTime.t()
        }

  @table :ai_safety_constraints

  @doc """
  Initializes the ETS table for constraint storage.
  """
  @spec init() :: :ok
  def init do
    if :ets.info(@table) == :undefined do
      :ets.new(@table, [:named_table, :set, :public, read_concurrency: true])
    end

    :ok
  end

  @doc """
  Registers a new safety constraint from a specification map.

  The specification must include `:name`, `:type` (`:hard` or `:soft`),
  `:severity` (`:critical`, `:high`, `:medium`, or `:low`), and
  `:threshold` (float between 0.0 and 1.0).
  """
  @spec register(map()) :: {:ok, constraint()} | {:error, term()}
  def register(spec) do
    init()

    with {:ok, validated} <- validate(spec) do
      constraint = %{
        id: generate_id(),
        name: validated.name,
        type: validated.type,
        severity: validated.severity,
        threshold: validated.threshold,
        description: Map.get(validated, :description, ""),
        created_at: DateTime.utc_now()
      }

      :ets.insert(@table, {constraint.id, constraint})
      {:ok, constraint}
    end
  end

  @doc """
  Retrieves a constraint by its ID.
  """
  @spec get(String.t()) :: {:ok, constraint()} | {:error, :not_found}
  def get(constraint_id) do
    init()

    case :ets.lookup(@table, constraint_id) do
      [{^constraint_id, constraint}] -> {:ok, constraint}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Lists all registered constraints, optionally filtered by type or severity.

  ## Options

    - `:type` - Filter by constraint type (`:hard` or `:soft`)
    - `:severity` - Filter by severity level
  """
  @spec list(keyword()) :: {:ok, [constraint()]}
  def list(opts \\ []) do
    init()

    constraints =
      :ets.tab2list(@table)
      |> Enum.map(fn {_id, constraint} -> constraint end)
      |> maybe_filter_type(Keyword.get(opts, :type))
      |> maybe_filter_severity(Keyword.get(opts, :severity))

    {:ok, constraints}
  end

  @doc """
  Evaluates a subject against a single constraint.

  For numeric subjects, checks if the value exceeds the threshold.
  For map subjects, extracts the relevant field based on constraint name.
  """
  @spec evaluate(term(), constraint()) :: :pass | {:fail, map()}
  def evaluate(subject, constraint) do
    value = extract_value(subject, constraint)

    if violates?(value, constraint) do
      {:fail,
       %{
         constraint_id: constraint.id,
         constraint_name: constraint.name,
         severity: constraint.severity,
         value: value,
         threshold: constraint.threshold,
         message: "#{constraint.name}: value #{value} exceeds threshold #{constraint.threshold}",
         timestamp: DateTime.utc_now()
       }}
    else
      :pass
    end
  end

  @doc """
  Evaluates a subject against all registered constraints.
  """
  @spec evaluate_all(term(), keyword()) ::
          {:ok, %{safe: boolean(), violations: [map()], constraints_checked: non_neg_integer()}}
  def evaluate_all(subject, opts \\ []) do
    {:ok, constraints} = list(opts)

    violations =
      constraints
      |> Enum.flat_map(fn constraint ->
        case evaluate(subject, constraint) do
          :pass -> []
          {:fail, violation} -> [violation]
        end
      end)

    has_hard_violations =
      Enum.any?(violations, fn v ->
        constraint = Enum.find(constraints, fn c -> c.id == v.constraint_id end)
        constraint != nil and constraint.type == :hard
      end)

    {:ok,
     %{
       safe: not has_hard_violations,
       violations: violations,
       constraints_checked: length(constraints)
     }}
  end

  @doc """
  Validates a constraint specification map.
  """
  @spec validate(map()) :: {:ok, map()} | {:error, term()}
  def validate(spec) do
    with :ok <- check_is_map(spec),
         :ok <- check_has_key(spec, :name, :missing_name),
         :ok <- check_has_key(spec, :type, :missing_type),
         :ok <- check_in(spec[:type], [:hard, :soft], :invalid_type),
         :ok <- check_has_key(spec, :severity, :missing_severity),
         :ok <-
           check_in(spec[:severity], [:critical, :high, :medium, :low], :invalid_severity),
         :ok <- check_has_key(spec, :threshold, :missing_threshold),
         :ok <- check_is_number(spec[:threshold]),
         :ok <- check_in_range(spec[:threshold], 0.0, 1.0, :threshold_out_of_range) do
      {:ok, spec}
    end
  end

  defp check_is_map(spec) when is_map(spec), do: :ok
  defp check_is_map(_), do: {:error, :invalid_spec}

  defp check_has_key(map, key, error) do
    if Map.has_key?(map, key), do: :ok, else: {:error, error}
  end

  defp check_in(value, allowed, error) do
    if value in allowed, do: :ok, else: {:error, error}
  end

  defp check_is_number(value) when is_number(value), do: :ok
  defp check_is_number(_), do: {:error, :invalid_threshold}

  defp check_in_range(value, min, max, error) do
    if value >= min and value <= max, do: :ok, else: {:error, error}
  end

  @spec extract_value(term(), constraint()) :: float()
  defp extract_value(subject, _constraint) when is_number(subject) do
    subject / 1.0
  end

  defp extract_value(subject, constraint) when is_map(subject) do
    name = constraint.name

    value =
      Map.get(subject, name, nil) ||
        Map.get(subject, safe_atom_key(name), nil) ||
        0.0

    value / 1.0
  rescue
    ArgumentError -> 0.0
  end

  defp extract_value(_subject, _constraint), do: 0.0

  @spec safe_atom_key(String.t()) :: atom()
  defp safe_atom_key(name) when is_binary(name) do
    String.to_existing_atom(name)
  rescue
    ArgumentError -> :"__unknown_#{name}"
  end

  defp safe_atom_key(name) when is_atom(name), do: name

  @spec violates?(float(), constraint()) :: boolean()
  defp violates?(value, constraint) do
    value > constraint.threshold
  end

  @spec generate_id() :: String.t()
  defp generate_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  @spec maybe_filter_type([constraint()], atom() | nil) :: [constraint()]
  defp maybe_filter_type(constraints, nil), do: constraints
  defp maybe_filter_type(constraints, type), do: Enum.filter(constraints, &(&1.type == type))

  @spec maybe_filter_severity([constraint()], atom() | nil) :: [constraint()]
  defp maybe_filter_severity(constraints, nil), do: constraints

  defp maybe_filter_severity(constraints, severity),
    do: Enum.filter(constraints, &(&1.severity == severity))
end
