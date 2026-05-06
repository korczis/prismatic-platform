defmodule PrismaticLabs.Schemas.LabQuota do
  @moduledoc """
  Schema for resource quotas with flexible assignment
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias Prismatic.Accounts.User

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @lab_types ~w(playbook blackboard lean4 smalltalk)

  schema "labs_quotas" do
    belongs_to(:user, User)

    field(:role_name, :string)
    field(:lab_type, :string)
    field(:max_concurrent_sessions, :integer, default: 1)
    field(:max_memory_mb, :integer, default: 512)
    field(:max_cpu_percent, :integer, default: 50)
    field(:max_execution_time_ms, :integer, default: 30_000)
    field(:max_daily_executions, :integer, default: 100)

    timestamps(type: :utc_datetime_usec)
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          user_id: Ecto.UUID.t() | nil,
          user: User.t() | Ecto.Association.NotLoaded.t() | nil,
          role_name: String.t() | nil,
          lab_type: String.t() | nil,
          max_concurrent_sessions: integer(),
          max_memory_mb: integer(),
          max_cpu_percent: integer(),
          max_execution_time_ms: integer(),
          max_daily_executions: integer(),
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @doc """
  Changeset for creating a user-specific quota
  """
  @spec create_user_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_user_changeset(quota, attrs) do
    quota
    |> cast(attrs, [
      :user_id,
      :lab_type,
      :max_concurrent_sessions,
      :max_memory_mb,
      :max_cpu_percent,
      :max_execution_time_ms,
      :max_daily_executions
    ])
    |> validate_required([
      :user_id,
      :max_concurrent_sessions,
      :max_memory_mb,
      :max_cpu_percent,
      :max_execution_time_ms,
      :max_daily_executions
    ])
    |> validate_inclusion(:lab_type, @lab_types)
    |> validate_positive_limits()
    |> validate_quota_target()
    |> unique_constraint([:user_id, :lab_type], name: :labs_quotas_user_id_lab_type_index)
  end

  @doc """
  Changeset for creating a role-based quota
  """
  @spec create_role_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_role_changeset(quota, attrs) do
    quota
    |> cast(attrs, [
      :role_name,
      :lab_type,
      :max_concurrent_sessions,
      :max_memory_mb,
      :max_cpu_percent,
      :max_execution_time_ms,
      :max_daily_executions
    ])
    |> validate_required([
      :role_name,
      :max_concurrent_sessions,
      :max_memory_mb,
      :max_cpu_percent,
      :max_execution_time_ms,
      :max_daily_executions
    ])
    |> validate_inclusion(:lab_type, @lab_types)
    |> validate_positive_limits()
    |> validate_quota_target()
    |> unique_constraint([:role_name, :lab_type], name: :labs_quotas_role_name_lab_type_index)
  end

  @doc """
  Changeset for updating quota limits
  """
  @spec update_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_changeset(quota, attrs) do
    quota
    |> cast(attrs, [
      :max_concurrent_sessions,
      :max_memory_mb,
      :max_cpu_percent,
      :max_execution_time_ms,
      :max_daily_executions
    ])
    |> validate_positive_limits()
  end

  # Private helper functions

  defp validate_positive_limits(changeset) do
    changeset
    |> validate_number(:max_concurrent_sessions, greater_than: 0)
    |> validate_number(:max_memory_mb, greater_than: 0)
    |> validate_number(:max_cpu_percent, greater_than: 0, less_than_or_equal_to: 100)
    |> validate_number(:max_execution_time_ms, greater_than: 0)
    |> validate_number(:max_daily_executions, greater_than: 0)
  end

  defp validate_quota_target(changeset) do
    user_id = get_field(changeset, :user_id)
    role_name = get_field(changeset, :role_name)

    case {user_id, role_name} do
      {nil, nil} ->
        add_error(changeset, :base, "Either user_id or role_name must be specified")

      {user_id, role_name} when not is_nil(user_id) and not is_nil(role_name) ->
        add_error(changeset, :base, "Cannot specify both user_id and role_name")

      _ ->
        changeset
    end
  end

  @doc """
  Returns the list of valid lab types
  """
  def lab_types, do: @lab_types

  @doc """
  Checks if quota is user-specific
  """
  def user_quota?(quota), do: not is_nil(quota.user_id)

  @doc """
  Checks if quota is role-based
  """
  def role_quota?(quota), do: not is_nil(quota.role_name)

  @doc """
  Gets the target identifier (user_id or role_name)
  """
  @spec target_identifier(term()) :: term()
  def target_identifier(quota) do
    cond do
      user_quota?(quota) -> {:user, quota.user_id}
      role_quota?(quota) -> {:role, quota.role_name}
      true -> {:unknown, nil}
    end
  end

  @doc """
  Creates default quota limits for different user types
  """
  @spec default_limits(term()) :: term()
  def default_limits(:admin) do
    %{
      max_concurrent_sessions: 10,
      max_memory_mb: 2048,
      max_cpu_percent: 80,
      max_execution_time_ms: 120_000,
      max_daily_executions: 1000
    }
  end

  @spec default_limits(term()) :: term()
  def default_limits(:power_user) do
    %{
      max_concurrent_sessions: 5,
      max_memory_mb: 1024,
      max_cpu_percent: 60,
      max_execution_time_ms: 60_000,
      max_daily_executions: 500
    }
  end

  @spec default_limits(term()) :: term()
  def default_limits(:regular_user) do
    %{
      max_concurrent_sessions: 2,
      max_memory_mb: 512,
      max_cpu_percent: 40,
      max_execution_time_ms: 30_000,
      max_daily_executions: 100
    }
  end

  @spec default_limits(term()) :: term()
  def default_limits(:guest) do
    %{
      max_concurrent_sessions: 1,
      max_memory_mb: 256,
      max_cpu_percent: 20,
      max_execution_time_ms: 15_000,
      max_daily_executions: 25
    }
  end

  def default_limits(_), do: default_limits(:regular_user)
end
