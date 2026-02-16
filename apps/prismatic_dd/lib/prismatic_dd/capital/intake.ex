defmodule PrismaticDd.Capital.Intake do
  @moduledoc """
  Structured intake schema for M&A Capital Risk Gateway.

  Validates incoming capital due diligence requests with strict
  server-side rules. Uses Ecto embedded_schema for validation only.

  All enum fields use atoms. No free-form ambiguity permitted.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @type transaction_type :: :acquisition | :investment | :partnership | :merger | :divestiture | :other
  @type capital_size_range :: :under_1m | :range_1m_10m | :range_10m_50m | :range_50m_100m | :over_100m
  @type urgency_level :: :standard | :expedited | :urgent | :critical
  @type confidentiality_level :: :standard | :restricted | :highly_restricted

  @transaction_types ~w(acquisition investment partnership merger divestiture other)a
  @capital_size_ranges ~w(under_1m range_1m_10m range_10m_50m range_50m_100m over_100m)a
  @urgency_levels ~w(standard expedited urgent critical)a
  @confidentiality_levels ~w(standard restricted highly_restricted)a

  @primary_key false
  embedded_schema do
    field(:transaction_type, Ecto.Enum, values: @transaction_types)
    field(:capital_size_range, Ecto.Enum, values: @capital_size_ranges)
    field(:jurisdiction, :string)
    field(:target_entity, :string)
    field(:stakeholders, {:array, :string}, default: [])
    field(:risk_hypothesis, :string)
    field(:urgency_level, Ecto.Enum, values: @urgency_levels, default: :standard)
    field(:confidentiality_level, Ecto.Enum, values: @confidentiality_levels, default: :standard)
    field(:contact_email, :string)
    field(:consent, :boolean)
  end

  @required_fields ~w(transaction_type capital_size_range jurisdiction target_entity risk_hypothesis contact_email consent)a
  @optional_fields ~w(stakeholders urgency_level confidentiality_level)a

  @doc """
  Creates a changeset for validating capital intake parameters.
  """
  @spec changeset(map()) :: Ecto.Changeset.t()
  def changeset(attrs \\ %{}) do
    %__MODULE__{}
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:transaction_type, @transaction_types)
    |> validate_inclusion(:capital_size_range, @capital_size_ranges)
    |> validate_inclusion(:urgency_level, @urgency_levels)
    |> validate_inclusion(:confidentiality_level, @confidentiality_levels)
    |> validate_length(:jurisdiction, min: 2, max: 100)
    |> validate_length(:target_entity, min: 2, max: 200)
    |> validate_length(:risk_hypothesis, min: 20, max: 5000)
    |> validate_stakeholders()
    |> validate_email(:contact_email)
    |> validate_consent()
  end

  @spec transaction_types() :: [transaction_type()]
  def transaction_types, do: @transaction_types

  @spec capital_size_ranges() :: [capital_size_range()]
  def capital_size_ranges, do: @capital_size_ranges

  @spec urgency_levels() :: [urgency_level()]
  def urgency_levels, do: @urgency_levels

  @spec confidentiality_levels() :: [confidentiality_level()]
  def confidentiality_levels, do: @confidentiality_levels

  @spec transaction_type_label(transaction_type()) :: String.t()
  def transaction_type_label(:acquisition), do: "Acquisition"
  def transaction_type_label(:investment), do: "Investment"
  def transaction_type_label(:partnership), do: "Partnership"
  def transaction_type_label(:merger), do: "Merger"
  def transaction_type_label(:divestiture), do: "Divestiture"
  def transaction_type_label(:other), do: "Other"

  @spec capital_size_label(capital_size_range()) :: String.t()
  def capital_size_label(:under_1m), do: "Under 1M"
  def capital_size_label(:range_1m_10m), do: "1M - 10M"
  def capital_size_label(:range_10m_50m), do: "10M - 50M"
  def capital_size_label(:range_50m_100m), do: "50M - 100M"
  def capital_size_label(:over_100m), do: "100M+"

  @spec urgency_label(urgency_level()) :: String.t()
  def urgency_label(:standard), do: "Standard (2-4 weeks)"
  def urgency_label(:expedited), do: "Expedited (1-2 weeks)"
  def urgency_label(:urgent), do: "Urgent (3-5 days)"
  def urgency_label(:critical), do: "Critical (24-48 hours)"

  @spec confidentiality_label(confidentiality_level()) :: String.t()
  def confidentiality_label(:standard), do: "Standard"
  def confidentiality_label(:restricted), do: "Restricted"
  def confidentiality_label(:highly_restricted), do: "Highly Restricted"

  defp validate_stakeholders(changeset) do
    case get_field(changeset, :stakeholders) do
      nil ->
        changeset

      stakeholders when is_list(stakeholders) ->
        if Enum.any?(stakeholders, &(is_binary(&1) and String.trim(&1) == "")) do
          add_error(changeset, :stakeholders, "entries must not be empty")
        else
          changeset
        end

      _ ->
        changeset
    end
  end

  defp validate_email(changeset, field) do
    validate_change(changeset, field, fn _field, value ->
      if String.match?(value, ~r/^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$/) do
        []
      else
        [{field, "must be a valid email address"}]
      end
    end)
  end

  defp validate_consent(changeset) do
    if get_field(changeset, :consent) do
      changeset
    else
      add_error(changeset, :consent, "authorization consent is required")
    end
  end
end
