defmodule PrismaticWeb.Schemas.LlmCosts do
  @moduledoc """
  Schema for LLM Costs - detailed cost tracking for LLM operations.

  Costs track the financial cost of each turn, including token counts,
  pricing models, and currency information for comprehensive cost analysis.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Schemas.LlmTurns

  @type t :: %__MODULE__{
          id: String.t(),
          turn_id: String.t(),
          provider: String.t(),
          model: String.t(),
          input_tokens: integer(),
          output_tokens: integer(),
          unit_price_input: Decimal.t(),
          unit_price_output: Decimal.t(),
          total_price: Decimal.t(),
          currency: String.t(),
          turn: LlmTurns.t(),
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :turn]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "llm_costs" do
    field(:provider, :string)
    field(:model, :string)
    field(:input_tokens, :integer)
    field(:output_tokens, :integer)
    field(:unit_price_input, :decimal)
    field(:unit_price_output, :decimal)
    field(:total_price, :decimal)
    field(:currency, :string)

    belongs_to(:turn, LlmTurns)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a cost record.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(cost, attrs) do
    cost
    |> cast(attrs, [
      :turn_id,
      :provider,
      :model,
      :input_tokens,
      :output_tokens,
      :unit_price_input,
      :unit_price_output,
      :total_price,
      :currency
    ])
    |> validate_required([
      :turn_id,
      :provider,
      :model,
      :input_tokens,
      :output_tokens,
      :unit_price_input,
      :unit_price_output,
      :total_price,
      :currency
    ])
    |> validate_length(:provider, min: 1, max: 50)
    |> validate_length(:model, min: 1, max: 100)
    |> validate_length(:currency, is: 3)
    |> validate_number(:input_tokens, greater_than_or_equal_to: 0)
    |> validate_number(:output_tokens, greater_than_or_equal_to: 0)
    |> validate_number(:unit_price_input, greater_than_or_equal_to: 0)
    |> validate_number(:unit_price_output, greater_than_or_equal_to: 0)
    |> validate_number(:total_price, greater_than_or_equal_to: 0)
    |> validate_currency()
    |> foreign_key_constraint(:turn_id)
  end

  defp validate_currency(changeset) do
    validate_change(changeset, :currency, fn :currency, currency ->
      if currency =~ ~r/^[A-Z]{3}$/ do
        []
      else
        [currency: "must be a 3-letter uppercase currency code"]
      end
    end)
  end
end
