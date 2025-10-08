defmodule PrismaticWeb.Schemas.AppRegistry do
  @moduledoc """
  Schema for application registry - stores metadata about all mini-applications in the system.

  Tracks application identity, capabilities, configuration, deployment status, and performance metrics.
  Supports efficient lookup by slug, capabilities, classification level, and status.

  ## Capabilities

  Applications can have the following capabilities:
  - `ops` - Operations and playbook execution
  - `osint` - Open source intelligence gathering
  - `lean` - Lean4 formal verification
  - `smalltalk` - Smalltalk cognitive modeling
  - `analytics` - Data analysis and reporting
  - `monitoring` - System health and performance monitoring
  - `coordination` - Agent society coordination
  - `intelligence` - AI-powered intelligence analysis

  ## Classification Levels

  - `public` - Available to all users
  - `internal` - Available to authenticated users
  - `confidential` - Requires confidential clearance
  - `secret` - Requires secret clearance
  - `top_secret` - Requires top secret clearance

  ## Status Values

  - `active` - Application is running and available
  - `maintenance` - Application is under maintenance
  - `deprecated` - Application is deprecated but still functional
  - `disabled` - Application is disabled and unavailable
  """

  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: binary(),
          slug: String.t(),
          name: String.t(),
          summary: String.t() | nil,
          description: String.t() | nil,
          version: String.t(),
          status: String.t(),
          route: String.t(),
          icon: String.t() | nil,
          tags: [String.t()],
          capabilities: [String.t()],
          classification_level: String.t(),
          metadata: map(),
          config: map(),
          usage_count: integer(),
          avg_response_time_ms: float() | nil,
          success_rate: float(),
          user_rating: float() | nil,
          total_ratings: integer(),
          health_status: String.t(),
          last_health_check_at: DateTime.t() | nil,
          deployment_status: String.t(),
          last_deployed_at: DateTime.t() | nil,
          created_by: binary() | nil,
          maintained_by: binary() | nil,
          is_featured: boolean(),
          is_beta: boolean(),
          is_deprecated: boolean(),
          requires_auth: boolean(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @valid_statuses ~w(active maintenance deprecated disabled)
  @valid_classification_levels ~w(public internal confidential secret top_secret)
  @valid_health_statuses ~w(healthy degraded unhealthy unknown)
  @valid_deployment_statuses ~w(deployed deploying failed rollback maintenance)
  @valid_capabilities ~w(ops osint lean smalltalk analytics monitoring coordination intelligence)

  schema "apps_registry" do
    field(:slug, :string)
    field(:name, :string)
    field(:summary, :string)
    field(:description, :string)
    field(:version, :string, default: "1.0.0")
    field(:status, :string, default: "active")
    field(:route, :string)
    field(:icon, :string)
    field(:tags, {:array, :string}, default: [])
    field(:capabilities, {:array, :string}, default: [])
    field(:classification_level, :string, default: "public")
    field(:metadata, :map, default: %{})
    field(:config, :map, default: %{})

    # Metrics and analytics
    field(:usage_count, :integer, default: 0)
    field(:avg_response_time_ms, :float)
    field(:success_rate, :float, default: 1.0)
    field(:user_rating, :float)
    field(:total_ratings, :integer, default: 0)

    # Deployment and health
    field(:health_status, :string, default: "healthy")
    field(:last_health_check_at, :utc_datetime_usec)
    field(:deployment_status, :string, default: "deployed")
    field(:last_deployed_at, :utc_datetime_usec)

    # Ownership and management
    field(:created_by, :binary_id)
    field(:maintained_by, :binary_id)

    # Feature flags
    field(:is_featured, :boolean, default: false)
    field(:is_beta, :boolean, default: false)
    field(:is_deprecated, :boolean, default: false)
    field(:requires_auth, :boolean, default: true)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating a new application registry entry.
  """
  @spec create_changeset(t(), map()) :: Ecto.Changeset.t()
  def create_changeset(app, attrs) do
    app
    |> cast(attrs, [
      :slug,
      :name,
      :summary,
      :description,
      :version,
      :status,
      :route,
      :icon,
      :tags,
      :capabilities,
      :classification_level,
      :metadata,
      :config,
      :created_by,
      :maintained_by,
      :is_featured,
      :is_beta,
      :is_deprecated,
      :requires_auth
    ])
    |> validate_required([:slug, :name, :route])
    |> validate_length(:slug, min: 3, max: 50)
    |> validate_length(:name, min: 3, max: 100)
    |> validate_length(:summary, max: 500)
    |> validate_format(:slug, ~r/^[a-z0-9-]+$/, message: "must contain only lowercase letters, numbers, and hyphens")
    |> validate_format(:route, ~r/^\/[a-zA-Z0-9\/_-]+$/, message: "must be a valid route path starting with /")
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_inclusion(:classification_level, @valid_classification_levels)
    |> validate_capabilities()
    |> validate_number(:success_rate, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:user_rating, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 5.0)
    |> unique_constraint(:slug)
    |> unique_constraint(:route)
    |> foreign_key_constraint(:created_by)
    |> foreign_key_constraint(:maintained_by)
  end

  @doc """
  Changeset for updating an application registry entry.
  """
  @spec update_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_changeset(app, attrs) do
    app
    |> cast(attrs, [
      :name,
      :summary,
      :description,
      :version,
      :status,
      :route,
      :icon,
      :tags,
      :capabilities,
      :classification_level,
      :metadata,
      :config,
      :maintained_by,
      :is_featured,
      :is_beta,
      :is_deprecated,
      :requires_auth
    ])
    |> validate_length(:name, min: 3, max: 100)
    |> validate_length(:summary, max: 500)
    |> validate_format(:route, ~r/^\/[a-zA-Z0-9\/_-]+$/, message: "must be a valid route path starting with /")
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_inclusion(:classification_level, @valid_classification_levels)
    |> validate_capabilities()
    |> validate_number(:success_rate, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:user_rating, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 5.0)
    |> unique_constraint(:route)
    |> foreign_key_constraint(:maintained_by)
  end

  @doc """
  Changeset for updating metrics.
  """
  @spec metrics_changeset(t(), map()) :: Ecto.Changeset.t()
  def metrics_changeset(app, attrs) do
    app
    |> cast(attrs, [
      :usage_count,
      :avg_response_time_ms,
      :success_rate,
      :user_rating,
      :total_ratings
    ])
    |> validate_number(:usage_count, greater_than_or_equal_to: 0)
    |> validate_number(:avg_response_time_ms, greater_than_or_equal_to: 0.0)
    |> validate_number(:success_rate, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:user_rating, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 5.0)
    |> validate_number(:total_ratings, greater_than_or_equal_to: 0)
  end

  @doc """
  Changeset for updating health status.
  """
  @spec health_changeset(t(), map()) :: Ecto.Changeset.t()
  def health_changeset(app, attrs) do
    app
    |> cast(attrs, [:health_status, :last_health_check_at])
    |> validate_inclusion(:health_status, @valid_health_statuses)
  end

  @doc """
  Changeset for updating deployment status.
  """
  @spec deployment_changeset(t(), map()) :: Ecto.Changeset.t()
  def deployment_changeset(app, attrs) do
    app
    |> cast(attrs, [:deployment_status, :last_deployed_at])
    |> validate_inclusion(:deployment_status, @valid_deployment_statuses)
  end

  @doc """
  Query to get active applications.
  """
  @spec active() :: Ecto.Query.t()
  def active do
    from(a in __MODULE__,
      where: a.status == "active" and a.deployment_status == "deployed"
    )
  end

  @doc """
  Query to get featured applications.
  """
  @spec featured() :: Ecto.Query.t()
  def featured do
    from(a in __MODULE__,
      where: a.is_featured == true and a.status == "active"
    )
  end

  @doc """
  Query to get applications by capability.
  """
  @spec by_capability(String.t()) :: Ecto.Query.t()
  def by_capability(capability) do
    from(a in __MODULE__,
      where: ^capability in a.capabilities and a.status == "active"
    )
  end

  @doc """
  Query to get applications by classification level (accessible to user).
  """
  @spec by_classification_levels([String.t()]) :: Ecto.Query.t()
  def by_classification_levels(levels) do
    from(a in __MODULE__,
      where: a.classification_level in ^levels
    )
  end

  @doc """
  Query to get top-rated applications.
  """
  @spec top_rated(integer()) :: Ecto.Query.t()
  def top_rated(limit \\ 10) do
    from(a in __MODULE__,
      where: not is_nil(a.user_rating) and a.total_ratings > 0,
      order_by: [desc: a.user_rating, desc: a.total_ratings],
      limit: ^limit
    )
  end

  @doc """
  Query to get most used applications.
  """
  @spec most_used(integer()) :: Ecto.Query.t()
  def most_used(limit \\ 10) do
    from(a in __MODULE__,
      where: a.usage_count > 0,
      order_by: [desc: a.usage_count],
      limit: ^limit
    )
  end

  @doc """
  Query to search applications by name or tags.
  """
  @spec search(String.t()) :: Ecto.Query.t()
  def search(term) do
    search_term = "%#{term}%"

    from(a in __MODULE__,
      where:
        ilike(a.name, ^search_term) or
          ilike(a.summary, ^search_term) or
          fragment("? && string_to_array(?, ' ')", a.tags, ^term)
    )
  end

  # Private functions

  defp validate_capabilities(changeset) do
    case get_field(changeset, :capabilities) do
      nil ->
        changeset

      capabilities when is_list(capabilities) ->
        invalid_capabilities = capabilities -- @valid_capabilities

        if Enum.empty?(invalid_capabilities) do
          changeset
        else
          add_error(changeset, :capabilities, "contains invalid capabilities: #{Enum.join(invalid_capabilities, ", ")}")
        end

      _ ->
        add_error(changeset, :capabilities, "must be a list of strings")
    end
  end
end
