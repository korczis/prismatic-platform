defmodule PrismaticWeb.Tenants.Tenant do
  @moduledoc """
  Tenant schema for multi-tenancy support using Triplex (PostgreSQL schema isolation).

  ## Multi-Tenancy Architecture

  **Strategy**: PostgreSQL schema-based isolation (shared database, separate schemas)
  **Library**: Triplex for schema management and resolution

  Each tenant gets:
  - Dedicated PostgreSQL schema (e.g., `tenant_acme_corp`)
  - Isolated data storage (users, cases, investigations)
  - Resource quotas and limits
  - Subscription tier management
  - Lifecycle management (trial → active → suspended → cancelled)

  ## Subscription Tiers

  - `:starter` - Basic tier with limited resources
  - `:professional` - Advanced features with higher quotas
  - `:enterprise` - Full features with custom quotas

  ## Resource Quotas

  All tiers include configurable quotas for:
  - Maximum users per tenant
  - Maximum cases/investigations per tenant
  - Storage limit (bytes)
  - API rate limits
  - Custom feature flags

  ## Lifecycle States

  - `:trial` - Trial period (14-30 days, configurable)
  - `:active` - Fully active subscription
  - `:suspended` - Temporarily suspended (payment issues, etc.)
  - `:cancelled` - Cancelled, pending deletion
  - `:deleted` - Soft-deleted, data retained for recovery period

  ## Tenant Resolution

  Supports multiple resolution strategies:
  - Subdomain-based: `acme.app.com` → tenant `acme`
  - Path-based: `/t/acme/dashboard` → tenant `acme`
  - Header-based: `X-Tenant-ID: uuid` → tenant by ID
  - JWT-based: Claims in authentication token
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @subscription_tiers [:starter, :professional, :enterprise]
  @lifecycle_states [:trial, :active, :suspended, :cancelled, :deleted]

  @type t :: %__MODULE__{
          id: binary() | nil,
          name: String.t() | nil,
          slug: String.t() | nil,
          schema_name: String.t() | nil,
          company_name: String.t() | nil,
          contact_email: String.t() | nil,
          contact_phone: String.t() | nil,
          website: String.t() | nil,
          subscription_tier: :starter | :professional | :enterprise,
          lifecycle_state: :trial | :active | :suspended | :cancelled | :deleted,
          trial_started_at: DateTime.t() | nil,
          trial_ends_at: DateTime.t() | nil,
          activated_at: DateTime.t() | nil,
          suspended_at: DateTime.t() | nil,
          cancelled_at: DateTime.t() | nil,
          deleted_at: DateTime.t() | nil,
          max_users: integer(),
          max_cases: integer(),
          max_storage_bytes: integer(),
          api_rate_limit: integer(),
          current_users: integer(),
          current_cases: integer(),
          current_storage_bytes: integer(),
          stripe_customer_id: String.t() | nil,
          stripe_subscription_id: String.t() | nil,
          billing_email: String.t() | nil,
          features: map(),
          settings: map(),
          metadata: map(),
          created_by_id: binary() | nil,
          updated_by_id: binary() | nil,
          inserted_at: NaiveDateTime.t() | nil,
          updated_at: NaiveDateTime.t() | nil
        }

  schema "tenants" do
    # Core tenant identification
    field(:name, :string)
    field(:slug, :string)
    field(:schema_name, :string)

    # Organization details
    field(:company_name, :string)
    field(:contact_email, :string)
    field(:contact_phone, :string)
    field(:website, :string)

    # Subscription management
    field(:subscription_tier, Ecto.Enum, values: @subscription_tiers, default: :starter)
    field(:lifecycle_state, Ecto.Enum, values: @lifecycle_states, default: :trial)

    # Lifecycle timestamps
    field(:trial_started_at, :utc_datetime)
    field(:trial_ends_at, :utc_datetime)
    field(:activated_at, :utc_datetime)
    field(:suspended_at, :utc_datetime)
    field(:cancelled_at, :utc_datetime)
    field(:deleted_at, :utc_datetime)

    # Resource quotas (enforced at application layer)
    field(:max_users, :integer, default: 5)
    field(:max_cases, :integer, default: 100)
    # 1 GB
    field(:max_storage_bytes, :integer, default: 1_073_741_824)
    # requests per hour
    field(:api_rate_limit, :integer, default: 1000)

    # Current usage metrics (cached from actual counts)
    field(:current_users, :integer, default: 0)
    field(:current_cases, :integer, default: 0)
    field(:current_storage_bytes, :integer, default: 0)

    # Billing integration (future)
    field(:stripe_customer_id, :string)
    field(:stripe_subscription_id, :string)
    field(:billing_email, :string)

    # Feature flags (JSONB for flexible feature management)
    field(:features, :map,
      default: %{
        "investigations" => true,
        "advanced_search" => false,
        "api_access" => false,
        "sso" => false,
        "audit_logs" => true,
        "custom_branding" => false,
        "webhooks" => false,
        "advanced_analytics" => false
      }
    )

    # Tenant settings and preferences (JSONB for flexibility)
    field(:settings, :map,
      default: %{
        "timezone" => "UTC",
        "language" => "en",
        "date_format" => "YYYY-MM-DD",
        "currency" => "USD"
      }
    )

    # Metadata (JSONB for extensibility)
    field(:metadata, :map, default: %{})

    # Audit fields
    field(:created_by_id, :binary_id)
    field(:updated_by_id, :binary_id)

    # Associations
    # PLAT-2090: Multi-tenancy user association
    # Note: tenant_id is currently a virtual field on User.
    # When persisted tenant_id column is added to users table,
    # uncomment: has_many(:users, PrismaticWeb.Accounts.User)

    timestamps()
  end

  @doc """
  Default tier quotas for each subscription tier.

  Returns a map of quota limits based on the tier.
  """
  @spec tier_quotas(term()) :: term()
  def tier_quotas(:starter) do
    %{
      max_users: 5,
      max_cases: 100,
      # 1 GB
      max_storage_bytes: 1 * 1024 * 1024 * 1024,
      # per hour
      api_rate_limit: 1000
    }
  end

  @spec tier_quotas(term()) :: term()
  def tier_quotas(:professional) do
    %{
      max_users: 25,
      max_cases: 1000,
      # 10 GB
      max_storage_bytes: 10 * 1024 * 1024 * 1024,
      # per hour
      api_rate_limit: 10_000
    }
  end

  @spec tier_quotas(term()) :: term()
  def tier_quotas(:enterprise) do
    %{
      # Effectively unlimited
      max_users: 999_999,
      max_cases: 999_999,
      # 100 GB
      max_storage_bytes: 100 * 1024 * 1024 * 1024,
      # per hour
      api_rate_limit: 100_000
    }
  end

  @doc """
  Default feature flags for each subscription tier.
  """
  @spec tier_features(term()) :: term()
  def tier_features(:starter) do
    %{
      "investigations" => true,
      "advanced_search" => false,
      "api_access" => false,
      "sso" => false,
      "audit_logs" => true,
      "custom_branding" => false,
      "webhooks" => false,
      "advanced_analytics" => false
    }
  end

  @spec tier_features(term()) :: term()
  def tier_features(:professional) do
    %{
      "investigations" => true,
      "advanced_search" => true,
      "api_access" => true,
      "sso" => false,
      "audit_logs" => true,
      "custom_branding" => true,
      "webhooks" => true,
      "advanced_analytics" => true
    }
  end

  @spec tier_features(term()) :: term()
  def tier_features(:enterprise) do
    %{
      "investigations" => true,
      "advanced_search" => true,
      "api_access" => true,
      "sso" => true,
      "audit_logs" => true,
      "custom_branding" => true,
      "webhooks" => true,
      "advanced_analytics" => true
    }
  end

  @doc """
  Changeset for creating a new tenant.

  Automatically generates:
  - `slug` from `name` (URL-safe identifier)
  - `schema_name` from `slug` (PostgreSQL schema name: `tenant_<slug>`)
  - Trial period dates (14-day trial by default)
  - Initial quotas based on subscription tier
  """
  @spec create_changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def create_changeset(tenant, attrs) do
    tenant
    |> cast(attrs, [
      :name,
      :company_name,
      :contact_email,
      :contact_phone,
      :website,
      :subscription_tier,
      :billing_email,
      :created_by_id
    ])
    |> validate_required([:name, :contact_email, :subscription_tier])
    |> validate_email(:contact_email)
    |> validate_email(:billing_email)
    |> validate_length(:name, min: 1, max: 100)
    |> validate_length(:company_name, max: 200)
    |> generate_slug()
    |> generate_schema_name()
    |> set_trial_period()
    |> set_tier_quotas()
    |> set_tier_features()
    |> unique_constraint(:slug)
    |> unique_constraint(:schema_name)
  end

  @doc """
  Changeset for updating tenant details.
  """
  @spec update_changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def update_changeset(tenant, attrs) do
    tenant
    |> cast(attrs, [
      :name,
      :company_name,
      :contact_email,
      :contact_phone,
      :website,
      :billing_email,
      :settings,
      :metadata,
      :updated_by_id
    ])
    |> validate_email(:contact_email)
    |> validate_email(:billing_email)
    |> validate_length(:name, min: 1, max: 100)
    |> validate_length(:company_name, max: 200)
  end

  @doc """
  Changeset for upgrading/downgrading subscription tier.
  """
  @spec tier_changeset(term(), term()) :: term()
  def tier_changeset(tenant, new_tier) when new_tier in @subscription_tiers do
    tenant
    |> change()
    |> put_change(:subscription_tier, new_tier)
    |> set_tier_quotas()
    |> set_tier_features()
  end

  @doc """
  Changeset for lifecycle state transitions.
  """
  @spec lifecycle_changeset(term(), term(), term()) :: term()
  def lifecycle_changeset(tenant, new_state, attrs \\ %{}) when new_state in @lifecycle_states do
    tenant
    |> change()
    |> put_change(:lifecycle_state, new_state)
    |> set_lifecycle_timestamp(new_state)
    |> cast(attrs, [:updated_by_id])
  end

  @doc """
  Changeset for updating resource usage metrics.
  """
  @spec usage_changeset(term(), term()) :: term()
  def usage_changeset(tenant, attrs) do
    tenant
    |> cast(attrs, [:current_users, :current_cases, :current_storage_bytes])
    |> validate_number(:current_users, greater_than_or_equal_to: 0)
    |> validate_number(:current_cases, greater_than_or_equal_to: 0)
    |> validate_number(:current_storage_bytes, greater_than_or_equal_to: 0)
  end

  @doc """
  Checks if tenant has exceeded any resource quotas.

  Returns:
  - `{:ok, :within_limits}` if all quotas are within limits
  - `{:error, :quota_exceeded, resource}` if a quota is exceeded
  """
  @spec check_quotas(term()) :: term()
  def check_quotas(%__MODULE__{} = tenant) do
    cond do
      tenant.current_users > tenant.max_users ->
        {:error, :quota_exceeded, :users}

      tenant.current_cases > tenant.max_cases ->
        {:error, :quota_exceeded, :cases}

      tenant.current_storage_bytes > tenant.max_storage_bytes ->
        {:error, :quota_exceeded, :storage}

      true ->
        {:ok, :within_limits}
    end
  end

  @doc """
  Checks if a feature is enabled for this tenant.
  """
  def feature_enabled?(%__MODULE__{} = tenant, feature_name) when is_binary(feature_name) do
    Map.get(tenant.features, feature_name, false)
  end

  @doc """
  Checks if tenant is in an active state (can use the platform).
  """
  def active?(%__MODULE__{lifecycle_state: state}) do
    state in [:trial, :active]
  end

  @doc """
  Checks if tenant trial has expired.
  """
  def trial_expired?(%__MODULE__{lifecycle_state: :trial, trial_ends_at: ends_at}) do
    DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.after?(ends_at)
  end

  def trial_expired?(_tenant), do: false

  # Private helpers

  defp generate_slug(changeset) do
    case get_change(changeset, :name) do
      nil ->
        changeset

      name ->
        slug =
          name
          |> String.downcase()
          |> String.replace(~r/[^a-z0-9\s-]/, "")
          |> String.replace(~r/\s+/, "-")
          |> String.trim("-")

        put_change(changeset, :slug, slug)
    end
  end

  defp generate_schema_name(changeset) do
    case get_change(changeset, :slug) do
      nil -> changeset
      slug -> put_change(changeset, :schema_name, "tenant_#{slug}")
    end
  end

  defp set_trial_period(changeset) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    # Configurable
    trial_duration_days = 14

    changeset
    |> put_change(:trial_started_at, now)
    |> put_change(:trial_ends_at, now |> DateTime.add(trial_duration_days, :day) |> DateTime.truncate(:second))
    |> put_change(:lifecycle_state, :trial)
  end

  defp set_tier_quotas(changeset) do
    case get_field(changeset, :subscription_tier) do
      nil ->
        changeset

      tier ->
        quotas = tier_quotas(tier)

        changeset
        |> put_change(:max_users, quotas.max_users)
        |> put_change(:max_cases, quotas.max_cases)
        |> put_change(:max_storage_bytes, quotas.max_storage_bytes)
        |> put_change(:api_rate_limit, quotas.api_rate_limit)
    end
  end

  defp set_tier_features(changeset) do
    case get_field(changeset, :subscription_tier) do
      nil ->
        changeset

      tier ->
        features = tier_features(tier)
        put_change(changeset, :features, features)
    end
  end

  defp set_lifecycle_timestamp(changeset, state) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    case state do
      :active -> put_change(changeset, :activated_at, now)
      :suspended -> put_change(changeset, :suspended_at, now)
      :cancelled -> put_change(changeset, :cancelled_at, now)
      :deleted -> put_change(changeset, :deleted_at, now)
      _ -> changeset
    end
  end

  defp validate_email(changeset, field) do
    validate_format(changeset, field, ~r/^[^\s]+@[^\s]+\.[^\s]+$/, message: "must be a valid email address")
  end
end
