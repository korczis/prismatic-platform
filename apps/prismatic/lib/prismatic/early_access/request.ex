defmodule Prismatic.EarlyAccess.Request do
  @moduledoc """
  Early-access registration request schema.

  Captures limited early-access intake from the public landing page: who is
  asking, which organization they represent, their analyst role, the primary
  use case, and an optional free-form message plus an explicit consent flag.

  Persisted to `early_access_requests` with a unique email constraint so the
  same address cannot register twice.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @statuses ~w(pending reviewing invited declined)

  @use_cases ~w(osint due_diligence ma investment supplier_risk critical_infra technical_investigation other)

  @type t :: %__MODULE__{}

  schema "early_access_requests" do
    field(:email, :string)
    field(:name, :string)
    field(:organization, :string)
    field(:role, :string)
    field(:use_case, :string)
    field(:message, :string)
    field(:consent, :boolean, default: false)
    field(:status, :string, default: "pending")

    timestamps(type: :utc_datetime)
  end

  @doc """
  Builds a changeset for an early-access request.

  Validates required fields (`name`, `email`, `use_case`, `consent`), enforces
  an email format, requires explicit consent acceptance, applies length limits,
  and normalizes the email (trim + downcase).
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(request, attrs) do
    request
    # NOTE: :status is intentionally NOT castable — it must never be set from
    # user input (mass-assignment / privilege escalation). It defaults to
    # "pending" via the schema and is transitioned only by trusted server code.
    |> cast(attrs, [:email, :name, :organization, :role, :use_case, :message, :consent])
    |> validate_required([:name, :email, :use_case])
    |> validate_consent()
    # Normalize (trim + downcase) BEFORE format validation so a value with
    # surrounding whitespace is accepted, then validated against the no-space rule.
    |> normalize_email()
    |> validate_email()
    |> validate_inclusion(:use_case, @use_cases, message: "vyberte platný případ užití")
    |> validate_length(:name, min: 2, max: 120)
    |> validate_length(:organization, max: 160)
    |> validate_length(:role, max: 120)
    |> validate_length(:message, max: 4000)
    |> unique_constraint(:email)
  end

  # Single source of truth for consent: an absent or false value is rejected
  # with one Czech message. Not in `validate_required` to avoid a duplicate
  # "can't be blank" error on the same field.
  defp validate_consent(changeset) do
    case get_field(changeset, :consent) do
      true -> changeset
      _ -> add_error(changeset, :consent, "musíte souhlasit se zpracováním údajů")
    end
  end

  defp validate_email(changeset) do
    changeset
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "musí obsahovat @ a být bez mezer")
    |> validate_length(:email, max: 160)
  end

  defp normalize_email(changeset) do
    case get_change(changeset, :email) do
      nil ->
        changeset

      email when is_binary(email) ->
        put_change(changeset, :email, email |> String.trim() |> String.downcase())
    end
  end

  @doc "Returns the list of valid early-access statuses."
  @spec statuses() :: [String.t()]
  def statuses, do: @statuses

  @doc "Returns the list of valid primary use cases."
  @spec use_cases() :: [String.t()]
  def use_cases, do: @use_cases
end
