defmodule Prismatic.Hawkeye.Customer do
  @moduledoc """
  Schema and business logic for HAWKEYE beta customers.

  Manages API keys, rate limits, quotas, and usage tracking for beta customers
  with three tiers: starter, growth, and enterprise.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "hawkeye_customers" do
    field :name, :string
    field :company_name, :string
    field :company_domain, :string
    field :tier, Ecto.Enum, values: [:starter, :growth, :enterprise]
    field :status, :string, default: "active"
    field :api_key, :string
    field :api_secret_hash, :string
    field :beacon_script_id, :string

    # Rate limiting
    field :rate_limit_per_minute, :integer, default: 60
    field :rate_limit_per_hour, :integer, default: 1000
    field :rate_limit_per_day, :integer, default: 10000

    # Quotas
    field :monthly_event_quota, :integer, default: 10000
    field :data_retention_days, :integer, default: 30
    field :max_sessions_per_month, :integer, default: 1000

    # Features
    field :features, {:array, :string}, default: []
    field :allowed_domains, {:array, :string}, default: []

    # Contact
    field :billing_email, :string
    field :technical_contact_email, :string
    field :technical_contact_name, :string

    # Beta program
    field :is_beta_customer, :boolean, default: false
    field :beta_feedback_enabled, :boolean, default: true
    field :beta_expires_at, :utc_datetime

    # Analytics
    field :total_events_processed, :integer, default: 0
    field :total_sessions_tracked, :integer, default: 0
    field :last_activity_at, :utc_datetime

    field :metadata, :map, default: %{}

    timestamps()
  end

  @required_fields ~w(name company_name tier api_key api_secret_hash)a
  @optional_fields ~w(company_domain status beacon_script_id rate_limit_per_minute
                      rate_limit_per_hour rate_limit_per_day monthly_event_quota
                      data_retention_days max_sessions_per_month features allowed_domains
                      billing_email technical_contact_email technical_contact_name
                      is_beta_customer beta_feedback_enabled beta_expires_at
                      total_events_processed total_sessions_tracked last_activity_at metadata)a

  @doc """
  Creates a changeset for customer creation/update.
  """
  def changeset(customer, attrs) do
    customer
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:tier, [:starter, :growth, :enterprise])
    |> validate_inclusion(:status, ["active", "suspended", "cancelled"])
    |> validate_format(:billing_email, ~r/@/)
    |> validate_format(:technical_contact_email, ~r/@/)
    |> validate_format(:company_domain, ~r/^[a-z0-9]+([\-\.]{1}[a-z0-9]+)*\.[a-z]{2,}$/i)
    |> unique_constraint(:api_key)
    |> unique_constraint(:company_domain)
    |> apply_tier_defaults()
  end

  @doc """
  Generates a new API key for a customer.
  Returns {api_key, api_secret} tuple.
  """
  def generate_api_credentials do
    api_key = "hk_" <> generate_token(32)
    api_secret = "hks_" <> generate_token(48)

    {api_key, api_secret}
  end

  @doc """
  Hashes the API secret for storage.
  """
  def hash_api_secret(secret) do
    Bcrypt.hash_pwd_salt(secret)
  end

  @doc """
  Verifies an API secret against its hash.
  """
  def verify_api_secret(secret, hash) do
    Bcrypt.verify_pass(secret, hash)
  end

  @doc """
  Generates a beacon script ID for the customer.
  """
  def generate_beacon_script_id do
    "beacon_" <> generate_token(16)
  end

  # Apply tier-specific defaults
  defp apply_tier_defaults(changeset) do
    case get_field(changeset, :tier) do
      :starter ->
        changeset
        |> put_change(:rate_limit_per_minute, 30)
        |> put_change(:rate_limit_per_hour, 500)
        |> put_change(:rate_limit_per_day, 5000)
        |> put_change(:monthly_event_quota, 10_000)
        |> put_change(:data_retention_days, 7)
        |> put_change(:max_sessions_per_month, 1_000)
        |> put_change(:features, ["basic_analytics", "visitor_tracking"])

      :growth ->
        changeset
        |> put_change(:rate_limit_per_minute, 60)
        |> put_change(:rate_limit_per_hour, 1000)
        |> put_change(:rate_limit_per_day, 10_000)
        |> put_change(:monthly_event_quota, 100_000)
        |> put_change(:data_retention_days, 30)
        |> put_change(:max_sessions_per_month, 10_000)
        |> put_change(:features, ["basic_analytics", "visitor_tracking", "enrichment",
                                 "role_inference", "company_identification"])

      :enterprise ->
        changeset
        |> put_change(:rate_limit_per_minute, 300)
        |> put_change(:rate_limit_per_hour, 5000)
        |> put_change(:rate_limit_per_day, 100_000)
        |> put_change(:monthly_event_quota, 1_000_000)
        |> put_change(:data_retention_days, 90)
        |> put_change(:max_sessions_per_month, 100_000)
        |> put_change(:features, ["basic_analytics", "visitor_tracking", "enrichment",
                                 "role_inference", "company_identification", "epistemic_analysis",
                                 "custom_integrations", "api_access", "white_label"])

      _ ->
        changeset
    end
  end

  defp generate_token(length) do
    :crypto.strong_rand_bytes(length)
    |> Base.url_encode64(padding: false)
    |> binary_part(0, length)
  end
end