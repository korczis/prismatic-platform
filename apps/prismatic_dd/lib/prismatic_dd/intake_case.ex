defmodule PrismaticDd.IntakeCase do
  @moduledoc """
  Represents a DD case created from M&A intake.

  Stores validated intake payload, derived executive frame,
  and case lifecycle metadata. Backed by ETS.
  """

  @type status :: :new | :triage | :active | :closed

  @type t :: %__MODULE__{
          id: String.t(),
          status: status(),
          intake: map(),
          executive_frame: map(),
          created_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  defstruct [
    :id,
    :intake,
    :executive_frame,
    status: :new,
    created_at: nil,
    updated_at: nil
  ]

  alias PrismaticDd.ExecutiveFrame

  @ets_table :prismatic_dd_intake_cases

  @doc """
  Initializes the ETS table for intake cases. Idempotent.
  """
  @spec init() :: :ok
  def init do
    if :ets.whereis(@ets_table) == :undefined do
      :ets.new(@ets_table, [:named_table, :set, :public, read_concurrency: true])
    end

    :ok
  end

  @doc """
  Creates a new intake case from validated intake params.
  Generates the executive frame deterministically.
  """
  @spec create(map()) :: {:ok, t()} | {:error, term()}
  def create(intake_params) when is_map(intake_params) do
    init()
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    id = generate_id()

    frame = ExecutiveFrame.generate(intake_params)

    intake_case = %__MODULE__{
      id: id,
      status: :new,
      intake: intake_params,
      executive_frame: frame,
      created_at: now,
      updated_at: now
    }

    :ets.insert(@ets_table, {id, intake_case})

    :telemetry.execute(
      [:prismatic, :dd, :case, :created],
      %{count: 1},
      %{case_id: id, deal_type: Map.get(intake_params, :deal_type)}
    )

    {:ok, intake_case}
  end

  @doc """
  Retrieves an intake case by ID.
  """
  @spec get(String.t()) :: {:ok, t()} | {:error, :not_found}
  def get(id) do
    init()

    case :ets.lookup(@ets_table, id) do
      [{^id, intake_case}] ->
        :telemetry.execute(
          [:prismatic, :dd, :case, :viewed],
          %{count: 1},
          %{case_id: id}
        )

        {:ok, intake_case}

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Lists all intake cases, most recent first.
  """
  @spec list() :: [t()]
  def list do
    init()

    @ets_table
    |> :ets.tab2list()
    |> Enum.map(fn {_id, case_data} -> case_data end)
    |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
  end

  @doc """
  Updates the status of an intake case.
  """
  @spec update_status(String.t(), status()) :: {:ok, t()} | {:error, :not_found}
  def update_status(id, status) when status in [:new, :triage, :active, :closed] do
    case get(id) do
      {:ok, intake_case} ->
        updated = %{
          intake_case
          | status: status,
            updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        :ets.insert(@ets_table, {id, updated})
        {:ok, updated}

      error ->
        error
    end
  end

  defp generate_id do
    :crypto.strong_rand_bytes(16)
    |> Base.hex_encode32(case: :lower, padding: false)
    |> String.slice(0, 20)
  end
end
