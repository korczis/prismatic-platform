defmodule PrismaticDd.Schemas.Deal do
  @moduledoc """
  Ecto schema for seller-side M&A deals.

  Represents a deal lifecycle from preparation through closing.
  Each deal has a dataroom with documents and a Q&A workflow.

  ## Phases

  - `preparation` - Initial setup, document gathering
  - `dataroom_live` - Dataroom open, documents accessible
  - `qa_active` - Buyer Q&A in progress
  - `negotiation` - Terms negotiation phase
  - `signing` - Final document signing
  - `closing` - Deal completion and handover

  ## Status

  - `active` - Deal in progress
  - `paused` - Temporarily paused
  - `completed` - Successfully closed
  - `cancelled` - Deal terminated
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @phases ~w(preparation dataroom_live qa_active negotiation signing closing)
  @statuses ~w(active paused completed cancelled)

  schema "dd_deals" do
    field(:name, :string)
    field(:code_name, :string)
    field(:description, :string)
    field(:phase, :string, default: "preparation")
    field(:status, :string, default: "active")
    field(:target_entity_name, :string)
    field(:locale, :string, default: "en")
    field(:metadata, :map, default: %{})

    has_many(:documents, PrismaticDd.Schemas.DataroomDocument, foreign_key: :deal_id)
    has_many(:questions, PrismaticDd.Schemas.QAQuestion, foreign_key: :deal_id)
    has_many(:activity_events, PrismaticDd.Schemas.DdActivityEvent, foreign_key: :deal_id)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(name)a
  @optional_fields ~w(code_name description phase status target_entity_name locale metadata)a

  @doc """
  Changeset for creating/updating deals.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(deal, attrs) do
    deal
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:phase, @phases)
    |> validate_inclusion(:status, @statuses)
    |> validate_inclusion(:locale, ~w(en cs))
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:code_name, max: 100)
    |> unique_constraint(:code_name, name: :dd_deals_code_name_index)
  end

  @doc """
  Returns valid deal phases in order.
  """
  @spec phases() :: [String.t()]
  def phases, do: @phases

  @doc """
  Returns valid deal statuses.
  """
  @spec statuses() :: [String.t()]
  def statuses, do: @statuses

  @doc """
  Returns the next phase in the deal lifecycle, or nil if at closing.

  ## Examples

      iex> PrismaticDd.Schemas.Deal.next_phase("preparation")
      "dataroom_live"

      iex> PrismaticDd.Schemas.Deal.next_phase("closing")
      nil

  """
  @spec next_phase(String.t()) :: String.t() | nil
  def next_phase(current_phase) do
    idx = Enum.find_index(@phases, &(&1 == current_phase))

    if idx && idx < length(@phases) - 1 do
      Enum.at(@phases, idx + 1)
    end
  end
end
