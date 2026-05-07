defmodule PrismaticPresales.MA.Deal do
  @moduledoc """
  M&A Deal schema and lifecycle management.

  Manages the complete lifecycle of M&A deals from screening through integration.
  """
  use Ecto.Schema

  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @type deal_status ::
          :screening | :preliminary | :comprehensive | :closing | :integration | :completed

  @type confidentiality_level :: :public | :confidential | :highly_confidential | :top_secret

  @deal_statuses [:screening, :preliminary, :comprehensive, :closing, :integration, :completed]
  @confidentiality_levels [:public, :confidential, :highly_confidential, :top_secret]
  @deal_types [:acquisition, :merger, :joint_venture, :divestiture, :strategic_partnership]

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "ma_deals" do
    field(:deal_id, :string)
    field(:code_name, :string)
    field(:target_company, :string)
    field(:acquirer, :string)
    field(:deal_value, :decimal)
    field(:currency, :string, default: "USD")
    field(:status, Ecto.Enum, values: @deal_statuses)
    field(:deal_type, Ecto.Enum, values: @deal_types)
    field(:strategic_rationale, :string)
    field(:expected_synergies, :decimal)
    field(:closing_date, :date)
    field(:team_members, {:array, :string}, default: [])
    field(:confidentiality_level, Ecto.Enum, values: @confidentiality_levels)
    field(:industry, :string)
    field(:geography, :string)
    field(:lead_advisor, :string)
    field(:progress_percentage, :integer, default: 0)
    field(:risk_level, Ecto.Enum, values: [:low, :medium, :high, :very_high])
    field(:metadata, :map, default: %{})

    timestamps(type: :utc_datetime)
  end

  @required_fields [:deal_id, :code_name, :target_company, :status]
  @optional_fields [
    :acquirer,
    :deal_value,
    :currency,
    :deal_type,
    :strategic_rationale,
    :expected_synergies,
    :closing_date,
    :team_members,
    :confidentiality_level,
    :industry,
    :geography,
    :lead_advisor,
    :progress_percentage,
    :risk_level,
    :metadata
  ]

  @doc """
  Creates a changeset for a new deal.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(deal, attrs) do
    deal
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:status, @deal_statuses)
    |> validate_inclusion(:confidentiality_level, @confidentiality_levels)
    |> validate_number(:progress_percentage, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:deal_value, greater_than: 0)
    |> unique_constraint(:deal_id)
  end

  @doc """
  Creates a new deal with a generated ID.
  """
  @spec new(map()) :: Ecto.Changeset.t()
  def new(attrs) do
    deal_id = generate_deal_id()

    %__MODULE__{}
    |> changeset(Map.put(attrs, :deal_id, deal_id))
  end

  @doc """
  Updates deal status and progress.
  """
  @spec update_status(t(), deal_status(), integer()) :: Ecto.Changeset.t()
  def update_status(deal, status, progress \\ nil) do
    progress = progress || status_to_progress(status)

    deal
    |> changeset(%{status: status, progress_percentage: progress})
  end

  @doc """
  Returns the list of valid deal statuses.
  """
  @spec statuses() :: [deal_status()]
  def statuses, do: @deal_statuses

  @doc """
  Returns the list of valid confidentiality levels.
  """
  @spec confidentiality_levels() :: [confidentiality_level()]
  def confidentiality_levels, do: @confidentiality_levels

  # Private functions

  defp generate_deal_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "MA-#{timestamp}-#{random}"
  end

  defp status_to_progress(:screening), do: 10
  defp status_to_progress(:preliminary), do: 30
  defp status_to_progress(:comprehensive), do: 60
  defp status_to_progress(:closing), do: 85
  defp status_to_progress(:integration), do: 95
  defp status_to_progress(:completed), do: 100
end
