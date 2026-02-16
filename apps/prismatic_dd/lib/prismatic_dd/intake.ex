defmodule PrismaticDd.Intake do
  @moduledoc """
  Structured intake schema for M&A Due Diligence.

  Validates incoming DD requests with strict server-side rules.
  Uses Ecto embedded_schema for validation only (no database persistence).
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type deal_type :: :acquisition | :investment | :partnership | :other
  @type deal_size_range :: :under_1m | :range_1m_10m | :range_10m_50m | :over_50m
  @type urgency :: :standard | :expedited | :urgent

  @deal_types ~w(acquisition investment partnership other)a
  @deal_size_ranges ~w(under_1m range_1m_10m range_10m_50m over_50m)a
  @urgencies ~w(standard expedited urgent)a

  @primary_key false
  embedded_schema do
    field :deal_type, Ecto.Enum, values: @deal_types
    field :deal_size_range, Ecto.Enum, values: @deal_size_ranges
    field :jurisdiction, :string
    field :target_entity, :string
    field :key_people, :string
    field :risk_hypothesis, :string
    field :urgency, Ecto.Enum, values: @urgencies, default: :standard
    field :contact_email, :string
    field :consent, :boolean, default: false
  end

  @required_fields ~w(deal_type deal_size_range jurisdiction target_entity risk_hypothesis contact_email consent)a
  @optional_fields ~w(key_people urgency)a

  @doc """
  Creates a changeset for validating intake parameters.
  """
  @spec changeset(map()) :: Ecto.Changeset.t()
  def changeset(attrs \\ %{}) do
    %__MODULE__{}
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:deal_type, @deal_types)
    |> validate_inclusion(:deal_size_range, @deal_size_ranges)
    |> validate_inclusion(:urgency, @urgencies)
    |> validate_length(:jurisdiction, min: 2, max: 100)
    |> validate_length(:target_entity, min: 2, max: 200)
    |> validate_length(:risk_hypothesis, min: 20, max: 2000)
    |> validate_length(:key_people, max: 2000)
    |> validate_email(:contact_email)
    |> validate_consent(:consent)
  end

  @doc """
  Returns the list of valid deal types.
  """
  @spec deal_types() :: [deal_type()]
  def deal_types, do: @deal_types

  @doc """
  Returns the list of valid deal size ranges.
  """
  @spec deal_size_ranges() :: [deal_size_range()]
  def deal_size_ranges, do: @deal_size_ranges

  @doc """
  Returns the list of valid urgency levels.
  """
  @spec urgencies() :: [urgency()]
  def urgencies, do: @urgencies

  @doc """
  Returns a human-readable label for a deal type.
  """
  @spec deal_type_label(deal_type()) :: String.t()
  def deal_type_label(:acquisition), do: "Acquisition"
  def deal_type_label(:investment), do: "Investment"
  def deal_type_label(:partnership), do: "Partnership"
  def deal_type_label(:other), do: "Other"

  @doc """
  Returns a human-readable label for a deal size range.
  """
  @spec deal_size_label(deal_size_range()) :: String.t()
  def deal_size_label(:under_1m), do: "Under 1M"
  def deal_size_label(:range_1m_10m), do: "1M - 10M"
  def deal_size_label(:range_10m_50m), do: "10M - 50M"
  def deal_size_label(:over_50m), do: "50M+"

  @doc """
  Returns a human-readable label for urgency.
  """
  @spec urgency_label(urgency()) :: String.t()
  def urgency_label(:standard), do: "Standard (2-4 weeks)"
  def urgency_label(:expedited), do: "Expedited (1-2 weeks)"
  def urgency_label(:urgent), do: "Urgent (3-5 days)"

  @doc """
  Parses key_people string into a list, splitting by newlines and commas.
  """
  @spec parse_key_people(String.t() | nil) :: [String.t()]
  def parse_key_people(nil), do: []
  def parse_key_people(""), do: []

  def parse_key_people(str) when is_binary(str) do
    str
    |> String.split(~r/[\n,]+/)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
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

  defp validate_consent(changeset, field) do
    validate_change(changeset, field, fn _field, value ->
      if value == true do
        []
      else
        [{field, "you must consent to proceed"}]
      end
    end)
  end
end
