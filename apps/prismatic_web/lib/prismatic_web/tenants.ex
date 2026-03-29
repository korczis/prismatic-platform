defmodule PrismaticWeb.Tenants do
  @moduledoc """
  The Tenants context for managing multi-tenancy.

  This context handles:
  - Tenant CRUD operations
  - Subscription tier management
  - Lifecycle state transitions
  - Resource quota tracking
  - Feature flag management
  """

  import Ecto.Query, warn: false

  alias PrismaticWeb.Repo
  alias PrismaticWeb.Tenants.Tenant

  # Telemetry events
  @telemetry_prefix [:prismatic_web, :tenants]

  ## Tenant CRUD Operations

  @doc """
  Returns the list of tenants.

  ## Options

    * `:lifecycle_state` - Filter by lifecycle state
    * `:subscription_tier` - Filter by subscription tier
    * `:active_only` - Only return active tenants (trial or active state)

  ## Examples

      iex> list_tenants()
      [%Tenant{}, ...]

      iex> list_tenants(active_only: true)
      [%Tenant{lifecycle_state: :trial}, %Tenant{lifecycle_state: :active}]
  """
  @spec list_tenants(term()) :: list()
  def list_tenants(opts \\ []) do
    Tenant
    |> apply_filters(opts)
    |> order_by([t], desc: t.inserted_at)
    |> limit(1_000)
    |> Repo.all()
  end

  @doc """
  Gets a single tenant by ID.

  Raises `Ecto.NoResultsError` if the Tenant does not exist.

  ## Examples

      iex> get_tenant!(123)
      %Tenant{}

      iex> get_tenant!(456)
      ** (Ecto.NoResultsError)
  """
  def get_tenant!(id), do: Repo.get!(Tenant, id)

  @doc """
  Gets a single tenant by ID.

  Returns `nil` if the Tenant does not exist.

  ## Examples

      iex> get_tenant("abc-123")
      %Tenant{}

      iex> get_tenant("non-existent")
      nil
  """
  def get_tenant(id), do: Repo.get(Tenant, id)

  @doc """
  Gets a single tenant by slug.

  ## Examples

      iex> get_tenant_by_slug("acme")
      %Tenant{slug: "acme"}

      iex> get_tenant_by_slug("non-existent")
      nil
  """
  @spec get_tenant_by_slug(term()) :: {:ok, term()} | {:error, term()}
  def get_tenant_by_slug(slug) when is_binary(slug) do
    Tenant
    |> where([t], t.slug == ^slug)
    |> Repo.one()
  end

  @doc """
  Gets a single tenant by schema name.

  ## Examples

      iex> get_tenant_by_schema_name("tenant_acme")
      %Tenant{schema_name: "tenant_acme"}
  """
  @spec get_tenant_by_schema_name(term()) :: {:ok, term()} | {:error, term()}
  def get_tenant_by_schema_name(schema_name) when is_binary(schema_name) do
    Tenant
    |> where([t], t.schema_name == ^schema_name)
    |> Repo.one()
  end

  @doc """
  Creates a tenant.

  ## Examples

      iex> create_tenant(%{name: "Acme Corp", contact_email: "admin@acme.com"})
      {:ok, %Tenant{}}

      iex> create_tenant(%{name: ""})
      {:error, %Ecto.Changeset{}}
  """
  @spec create_tenant(term()) :: {:ok, term()} | {:error, term()}
  def create_tenant(attrs \\ %{}) do
    start_time = System.monotonic_time()

    result =
      %Tenant{}
      |> Tenant.create_changeset(attrs)
      |> Repo.insert()

    duration = System.monotonic_time() - start_time

    case result do
      {:ok, tenant} ->
        emit_telemetry(:created, %{duration: duration}, %{
          tenant_id: tenant.id,
          subscription_tier: tenant.subscription_tier
        })

        {:ok, tenant}

      {:error, changeset} ->
        emit_telemetry(:create_failed, %{duration: duration}, %{
          errors: changeset.errors
        })

        {:error, changeset}
    end
  end

  @doc """
  Updates a tenant.

  ## Examples

      iex> update_tenant(tenant, %{company_name: "New Name"})
      {:ok, %Tenant{}}

      iex> update_tenant(tenant, %{contact_email: "invalid"})
      {:error, %Ecto.Changeset{}}
  """
  @spec update_tenant(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_tenant(%Tenant{} = tenant, attrs) do
    start_time = System.monotonic_time()

    result =
      tenant
      |> Tenant.update_changeset(attrs)
      |> Repo.update()

    duration = System.monotonic_time() - start_time

    case result do
      {:ok, tenant} ->
        emit_telemetry(:updated, %{duration: duration}, %{tenant_id: tenant.id})
        {:ok, tenant}

      {:error, changeset} ->
        emit_telemetry(:update_failed, %{duration: duration}, %{
          tenant_id: tenant.id,
          errors: changeset.errors
        })

        {:error, changeset}
    end
  end

  @doc """
  Deletes a tenant (soft delete).

  Transitions the tenant to :deleted lifecycle state.

  ## Examples

      iex> delete_tenant(tenant)
      {:ok, %Tenant{lifecycle_state: :deleted}}
  """
  @spec delete_tenant(term()) :: :ok | {:error, term()}
  def delete_tenant(%Tenant{} = tenant) do
    change_lifecycle_state(tenant, :deleted)
  end

  ## Subscription Tier Management

  @doc """
  Upgrades or downgrades a tenant's subscription tier.

  ## Examples

      iex> change_subscription_tier(tenant, :professional)
      {:ok, %Tenant{subscription_tier: :professional}}
  """
  @spec change_subscription_tier(term(), term()) :: term()
  def change_subscription_tier(%Tenant{} = tenant, new_tier) do
    start_time = System.monotonic_time()

    result =
      tenant
      |> Tenant.tier_changeset(new_tier)
      |> Repo.update()

    duration = System.monotonic_time() - start_time

    case result do
      {:ok, tenant} ->
        emit_telemetry(:tier_changed, %{duration: duration}, %{
          tenant_id: tenant.id,
          old_tier: tenant.subscription_tier,
          new_tier: new_tier
        })

        {:ok, tenant}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  ## Lifecycle Management

  @doc """
  Changes the lifecycle state of a tenant.

  Valid transitions:
    - trial → active (subscription activated)
    - trial → cancelled (trial cancelled)
    - active → suspended (payment failed, violation, etc.)
    - suspended → active (issue resolved)
    - active → cancelled (subscription cancelled)
    - cancelled → deleted (data deletion)

  ## Examples

      iex> change_lifecycle_state(tenant, :active)
      {:ok, %Tenant{lifecycle_state: :active}}

      iex> change_lifecycle_state(tenant, :deleted)
      {:ok, %Tenant{lifecycle_state: :deleted}}
  """
  @spec change_lifecycle_state(term(), term(), term()) :: term()
  def change_lifecycle_state(%Tenant{} = tenant, new_state, attrs \\ %{}) do
    start_time = System.monotonic_time()

    # Validate transition
    case validate_lifecycle_transition(tenant.lifecycle_state, new_state) do
      :ok ->
        result =
          tenant
          |> Tenant.lifecycle_changeset(new_state, attrs)
          |> Repo.update()

        duration = System.monotonic_time() - start_time

        case result do
          {:ok, tenant} ->
            emit_telemetry(:lifecycle_changed, %{duration: duration}, %{
              tenant_id: tenant.id,
              old_state: tenant.lifecycle_state,
              new_state: new_state
            })

            {:ok, tenant}

          {:error, changeset} ->
            {:error, changeset}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Activates a tenant (transitions from trial to active).

  ## Examples

      iex> activate_tenant(tenant)
      {:ok, %Tenant{lifecycle_state: :active}}
  """
  @spec activate_tenant(term()) :: term()
  def activate_tenant(%Tenant{} = tenant) do
    change_lifecycle_state(tenant, :active)
  end

  @doc """
  Suspends a tenant.

  ## Examples

      iex> suspend_tenant(tenant)
      {:ok, %Tenant{lifecycle_state: :suspended}}
  """
  @spec suspend_tenant(term()) :: term()
  def suspend_tenant(%Tenant{} = tenant) do
    change_lifecycle_state(tenant, :suspended)
  end

  @doc """
  Cancels a tenant subscription.

  ## Examples

      iex> cancel_tenant(tenant)
      {:ok, %Tenant{lifecycle_state: :cancelled}}
  """
  @spec cancel_tenant(term()) :: term()
  def cancel_tenant(%Tenant{} = tenant) do
    change_lifecycle_state(tenant, :cancelled)
  end

  ## Resource Quota Management

  @doc """
  Updates the resource usage metrics for a tenant.

  ## Examples

      iex> update_usage(tenant, %{current_users: 5, current_cases: 50})
      {:ok, %Tenant{}}
  """
  @spec update_usage(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_usage(%Tenant{} = tenant, attrs) do
    tenant
    |> Tenant.usage_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Increments the user count for a tenant.

  ## Examples

      iex> increment_user_count(tenant)
      {:ok, %Tenant{current_users: 6}}
  """
  @spec increment_user_count(term()) :: term()
  def increment_user_count(%Tenant{} = tenant) do
    tenant
    |> Ecto.Changeset.change(current_users: tenant.current_users + 1)
    |> Repo.update()
  end

  @doc """
  Decrements the user count for a tenant.

  ## Examples

      iex> decrement_user_count(tenant)
      {:ok, %Tenant{current_users: 4}}
  """
  @spec decrement_user_count(term()) :: term()
  def decrement_user_count(%Tenant{} = tenant) do
    tenant
    |> Ecto.Changeset.change(current_users: max(0, tenant.current_users - 1))
    |> Repo.update()
  end

  @doc """
  Increments the case count for a tenant.

  ## Examples

      iex> increment_case_count(tenant)
      {:ok, %Tenant{current_cases: 51}}
  """
  @spec increment_case_count(term()) :: term()
  def increment_case_count(%Tenant{} = tenant) do
    tenant
    |> Ecto.Changeset.change(current_cases: tenant.current_cases + 1)
    |> Repo.update()
  end

  @doc """
  Decrements the case count for a tenant.

  ## Examples

      iex> decrement_case_count(tenant)
      {:ok, %Tenant{current_cases: 49}}
  """
  @spec decrement_case_count(term()) :: term()
  def decrement_case_count(%Tenant{} = tenant) do
    tenant
    |> Ecto.Changeset.change(current_cases: max(0, tenant.current_cases - 1))
    |> Repo.update()
  end

  @doc """
  Updates the storage usage for a tenant.

  ## Examples

      iex> update_storage_usage(tenant, 1_000_000_000)
      {:ok, %Tenant{current_storage_bytes: 1_000_000_000}}
  """
  @spec update_storage_usage(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_storage_usage(%Tenant{} = tenant, bytes) when is_integer(bytes) do
    tenant
    |> Ecto.Changeset.change(current_storage_bytes: max(0, bytes))
    |> Repo.update()
  end

  @doc """
  Checks if a tenant has exceeded any resource quotas.

  Returns:
    - `{:ok, :within_limits}` if all quotas are within limits
    - `{:error, :quota_exceeded, resource}` if a quota is exceeded

  ## Examples

      iex> check_quotas(tenant)
      {:ok, :within_limits}

      iex> check_quotas(tenant_over_quota)
      {:error, :quota_exceeded, :users}
  """
  @spec check_quotas(term()) :: term()
  def check_quotas(%Tenant{} = tenant) do
    Tenant.check_quotas(tenant)
  end

  @doc """
  Checks if adding a user would exceed the user quota.

  ## Examples

      iex> can_add_user?(tenant)
      true

      iex> can_add_user?(tenant_at_limit)
      false
  """
  def can_add_user?(%Tenant{} = tenant) do
    tenant.current_users < tenant.max_users
  end

  @doc """
  Checks if adding a case would exceed the case quota.

  ## Examples

      iex> can_add_case?(tenant)
      true

      iex> can_add_case?(tenant_at_limit)
      false
  """
  def can_add_case?(%Tenant{} = tenant) do
    tenant.current_cases < tenant.max_cases
  end

  @doc """
  Checks if adding storage would exceed the storage quota.

  ## Examples

      iex> can_add_storage?(tenant, 1_000_000)
      true

      iex> can_add_storage?(tenant_at_limit, 1_000_000_000)
      false
  """
  def can_add_storage?(%Tenant{} = tenant, bytes) when is_integer(bytes) do
    tenant.current_storage_bytes + bytes <= tenant.max_storage_bytes
  end

  ## Feature Flag Management

  @doc """
  Checks if a feature is enabled for a tenant.

  ## Examples

      iex> feature_enabled?(tenant, "api_access")
      true

      iex> feature_enabled?(tenant, "non_existent")
      false
  """
  def feature_enabled?(%Tenant{} = tenant, feature_name) when is_binary(feature_name) do
    Tenant.feature_enabled?(tenant, feature_name)
  end

  @doc """
  Enables a feature for a tenant.

  ## Examples

      iex> enable_feature(tenant, "custom_branding")
      {:ok, %Tenant{}}
  """
  @spec enable_feature(term(), term()) :: term()
  def enable_feature(%Tenant{} = tenant, feature_name) when is_binary(feature_name) do
    features = Map.put(tenant.features, feature_name, true)

    tenant
    |> Ecto.Changeset.change(features: features)
    |> Repo.update()
  end

  @doc """
  Disables a feature for a tenant.

  ## Examples

      iex> disable_feature(tenant, "api_access")
      {:ok, %Tenant{}}
  """
  @spec disable_feature(term(), term()) :: term()
  def disable_feature(%Tenant{} = tenant, feature_name) when is_binary(feature_name) do
    features = Map.put(tenant.features, feature_name, false)

    tenant
    |> Ecto.Changeset.change(features: features)
    |> Repo.update()
  end

  ## Trial Management

  @doc """
  Returns all tenants with expired trials.

  ## Examples

      iex> list_expired_trials()
      [%Tenant{lifecycle_state: :trial, trial_ends_at: ~U[2023-01-01 00:00:00Z]}, ...]
  """
  @spec list_expired_trials() :: list()
  def list_expired_trials do
    current_time = DateTime.truncate(DateTime.utc_now(), :second)

    Tenant
    |> where([t], t.lifecycle_state == :trial)
    |> where([t], t.trial_ends_at < ^current_time)
    |> order_by([t], asc: t.trial_ends_at)
    |> limit(1_000)
    |> Repo.all()
  end

  @doc """
  Returns all tenants whose trials are expiring soon.

  ## Options

    * `:days` - Number of days ahead to check (default: 7)

  ## Examples

      iex> list_expiring_trials(days: 3)
      [%Tenant{}, ...]
  """
  @spec list_expiring_trials(term()) :: list()
  def list_expiring_trials(opts \\ []) do
    days = Keyword.get(opts, :days, 7)
    expiry_threshold = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(days, :day)

    Tenant
    |> where([t], t.lifecycle_state == :trial)
    |> where([t], t.trial_ends_at <= ^expiry_threshold)
    |> where([t], t.trial_ends_at >= ^DateTime.truncate(DateTime.utc_now(), :second))
    |> order_by([t], asc: t.trial_ends_at)
    |> limit(1_000)
    |> Repo.all()
  end

  @doc """
  Extends a tenant's trial period.

  ## Examples

      iex> extend_trial(tenant, 7)
      {:ok, %Tenant{trial_ends_at: ~U[2024-01-15 00:00:00Z]}}
  """
  @spec extend_trial(term(), term()) :: term()
  def extend_trial(%Tenant{lifecycle_state: :trial} = tenant, days) when is_integer(days) do
    new_trial_end = DateTime.add(tenant.trial_ends_at, days, :day)

    tenant
    |> Ecto.Changeset.change(trial_ends_at: new_trial_end)
    |> Repo.update()
  end

  ## Analytics & Reporting

  @doc """
  Returns tenant statistics.

  ## Examples

      iex> get_statistics()
      %{
        total_tenants: 100,
        active_tenants: 75,
        trial_tenants: 20,
        suspended_tenants: 3,
        cancelled_tenants: 2,
        by_tier: %{starter: 60, professional: 30, enterprise: 10}
      }
  """
  @spec get_statistics() :: map()
  def get_statistics do
    %{
      total_tenants: count_tenants(),
      active_tenants: count_tenants(lifecycle_state: :active),
      trial_tenants: count_tenants(lifecycle_state: :trial),
      suspended_tenants: count_tenants(lifecycle_state: :suspended),
      cancelled_tenants: count_tenants(lifecycle_state: :cancelled),
      by_tier: %{
        starter: count_tenants(subscription_tier: :starter),
        professional: count_tenants(subscription_tier: :professional),
        enterprise: count_tenants(subscription_tier: :enterprise)
      }
    }
  end

  ## Private Functions

  defp apply_filters(query, opts) do
    Enum.reduce(opts, query, fn
      {:lifecycle_state, state}, query ->
        where(query, [t], t.lifecycle_state == ^state)

      {:subscription_tier, tier}, query ->
        where(query, [t], t.subscription_tier == ^tier)

      {:active_only, true}, query ->
        where(query, [t], t.lifecycle_state in [:trial, :active])

      _other, query ->
        query
    end)
  end

  defp count_tenants(opts \\ []) do
    Tenant
    |> apply_filters(opts)
    |> Repo.aggregate(:count, :id)
  end

  defp validate_lifecycle_transition(current_state, new_state) do
    valid_transitions = %{
      trial: [:active, :cancelled],
      active: [:suspended, :cancelled],
      suspended: [:active, :cancelled],
      cancelled: [:deleted],
      deleted: []
    }

    case Map.get(valid_transitions, current_state, []) do
      [] ->
        {:error, :invalid_transition}

      valid_states ->
        if new_state in valid_states do
          :ok
        else
          {:error, :invalid_transition}
        end
    end
  end

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(@telemetry_prefix ++ [event], measurements, metadata)
  end
end
