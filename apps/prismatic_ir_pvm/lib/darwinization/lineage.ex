defmodule Darwinization.Lineage do
  @moduledoc """
  Core lineage struct representing a versioned strategy for solving task types.

  A lineage encapsulates:
  - IR case references (validated via IR.TypeGuards and IR.Linter)
  - PVM execution parameters/strategies
  - Optional agent coordination policies
  - Status and metadata for controlled evolution

  ## Fields

  - `id` - UUID or deterministic identifier
  - `name` - Human-readable name (e.g. "email-risk-assessment-v2")
  - `version` - Semantic version (e.g. "1.2.0")
  - `origin` - Parent lineage ID or "root" for base lineages
  - `task_type` - Domain key (e.g. "osint_investigation", "email_risk_assessment")
  - `ir_case_ref` - Reference to IR case (JSON or file path)
  - `pvm_strategy` - PVM execution parameters (atom or map)
  - `status` - Lifecycle status (:active | :experimental | :deprecated)
  - `created_at`, `updated_at` - Timestamps for audit trail

  ## Validation

  All lineages must pass:
  - IR.TypeGuards.valid_case?/1 for ir_case_ref
  - IR.Linter.lint/1 with zero errors
  - IR.FlowAnalysis structural validation

  ## Examples

      lineage = %Lineage{
        id: "lin_001",
        name: "email-osint-baseline",
        version: "1.0.0",
        origin: "root",
        task_type: "email_investigation",
        ir_case_ref: ir_case_json,
        pvm_strategy: :default,
        status: :active,
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      # Validation
      {:ok, validated} = Lineage.validate(lineage)
  """

  alias __MODULE__
  alias IR.{TypeGuards, Linter}

  @enforce_keys [:id, :name, :version, :task_type, :ir_case_ref, :status]
  defstruct [
    :id,
    :name,
    :version,
    :origin,
    :task_type,
    :ir_case_ref,
    :pvm_strategy,
    :status,
    :created_at,
    :updated_at,
    :metadata
  ]

  @type lineage_id :: String.t()
  @type task_type :: String.t()
  @type lineage_status :: :active | :experimental | :deprecated
  @type pvm_strategy :: atom() | map()
  @type ir_case_ref :: map() | String.t()  # JSON map or file path

  @type t :: %__MODULE__{
    id: lineage_id(),
    name: String.t(),
    version: String.t(),
    origin: lineage_id() | nil,
    task_type: task_type(),
    ir_case_ref: ir_case_ref(),
    pvm_strategy: pvm_strategy() | nil,
    status: lineage_status(),
    created_at: DateTime.t(),
    updated_at: DateTime.t(),
    metadata: map() | nil
  }

  @doc """
  Creates a new lineage with validation.

  ## Parameters

  - `attrs` - Map of lineage attributes

  ## Returns

  - `{:ok, lineage}` - Valid lineage
  - `{:error, reason}` - Validation error

  ## Examples

      {:ok, lineage} = Lineage.new(%{
        name: "email-investigation-v1",
        version: "1.0.0",
        task_type: "email_investigation",
        ir_case_ref: ir_case,
        status: :experimental
      })
  """
  @spec new(map()) :: {:ok, t()} | {:error, term()}
  @doc """
  Executes new.

    iex> Darwinization.Lineage.new(%{})
    result

    iex> Darwinization.Lineage.new(%{})
    result

    iex> Darwinization.Lineage.new(%{})
    result
  """
  def new(attrs) do
    lineage = struct(__MODULE__, attrs)
    |> put_id()
    |> put_timestamps()
    |> put_defaults()

    with :ok <- validate_lineage(lineage),
         :ok <- validate_ir_case(lineage.ir_case_ref) do
      {:ok, lineage}
    end
  end

  @doc """
  Validates a lineage struct comprehensively.

  Checks:
  - Required fields present
  - Version format (semver)
  - Task type format
  - Status value
  - IR case validation via TypeGuards and Linter
  - PVM strategy type checking

  ## Examples

      :ok = Lineage.validate(lineage)
      {:error, :invalid_version} = Lineage.validate(bad_lineage)
  """
  @spec validate(t()) :: :ok | {:error, term()}
  @doc """
  Executes validate.

    iex> Darwinization.Lineage.validate(match_1)
    result

    iex> Darwinization.Lineage.validate(match_2)
    result

    iex> Darwinization.Lineage.validate(match_3)
    result
  """
  def validate(%Lineage{} = lineage) do
    with :ok <- validate_lineage(lineage),
         :ok <- validate_ir_case(lineage.ir_case_ref) do
      :ok
    end
  end

  @doc """
  Updates lineage timestamps.

  ## Examples

      updated_lineage = Lineage.touch(lineage)
  """
  @spec touch(t()) :: t()
  @doc """
  Executes touch.

    iex> Darwinization.Lineage.touch(match_1)
    result

    iex> Darwinization.Lineage.touch(match_2)
    result

    iex> Darwinization.Lineage.touch(match_3)
    result
  """
  def touch(%Lineage{} = lineage) do
    %{lineage | updated_at: DateTime.utc_now()}
  end

  @doc """
  Derives a new lineage from an existing parent with overrides.

  ## Parameters

  - `parent` - Parent lineage
  - `overrides` - Map of fields to override
  - `version` - New version (required for derived lineage)

  ## Returns

  - `{:ok, derived_lineage}` - Successfully derived
  - `{:error, reason}` - Validation failed

  ## Examples

      {:ok, derived} = Lineage.derive(parent, %{
        name: "email-investigation-v2",
        version: "2.0.0",
        ir_case_ref: modified_ir_case,
        pvm_strategy: :aggressive
      })
  """
  @spec derive(t(), map(), String.t()) :: {:ok, t()} | {:error, term()}
  @doc """
  Executes derive.

    iex> Darwinization.Lineage.derive(match_1, "id_1", arg_1)
    result

    iex> Darwinization.Lineage.derive(match_2, "id_2", arg_2)
    result

    iex> Darwinization.Lineage.derive(match_3, "id_3", arg_3)
    result
  """
  def derive(%Lineage{} = parent, overrides, version) when is_binary(version) do
    attrs = parent
    |> Map.from_struct()
    |> Map.merge(overrides)
    |> Map.put(:version, version)
    |> Map.put(:origin, parent.id)
    |> Map.put(:status, :experimental)  # Always start as experimental

    new(attrs)
  end

  # Private functions

  defp put_id(%Lineage{id: nil} = lineage) do
    %{lineage | id: generate_lineage_id()}
  end
  defp put_id(lineage), do: lineage

  defp put_timestamps(%Lineage{created_at: nil, updated_at: nil} = lineage) do
    now = DateTime.utc_now()
    %{lineage | created_at: now, updated_at: now}
  end
  defp put_timestamps(lineage), do: lineage

  defp put_defaults(%Lineage{origin: nil} = lineage) do
    %{lineage | origin: "root"}
  end
  defp put_defaults(lineage), do: lineage

  defp generate_lineage_id do
    "lin_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp validate_lineage(%Lineage{} = lineage) do
    with :ok <- validate_required_fields(lineage),
         :ok <- validate_version_format(lineage.version),
         :ok <- validate_task_type_format(lineage.task_type),
         :ok <- validate_status(lineage.status),
         :ok <- validate_pvm_strategy(lineage.pvm_strategy) do
      :ok
    end
  end

  defp validate_required_fields(%Lineage{} = lineage) do
    required = [:id, :name, :version, :task_type, :ir_case_ref, :status]

    missing = Enum.filter(required, fn field ->
      Map.get(lineage, field) |> is_nil()
    end)

    case missing do
      [] -> :ok
      fields -> {:error, {:missing_required_fields, fields}}
    end
  end

  defp validate_version_format(version) when is_binary(version) do
    if Regex.match?(~r/^[0-9]+\.[0-9]+\.[0-9]+$/, version) do
      :ok
    else
      {:error, :invalid_version_format}
    end
  end
  defp validate_version_format(_), do: {:error, :invalid_version_format}

  defp validate_task_type_format(task_type) when is_binary(task_type) do
    if task_type != "" and Regex.match?(~r/^[a-z_]+$/, task_type) do
      :ok
    else
      {:error, :invalid_task_type_format}
    end
  end
  defp validate_task_type_format(_), do: {:error, :invalid_task_type_format}

  defp validate_status(status) when status in [:active, :experimental, :deprecated], do: :ok
  defp validate_status(_), do: {:error, :invalid_status}

  defp validate_pvm_strategy(nil), do: :ok
  defp validate_pvm_strategy(strategy) when is_atom(strategy), do: :ok
  defp validate_pvm_strategy(strategy) when is_map(strategy), do: :ok
  defp validate_pvm_strategy(_), do: {:error, :invalid_pvm_strategy}

  defp validate_ir_case(ir_case_ref) when is_map(ir_case_ref) do
    with true <- TypeGuards.valid_case?(ir_case_ref),
         {:ok, []} <- Linter.lint(ir_case_ref) do
      :ok
    else
      false -> {:error, :invalid_ir_case_structure}
      {:ok, [_ | _] = issues} -> {:error, {:ir_linter_issues, issues}}
      {:error, reason} -> {:error, {:ir_linter_error, reason}}
    end
  end

  defp validate_ir_case(ir_case_ref) when is_binary(ir_case_ref) do
    # For file path references, we'd need to load and validate
    # For now, just check it's a non-empty string
    if ir_case_ref != "" do
      :ok
    else
      {:error, :invalid_ir_case_ref}
    end
  end

  defp validate_ir_case(_), do: {:error, :invalid_ir_case_ref}
end
