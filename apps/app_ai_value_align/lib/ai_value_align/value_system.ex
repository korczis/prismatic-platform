defmodule AppAiValueAlign.ValueSystem do
  @moduledoc """
  Value system definitions with dimensional analysis.

  A value system comprises named dimensions, each with weight, ideal point,
  and tolerance. Systems are stored in ETS for fast access.
  """

  @type dimension :: %{
          name: String.t(),
          weight: float(),
          ideal: float(),
          tolerance: float()
        }

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          dimensions: [dimension()],
          created_at: DateTime.t(),
          metadata: map()
        }

  @enforce_keys [:id, :name, :dimensions]
  defstruct [:id, :name, :dimensions, :created_at, metadata: %{}]

  @table :ai_value_align_systems

  @spec init() :: :ok
  def init do
    if :ets.info(@table) == :undefined do
      :ets.new(@table, [:named_table, :set, :public, read_concurrency: true])
    end

    :ok
  end

  @spec create(map()) :: {:ok, t()} | {:error, term()}
  def create(spec) do
    init()

    with {:ok, validated} <- validate(spec) do
      system = %__MODULE__{
        id: generate_id(),
        name: validated.name,
        dimensions: validated.dimensions,
        created_at: DateTime.utc_now()
      }

      :ets.insert(@table, {system.id, system})
      {:ok, system}
    end
  end

  @spec get(String.t()) :: {:ok, t()} | {:error, :not_found}
  def get(system_id) do
    init()

    case :ets.lookup(@table, system_id) do
      [{^system_id, system}] -> {:ok, system}
      [] -> {:error, :not_found}
    end
  end

  @spec list() :: {:ok, [t()]}
  def list do
    init()
    systems = :ets.tab2list(@table) |> Enum.map(fn {_id, system} -> system end)
    {:ok, systems}
  end

  @spec validate(map()) :: {:ok, map()} | {:error, term()}
  def validate(spec) do
    cond do
      not is_map(spec) ->
        {:error, :invalid_spec}

      not Map.has_key?(spec, :name) ->
        {:error, :missing_name}

      not Map.has_key?(spec, :dimensions) ->
        {:error, :missing_dimensions}

      not is_list(spec.dimensions) ->
        {:error, :invalid_dimensions}

      Enum.empty?(spec.dimensions) ->
        {:error, :empty_dimensions}

      not valid_weights?(spec.dimensions) ->
        {:error, :invalid_weights}

      true ->
        {:ok, spec}
    end
  end

  @spec total_weight([dimension()]) :: float()
  def total_weight(dimensions) do
    Enum.reduce(dimensions, 0.0, fn dim, acc -> acc + Map.get(dim, :weight, 0.0) end)
  end

  @spec valid_weights?([dimension()]) :: boolean()
  defp valid_weights?(dimensions) do
    total = total_weight(dimensions)
    abs(total - 1.0) < 0.01
  end

  @spec generate_id() :: String.t()
  defp generate_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end
end
