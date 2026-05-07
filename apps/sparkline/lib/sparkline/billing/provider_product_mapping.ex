defmodule Sparkline.Billing.ProviderProductMapping do
  @moduledoc """
  Database-backed product mapping for payment providers.

  Maps external product IDs (from Dodo, Stripe, etc.) to internal package IDs
  with support for multiple environments, workspaces, and providers.

  ## Features

  - Environment-scoped mappings (test/staging/production)
  - Multi-provider support (Dodo, Stripe, LemonSqueezy, etc.)
  - Optional workspace/brand scoping for multi-tenant
  - Priority-based resolution for overlapping mappings
  - Metadata storage for provider-specific data

  ## Usage

      # Look up package by external product ID
      ProviderProductMapping.get_package_by_product_id("pdt_0NVgfw3xekACXtEBDfnWf", "dodo", "test")
      #=> %ProviderProductMapping{internal_package_id: "starter", credits: 6, ...}

      # Get all mappings for a provider
      ProviderProductMapping.list_mappings("dodo", "production")

      # Create or update a mapping
      ProviderProductMapping.upsert_mapping(%{
        provider: "dodo",
        environment: "test",
        external_product_id: "pdt_0NVgfw3xekACXtEBDfnWf",
        internal_package_id: "starter",
        credits: 6,
        price_cents: 1000
      })
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  alias Sparkline.Repo

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          provider: String.t(),
          environment: String.t() | nil,
          external_product_id: String.t(),
          internal_package_id: String.t(),
          credits: integer(),
          price_cents: integer(),
          currency: String.t(),
          name: String.t() | nil,
          description: String.t() | nil,
          metadata: map(),
          enabled: boolean(),
          priority: integer(),
          workspace_id: Ecto.UUID.t() | nil,
          brand_id: Ecto.UUID.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  schema "provider_product_mappings" do
    field :provider, :string
    field :environment, :string
    field :external_product_id, :string
    field :internal_package_id, :string
    field :credits, :integer
    field :price_cents, :integer
    field :currency, :string, default: "USD"
    field :name, :string
    field :description, :string
    field :metadata, :map, default: %{}
    field :enabled, :boolean, default: true
    field :priority, :integer, default: 100
    field :brand_id, Ecto.UUID

    belongs_to :workspace, Sparkline.Workspace.Workspace, type: :binary_id

    timestamps()
  end

  # Environment is now optional to allow global (nil) mappings
  @required_fields [:provider, :external_product_id, :internal_package_id, :credits, :price_cents]
  @optional_fields [
    :environment,
    :currency,
    :name,
    :description,
    :metadata,
    :enabled,
    :priority,
    :workspace_id,
    :brand_id
  ]

  @doc """
  Changeset for creating or updating a provider product mapping.
  """
  def changeset(mapping, attrs \\ %{}) do
    mapping
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:provider, ["dodo", "stripe", "lemonsqueezy", "paddle"])
    # Environment is optional - nil means global mapping
    |> maybe_validate_environment()
    |> validate_inclusion(:internal_package_id, ["starter", "pro", "enterprise", "custom"])
    |> validate_number(:credits, greater_than: 0)
    |> validate_number(:price_cents, greater_than_or_equal_to: 0)
    |> validate_length(:currency, is: 3)
    |> validate_number(:priority, greater_than_or_equal_to: 0, less_than_or_equal_to: 1000)
  end

  defp maybe_validate_environment(changeset) do
    case get_field(changeset, :environment) do
      # nil is allowed for global mappings
      nil ->
        changeset

      _env ->
        validate_inclusion(changeset, :environment, ["test", "sandbox", "staging", "production"])
    end
  end

  @doc """
  Gets a product mapping by external product ID.

  Returns the highest priority enabled mapping for the given provider/environment/product combo.
  Workspace-specific mappings take precedence over global mappings.

  ## Options

    - `:workspace_id` - Optional workspace ID for workspace-specific mappings
    - `:include_disabled` - Include disabled mappings (default: false)
  """
  @spec get_by_product_id(String.t(), String.t(), String.t(), keyword()) :: t() | nil
  def get_by_product_id(external_product_id, provider, environment, opts \\ []) do
    workspace_id = Keyword.get(opts, :workspace_id)
    include_disabled = Keyword.get(opts, :include_disabled, false)

    base_query =
      from m in __MODULE__,
        where: m.provider == ^provider,
        where: m.environment == ^environment,
        where: m.external_product_id == ^external_product_id

    base_query =
      if include_disabled do
        base_query
      else
        from m in base_query, where: m.enabled == true
      end

    # Try workspace-specific first, then fall back to global
    query =
      if workspace_id do
        from m in base_query,
          where: m.workspace_id == ^workspace_id or is_nil(m.workspace_id),
          order_by: [desc: not is_nil(m.workspace_id), desc: m.priority, desc: m.inserted_at],
          limit: 1
      else
        from m in base_query,
          where: is_nil(m.workspace_id),
          order_by: [desc: m.priority, desc: m.inserted_at],
          limit: 1
      end

    Repo.one(query)
  end

  @doc """
  Gets a mapping by internal package ID (e.g., "starter", "pro").

  Returns {:ok, mapping} or {:error, :not_found}
  """
  @spec get_by_package_id(String.t(), String.t(), String.t(), keyword()) ::
          {:ok, t()} | {:error, atom()}
  def get_by_package_id(internal_package_id, provider, environment, opts \\ []) do
    workspace_id = Keyword.get(opts, :workspace_id)
    include_disabled = Keyword.get(opts, :include_disabled, false)

    base_query =
      from m in __MODULE__,
        where: m.provider == ^provider,
        where: m.environment == ^environment,
        where: m.internal_package_id == ^internal_package_id

    base_query =
      if include_disabled do
        base_query
      else
        from m in base_query, where: m.enabled == true
      end

    # Try workspace-specific first, then fall back to global
    query =
      if workspace_id do
        from m in base_query,
          where: m.workspace_id == ^workspace_id or is_nil(m.workspace_id),
          order_by: [desc: not is_nil(m.workspace_id), desc: m.priority, desc: m.inserted_at],
          limit: 1
      else
        from m in base_query,
          where: is_nil(m.workspace_id),
          order_by: [desc: m.priority, desc: m.inserted_at],
          limit: 1
      end

    case Repo.one(query) do
      nil -> {:error, :not_found}
      mapping -> {:ok, mapping}
    end
  end

  @doc """
  Gets the internal package ID for an external product ID.

  Convenience function that returns just the package ID string.
  """
  @spec get_package_id(String.t(), String.t(), String.t(), keyword()) :: String.t() | nil
  def get_package_id(external_product_id, provider, environment, opts \\ []) do
    case get_by_product_id(external_product_id, provider, environment, opts) do
      nil -> nil
      mapping -> mapping.internal_package_id
    end
  end

  @doc """
  Lists all product mappings for a provider and environment.

  ## Options

    - `:workspace_id` - Filter by workspace
    - `:include_disabled` - Include disabled mappings (default: false)
    - `:package_id` - Filter by internal package ID
  """
  @spec list_mappings(String.t(), String.t(), keyword()) :: [t()]
  def list_mappings(provider, environment, opts \\ []) do
    workspace_id = Keyword.get(opts, :workspace_id)
    include_disabled = Keyword.get(opts, :include_disabled, false)
    package_id = Keyword.get(opts, :package_id)

    query =
      from m in __MODULE__,
        where: m.provider == ^provider,
        where: m.environment == ^environment,
        order_by: [desc: m.priority, asc: m.internal_package_id],
        limit: 1000

    query =
      if include_disabled do
        query
      else
        from m in query, where: m.enabled == true
      end

    query =
      if workspace_id do
        from m in query, where: m.workspace_id == ^workspace_id or is_nil(m.workspace_id)
      else
        from m in query, where: is_nil(m.workspace_id)
      end

    query =
      if package_id do
        from m in query, where: m.internal_package_id == ^package_id
      else
        query
      end

    Repo.all(query)
  end

  @doc """
  Creates or updates a product mapping.

  Uses upsert to safely handle concurrent operations.
  Updates existing mappings based on unique constraint.
  """
  @spec upsert_mapping(map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def upsert_mapping(attrs) do
    # Build the changeset
    changeset = changeset(%__MODULE__{}, attrs)

    if changeset.valid? do
      # Since we have partial unique indexes, we need to handle upsert carefully
      # First try to find existing record
      workspace_id = attrs[:workspace_id] || attrs["workspace_id"]
      provider = attrs[:provider] || attrs["provider"]
      environment = attrs[:environment] || attrs["environment"]
      external_product_id = attrs[:external_product_id] || attrs["external_product_id"]

      # Build query dynamically to handle nil values safely
      # Start with provider and external_product_id (always required)
      base_query =
        from(m in __MODULE__,
          where: m.provider == ^provider,
          where: m.external_product_id == ^external_product_id
        )

      # Add environment condition (can be nil)
      query_with_env =
        if is_nil(environment) do
          from(m in base_query, where: is_nil(m.environment))
        else
          from(m in base_query, where: m.environment == ^environment)
        end

      # Add workspace_id condition (can be nil)
      existing =
        if is_nil(workspace_id) do
          from(m in query_with_env, where: is_nil(m.workspace_id))
        else
          from(m in query_with_env, where: m.workspace_id == ^workspace_id)
        end
        |> Repo.one()

      case existing do
        nil ->
          # No existing record, insert new one
          Repo.insert(changeset)

        existing_mapping ->
          # Update existing record
          existing_mapping
          |> changeset(attrs)
          |> Repo.update()
      end
    else
      {:error, changeset}
    end
  end

  @doc """
  Bulk upserts multiple product mappings.

  Useful for seeding or bulk updates.
  """
  @spec upsert_mappings([map()]) :: {:ok, [t()]} | {:error, any()}
  def upsert_mappings(mappings_attrs) do
    results = Enum.map(mappings_attrs, &upsert_mapping/1)

    errors =
      Enum.filter(results, fn
        {:error, _} -> true
        _ -> false
      end)

    if Enum.empty?(errors) do
      mappings = Enum.map(results, fn {:ok, mapping} -> mapping end)
      {:ok, mappings}
    else
      {:error, errors}
    end
  end

  @doc """
  Enables or disables a product mapping.
  """
  @spec toggle_mapping(Ecto.UUID.t(), boolean()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def toggle_mapping(mapping_id, enabled \\ true) do
    case Repo.get(__MODULE__, mapping_id) do
      nil ->
        {:error, :not_found}

      mapping ->
        mapping
        |> change(enabled: enabled)
        |> Repo.update()
    end
  end

  @doc """
  Deletes a product mapping.
  """
  @spec delete_mapping(Ecto.UUID.t()) :: {:ok, t()} | {:error, any()}
  def delete_mapping(mapping_id) do
    case Repo.get(__MODULE__, mapping_id) do
      nil -> {:error, :not_found}
      mapping -> Repo.delete(mapping)
    end
  end

  @doc """
  Gets product details including credits and pricing.

  Returns a map with all relevant product information.
  """
  @spec get_product_details(String.t(), String.t(), String.t(), keyword()) :: map() | nil
  def get_product_details(external_product_id, provider, environment, opts \\ []) do
    case get_by_product_id(external_product_id, provider, environment, opts) do
      nil ->
        nil

      mapping ->
        %{
          package_id: mapping.internal_package_id,
          product_id: mapping.external_product_id,
          credits: mapping.credits,
          price: Decimal.div(Decimal.new(mapping.price_cents), 100),
          price_cents: mapping.price_cents,
          currency: mapping.currency,
          name: mapping.name || "#{String.capitalize(mapping.internal_package_id)} Package",
          description: mapping.description,
          provider: mapping.provider,
          environment: mapping.environment,
          metadata: mapping.metadata
        }
    end
  end

  @doc """
  Seeds default product mappings from configuration.

  Used during application startup or via mix task.
  """
  @spec seed_from_config() :: {:ok, [t()]} | {:error, any()}
  def seed_from_config do
    provider = Application.get_env(:sparkline, :billing_provider_name, "dodo")
    environment = Application.get_env(:sparkline, :environment, "test")

    # Get product IDs from environment variables
    starter_product_id =
      System.get_env("DODO_STARTER_PRODUCT_ID") ||
        System.get_env("#{String.upcase(provider)}_STARTER_PRODUCT_ID") ||
        "pdt_0NVgfw3xekACXtEBDfnWf"

    pro_product_id =
      System.get_env("DODO_PRO_PRODUCT_ID") ||
        System.get_env("#{String.upcase(provider)}_PRO_PRODUCT_ID") ||
        "pdt_0NW0UkePdYk623AZeRwpZ"

    enterprise_product_id =
      System.get_env("DODO_ENTERPRISE_PRODUCT_ID") ||
        System.get_env("#{String.upcase(provider)}_ENTERPRISE_PRODUCT_ID")

    # Base mappings
    mappings = [
      %{
        provider: provider,
        environment: environment,
        external_product_id: starter_product_id,
        internal_package_id: "starter",
        credits: 6,
        price_cents: 1000,
        currency: "USD",
        name: "Starter Package",
        description: "Perfect for trying out the platform",
        metadata: %{
          "features" => ["6 analysis credits", "Standard support", "API access"],
          "renewal" => "monthly"
        }
      },
      %{
        provider: provider,
        environment: environment,
        external_product_id: pro_product_id,
        internal_package_id: "pro",
        credits: 25,
        price_cents: 3000,
        currency: "USD",
        name: "Pro Package",
        description: "For power users and small teams",
        metadata: %{
          "features" => ["25 analysis credits", "Priority support", "Advanced API access"],
          "renewal" => "monthly"
        }
      }
    ]

    # Add enterprise if configured
    mappings =
      if enterprise_product_id do
        mappings ++
          [
            %{
              provider: provider,
              environment: environment,
              external_product_id: enterprise_product_id,
              internal_package_id: "enterprise",
              credits: 100,
              price_cents: 10_000,
              currency: "USD",
              name: "Enterprise Package",
              description: "For large teams and organizations",
              metadata: %{
                "features" => [
                  "100 analysis credits",
                  "Dedicated support",
                  "Full API access",
                  "Custom integrations"
                ],
                "renewal" => "monthly"
              }
            }
          ]
      else
        mappings
      end

    upsert_mappings(mappings)
  end
end
