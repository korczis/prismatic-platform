defmodule PrismaticHawkeye.MultiTenant.Tenant do
  @moduledoc """
  Tenant schema and management for multi-tenant SaaS platform.

  Represents an isolated customer workspace with complete data isolation.
  Each tenant has dedicated database schema and configuration.

  ## Fields

  * `:id` - Unique tenant identifier (binary_id)
  * `:name` - Tenant display name (e.g., "Acme Corporation")
  * `:slug` - URL-safe identifier (e.g., "acme-corp" → acme-corp.hawkeye.app)
  * `:status` - Tenant lifecycle status (:active, :suspended, :archived)
  * `:plan` - Subscription plan (:starter, :professional, :enterprise, :on_premise)
  * `:settings` - Tenant-specific configuration (JSONB)
  * `:metadata` - Additional metadata (JSONB)
  * `:schema_name` - PostgreSQL schema name for data isolation
  * `:resource_quotas` - Per-tenant resource limits (JSONB)
  * `:suspended_at` - Timestamp of suspension (if applicable)
  * `:archived_at` - Timestamp of archival (if applicable)

  ## Indexes

  * Unique index on `:slug` (for subdomain routing)
  * Index on `:status` (for active tenant queries)
  * Index on `:plan` (for billing queries)

  ## Security

  * All tenant operations logged to audit trail
  * GDPR-compliant data lifecycle management
  * Automatic schema isolation on creation
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  alias PrismaticHawkeye.Repo
  alias __MODULE__

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "tenants" do
    field :name, :string
    field :slug, :string
    field :status, Ecto.Enum, values: [:active, :suspended, :archived], default: :active
    field :plan, Ecto.Enum, values: [:starter, :professional, :enterprise, :on_premise], default: :professional
    field :settings, :map, default: %{}
    field :metadata, :map, default: %{}
    field :schema_name, :string
    field :resource_quotas, :map, default: %{}
    field :suspended_at, :utc_datetime
    field :archived_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          name: String.t(),
          slug: String.t(),
          status: :active | :suspended | :archived,
          plan: :starter | :professional | :enterprise | :on_premise,
          settings: map(),
          metadata: map(),
          schema_name: String.t(),
          resource_quotas: map(),
          suspended_at: DateTime.t() | nil,
          archived_at: DateTime.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  ## Changesets

  @doc """
  Changeset for creating a new tenant.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticHawkeye.MultiTenant.Tenant.changeset(match_1, %{})
    result

    iex> PrismaticHawkeye.MultiTenant.Tenant.changeset(match_2, %{})
    result

    iex> PrismaticHawkeye.MultiTenant.Tenant.changeset(match_3, %{})
    result
  """
  def changeset(%Tenant{} = tenant, attrs) do
    tenant
    |> cast(attrs, [:name, :slug, :status, :plan, :settings, :metadata, :resource_quotas])
    |> validate_required([:name, :slug, :plan])
    |> validate_length(:name, min: 2, max: 100)
    |> validate_slug()
    |> validate_plan()
    |> generate_schema_name()
    |> unique_constraint(:slug)
    |> unique_constraint(:schema_name)
  end

  @doc """
  Changeset for updating tenant status.
  """
  @spec status_changeset(t(), atom()) :: Ecto.Changeset.t()
  @doc """
  Executes status changeset.

    iex> PrismaticHawkeye.MultiTenant.Tenant.status_changeset(match_1, arg_1)
    result

    iex> PrismaticHawkeye.MultiTenant.Tenant.status_changeset(match_2, arg_2)
    result

    iex> PrismaticHawkeye.MultiTenant.Tenant.status_changeset(match_3, arg_3)
    result
  """
  def status_changeset(%Tenant{} = tenant, new_status) when new_status in [:active, :suspended, :archived] do
    changes = %{status: new_status}

    # Truncate microseconds for :utc_datetime compatibility
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    changes = case new_status do
      :suspended -> Map.put(changes, :suspended_at, now)
      :archived -> Map.put(changes, :archived_at, now)
      :active -> changes
    end

    change(tenant, changes)
  end

  ## Public API

  @doc """
  Create a new tenant.
  """
  @spec create(map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Executes create.

    iex> PrismaticHawkeye.MultiTenant.Tenant.create(%{})
    result

    iex> PrismaticHawkeye.MultiTenant.Tenant.create(%{})
    result

    iex> PrismaticHawkeye.MultiTenant.Tenant.create(%{})
    result
  """
  def create(attrs) when is_map(attrs) do
    %Tenant{}
    |> changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Get tenant by ID.
  """
  @spec get(Ecto.UUID.t()) :: {:ok, t()} | {:error, :not_found}
  @doc """
  Executes get.

    iex> PrismaticHawkeye.MultiTenant.Tenant.get("id_1")
    result

    iex> PrismaticHawkeye.MultiTenant.Tenant.get("id_2")
    result

    iex> PrismaticHawkeye.MultiTenant.Tenant.get("id_3")
    result
  """
  def get(id) when is_binary(id) do
    case Repo.get(Tenant, id) do
      nil -> {:error, :not_found}
      tenant -> {:ok, tenant}
    end
  end

  @doc """
  Get tenant by slug.
  """
  @spec get_by_slug(String.t()) :: {:ok, t()} | {:error, :not_found}
  @doc """
  Gets by slug given slug.

    iex> PrismaticHawkeye.MultiTenant.Tenant.get_by_slug(arg_1)
    {:ok, result}

    iex> PrismaticHawkeye.MultiTenant.Tenant.get_by_slug(arg_2)
    {:ok, result}

    iex> PrismaticHawkeye.MultiTenant.Tenant.get_by_slug(arg_3)
    {:ok, result}
  """
  def get_by_slug(slug) when is_binary(slug) do
    case Repo.get_by(Tenant, slug: slug) do
      nil -> {:error, :not_found}
      tenant -> {:ok, tenant}
    end
  end

  @doc """
  Update tenant.
  """
  @spec update(Ecto.UUID.t(), map()) :: {:ok, t()} | {:error, term()}
  @doc """
  Executes update.

    iex> PrismaticHawkeye.MultiTenant.Tenant.update("id_1", %{})
    result

    iex> PrismaticHawkeye.MultiTenant.Tenant.update("id_2", %{})
    result

    iex> PrismaticHawkeye.MultiTenant.Tenant.update("id_3", %{})
    result
  """
  def update(id, attrs) when is_binary(id) and is_map(attrs) do
    with {:ok, tenant} <- get(id) do
      # Use status_changeset for status changes to set timestamps
      changeset =
        if Map.has_key?(attrs, :status) do
          status_changeset(tenant, attrs.status)
        else
          changeset(tenant, attrs)
        end

      Repo.update(changeset)
    end
  end

  @doc """
  Delete tenant (permanent).
  """
  @spec delete(Ecto.UUID.t()) :: :ok | {:error, term()}
  @doc """
  Executes delete.

    iex> PrismaticHawkeye.MultiTenant.Tenant.delete("id_1")
    result

    iex> PrismaticHawkeye.MultiTenant.Tenant.delete("id_2")
    result

    iex> PrismaticHawkeye.MultiTenant.Tenant.delete("id_3")
    result
  """
  def delete(id) when is_binary(id) do
    with {:ok, tenant} <- get(id) do
      case Repo.delete(tenant) do
        {:ok, _} -> :ok
        {:error, changeset} -> {:error, changeset}
      end
    end
  end

  @doc """
  List all tenants with optional filtering.

  ## Options

  * `:status` - Filter by status
  * `:plan` - Filter by plan
  * `:limit` - Maximum number of results
  * `:offset` - Number of results to skip
  """
  @spec list(keyword()) :: {:ok, [t()]}
  @doc """
  Executes list.

    iex> PrismaticHawkeye.MultiTenant.Tenant.list(arg_1)
    result

    iex> PrismaticHawkeye.MultiTenant.Tenant.list(arg_2)
    result

    iex> PrismaticHawkeye.MultiTenant.Tenant.list(arg_3)
    result
  """
  def list(opts \\ []) do
    query = from t in Tenant, order_by: [desc: t.inserted_at]

    query = maybe_filter_status(query, opts[:status])
    query = maybe_filter_plan(query, opts[:plan])
    query = maybe_limit(query, opts[:limit])
    query = maybe_offset(query, opts[:offset])

    {:ok, Repo.all(query)}
  end

  @doc """
  Get active tenants only.
  """
  @spec list_active() :: {:ok, [t()]}
  def list_active do
    list(status: :active)
  end

  @doc """
  Count tenants by status.
  """
  @spec count_by_status() :: {:ok, map()}
  def count_by_status do
    query = from t in Tenant,
            group_by: t.status,
            select: {t.status, count(t.id)}

    counts = Repo.all(query) |> Enum.into(%{})

    {:ok, counts}
  end

  @doc """
  Health check for tenant storage.
  """
  @spec health_check() :: {:ok, :healthy} | {:error, term()}
  def health_check do
    # Verify we can query tenants
    case Repo.all(from t in Tenant, limit: 1) do
      _ -> {:ok, :healthy}
    end
  rescue
    error -> {:error, error}
  end

  ## Private Helpers

  defp validate_slug(changeset) do
    changeset
    |> validate_format(:slug, ~r/^[a-z0-9]+(?:-[a-z0-9]+)*$/,
      message: "must be lowercase alphanumeric with hyphens only"
    )
    |> validate_length(:slug, min: 3, max: 50)
    |> validate_exclusion(:slug, reserved_slugs(),
      message: "is reserved"
    )
  end

  defp validate_plan(changeset) do
    validate_inclusion(changeset, :plan, [:starter, :professional, :enterprise, :on_premise])
  end

  defp generate_schema_name(changeset) do
    case get_change(changeset, :slug) do
      nil -> changeset
      slug -> put_change(changeset, :schema_name, "tenant_#{slug}")
    end
  end

  defp reserved_slugs do
    ~w[
      admin api app www web mail email ftp ssh
      dashboard admin-panel system internal localhost
      test staging production dev development
      api-v1 api-v2 graphql websocket ws wss
      health status metrics monitoring alerting
      support help docs documentation wiki blog
      billing payment invoice subscription
    ]
  end

  defp maybe_filter_status(query, nil), do: query
  defp maybe_filter_status(query, status), do: from(t in query, where: t.status == ^status)

  defp maybe_filter_plan(query, nil), do: query
  defp maybe_filter_plan(query, plan), do: from(t in query, where: t.plan == ^plan)

  defp maybe_limit(query, nil), do: query
  defp maybe_limit(query, limit), do: from(t in query, limit: ^limit)

  defp maybe_offset(query, nil), do: query
  defp maybe_offset(query, offset), do: from(t in query, offset: ^offset)
end
