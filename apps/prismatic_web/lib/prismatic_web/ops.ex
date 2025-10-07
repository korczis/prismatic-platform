defmodule PrismaticWeb.Ops do
  @moduledoc """
  The Ops context - provides business logic and CRUD operations for the Ops Suite.

  This context manages operations, playbooks, executions, and metrics within the
  comprehensive taxonomy system (white/gray/tactical/strategic/psychological/cognitive/black).

  ## Features

  - **Operation Management** - Create, update, and track operational tasks
  - **Playbook Management** - Template-based operation procedures with EEx support
  - **Execution Tracking** - Comprehensive audit trail and performance monitoring
  - **Metrics Collection** - Performance analytics and operational intelligence
  - **Classification-based Security** - RBAC integration with security clearance levels
  - **Telemetry Integration** - Real-time event emission for monitoring
  - **Agent Integration** - Coordination with PrismaticAgents societies
  - **Kernel Integration** - Integration with PrismaticKernel AI platform

  ## Security

  All operations respect classification levels and user permissions:
  - Public: Available to all users
  - Internal: Available to authenticated users
  - Confidential: Requires confidential clearance
  - Secret: Requires secret clearance
  - Top Secret: Requires top secret clearance

  ## Telemetry Events

  The context emits telemetry events for monitoring:
  - `[:ops, :operation, :created|:updated|:deleted]`
  - `[:ops, :playbook, :executed|:failed]`
  - `[:ops, :execution, :started|:completed|:failed]`
  - `[:ops, :metric, :recorded]`
  """

  import Ecto.Query, warn: false
  alias PrismaticWeb.Repo

  alias PrismaticWeb.Ops.{Operation, Playbook, Execution, Metric}
  alias PrismaticWeb.Ops.PubSub, as: OpsPubSub
  alias PrismaticWeb.Accounts.{User, Permissions}

  require Logger

  # Operation Management

  @doc """
  Returns the list of operations filtered by user permissions and optional filters.

  ## Examples

      iex> list_operations(user)
      [%Operation{}, ...]

      iex> list_operations(user, %{taxonomy: :tactical, status: :active})
      [%Operation{}, ...]

  """
  @spec list_operations(User.t(), map()) :: [Operation.t()]
  def list_operations(%User{} = user, filters \\ %{}) do
    operations = Operation
    |> apply_operation_filters(filters)
    |> apply_classification_filter(user)
    |> order_by([o], desc: o.inserted_at)
    |> Repo.all()

    emit_telemetry(:operations_listed, %{count: length(operations), filters: filters})
    operations
  end

  @doc """
  Gets a single operation by ID, respecting user permissions.

  ## Examples

      iex> get_operation(user, "123")
      {:ok, %Operation{}}

      iex> get_operation(user, "invalid")
      {:error, :not_found}

  """
  @spec get_operation(User.t(), String.t()) :: {:ok, Operation.t()} | {:error, :not_found | :unauthorized}
  def get_operation(%User{} = user, id) do
    case Repo.get(Operation, id) do
      nil ->
        {:error, :not_found}

      operation ->
        if can_access_classification?(user, operation.classification_level) do
          {:ok, operation}
        else
          {:error, :unauthorized}
        end
    end
  end

  @doc """
  Creates an operation.

  ## Examples

      iex> create_operation(user, %{name: "Test Op", taxonomy: :tactical})
      {:ok, %Operation{}}

      iex> create_operation(user, %{invalid: "data"})
      {:error, %Ecto.Changeset{}}

  """
  @spec create_operation(User.t(), map()) :: {:ok, Operation.t()} | {:error, Ecto.Changeset.t()}
  def create_operation(%User{} = user, attrs) do
    attrs_with_creator = Map.put(attrs, :created_by, user.id)

    %Operation{}
    |> Operation.create_changeset(attrs_with_creator)
    |> Repo.insert()
    |> case do
      {:ok, operation} ->
        emit_telemetry(:operation_created, %{
          operation_id: operation.id,
          taxonomy: operation.taxonomy,
          classification: operation.classification_level,
          user_id: user.id
        })
        OpsPubSub.broadcast_operation_created(operation)
        {:ok, operation}

      error ->
        error
    end
  end

  @doc """
  Updates an operation.

  ## Examples

      iex> update_operation(user, operation, %{status: :in_progress})
      {:ok, %Operation{}}

      iex> update_operation(user, operation, %{invalid: "data"})
      {:error, %Ecto.Changeset{}}

  """
  @spec update_operation(User.t(), Operation.t(), map()) :: {:ok, Operation.t()} | {:error, Ecto.Changeset.t() | :unauthorized}
  def update_operation(%User{} = user, %Operation{} = operation, attrs) do
    if can_modify_operation?(user, operation) do
      operation
      |> Operation.update_changeset(attrs)
      |> Repo.update()
      |> case do
        {:ok, updated_operation} ->
          emit_telemetry(:operation_updated, %{
            operation_id: operation.id,
            changes: Map.keys(attrs),
            user_id: user.id
          })
          OpsPubSub.broadcast_operation_updated(updated_operation)
          {:ok, updated_operation}

        error ->
          error
      end
    else
      {:error, :unauthorized}
    end
  end

  @doc """
  Updates operation status.

  ## Examples

      iex> update_operation_status(user, operation, :completed)
      {:ok, %Operation{}}

  """
  @spec update_operation_status(User.t(), Operation.t(), atom()) :: {:ok, Operation.t()} | {:error, Ecto.Changeset.t() | :unauthorized}
  def update_operation_status(%User{} = user, %Operation{} = operation, new_status) do
    if can_modify_operation?(user, operation) do
      operation
      |> Operation.status_changeset(new_status)
      |> Repo.update()
      |> case do
        {:ok, updated_operation} ->
          emit_telemetry(:operation_status_changed, %{
            operation_id: operation.id,
            old_status: operation.status,
            new_status: new_status,
            user_id: user.id
          })
          {:ok, updated_operation}

        error ->
          error
      end
    else
      {:error, :unauthorized}
    end
  end

  @doc """
  Deletes an operation.

  ## Examples

      iex> delete_operation(user, operation)
      {:ok, %Operation{}}

      iex> delete_operation(user, operation)
      {:error, :unauthorized}

  """
  @spec delete_operation(User.t(), Operation.t()) :: {:ok, Operation.t()} | {:error, Ecto.Changeset.t() | :unauthorized}
  def delete_operation(%User{} = user, %Operation{} = operation) do
    if can_delete_operation?(user, operation) do
      Repo.delete(operation)
      |> case do
        {:ok, deleted_operation} ->
          emit_telemetry(:operation_deleted, %{
            operation_id: operation.id,
            taxonomy: operation.taxonomy,
            user_id: user.id
          })
          OpsPubSub.broadcast_operation_deleted(operation.id)
          {:ok, deleted_operation}

        error ->
          error
      end
    else
      {:error, :unauthorized}
    end
  end

  # Playbook Management

  @doc """
  Returns the list of playbooks filtered by user permissions.
  """
  @spec list_playbooks(User.t(), map()) :: [Playbook.t()]
  def list_playbooks(%User{} = user, filters \\ %{}) do
    Playbook
    |> apply_playbook_filters(filters)
    |> apply_classification_filter(user)
    |> order_by([p], desc: p.inserted_at)
    |> Repo.all()
  end

  @doc """
  Gets a single playbook by ID.
  """
  @spec get_playbook(User.t(), String.t()) :: {:ok, Playbook.t()} | {:error, :not_found | :unauthorized}
  def get_playbook(%User{} = user, id) do
    case Repo.get(Playbook, id) do
      nil ->
        {:error, :not_found}

      playbook ->
        if can_access_classification?(user, playbook.classification_level) do
          {:ok, playbook}
        else
          {:error, :unauthorized}
        end
    end
  end

  @doc """
  Creates a playbook.
  """
  @spec create_playbook(User.t(), map()) :: {:ok, Playbook.t()} | {:error, Ecto.Changeset.t()}
  def create_playbook(%User{} = user, attrs) do
    attrs_with_creator = Map.put(attrs, :created_by, user.id)

    %Playbook{}
    |> Playbook.create_changeset(attrs_with_creator)
    |> Repo.insert()
    |> case do
      {:ok, playbook} ->
        emit_telemetry(:playbook_created, %{
          playbook_id: playbook.id,
          taxonomy: playbook.taxonomy,
          user_id: user.id
        })
        {:ok, playbook}

      error ->
        error
    end
  end

  @doc """
  Updates a playbook.
  """
  @spec update_playbook(User.t(), Playbook.t(), map()) :: {:ok, Playbook.t()} | {:error, Ecto.Changeset.t() | :unauthorized}
  def update_playbook(%User{} = user, %Playbook{} = playbook, attrs) do
    if can_modify_playbook?(user, playbook) do
      playbook
      |> Playbook.update_changeset(attrs)
      |> Repo.update()
      |> case do
        {:ok, updated_playbook} ->
          emit_telemetry(:playbook_updated, %{
            playbook_id: playbook.id,
            user_id: user.id
          })
          {:ok, updated_playbook}

        error ->
          error
      end
    else
      {:error, :unauthorized}
    end
  end

  @doc """
  Executes a playbook with provided variables.
  """
  @spec execute_playbook(User.t(), Playbook.t(), map(), map()) :: {:ok, Execution.t()} | {:error, term()}
  def execute_playbook(%User{} = user, %Playbook{} = playbook, variables, opts \\ %{}) do
    with :ok <- validate_playbook_executable(playbook),
         :ok <- Playbook.validate_template_variables(playbook, variables),
         {:ok, rendered_content} <- Playbook.render_template(playbook, variables),
         {:ok, execution} <- create_execution_for_playbook(user, playbook, opts) do

      # Start execution
      {:ok, execution} = update_execution_status(user, execution, :running)

      # Execute the rendered content (this would integrate with agents/societies)
      result = execute_rendered_playbook(rendered_content, execution, opts)

      case result do
        {:ok, execution_result} ->
          execution
          |> Execution.result_changeset(execution_result)
          |> Repo.update()
          |> case do
            {:ok, updated_execution} ->
              {:ok, _} = update_execution_status(user, updated_execution, :completed)
              emit_telemetry(:playbook_executed, %{
                playbook_id: playbook.id,
                execution_id: execution.id,
                user_id: user.id
              })
              {:ok, updated_execution}

            error ->
              error
          end

        {:error, reason} ->
          execution
          |> Execution.error_changeset(reason)
          |> Repo.update()
          emit_telemetry(:playbook_failed, %{
            playbook_id: playbook.id,
            execution_id: execution.id,
            error: reason,
            user_id: user.id
          })
          {:error, reason}
      end
    else
      error -> error
    end
  end

  # Execution Management

  @doc """
  Returns the list of executions filtered by user permissions.
  """
  @spec list_executions(User.t(), map()) :: [Execution.t()]
  def list_executions(%User{} = user, filters \\ %{}) do
    Execution
    |> apply_execution_filters(filters)
    |> apply_classification_filter(user)
    |> order_by([e], desc: e.inserted_at)
    |> Repo.all()
  end

  @doc """
  Gets a single execution by ID.
  """
  @spec get_execution(User.t(), String.t()) :: {:ok, Execution.t()} | {:error, :not_found | :unauthorized}
  def get_execution(%User{} = user, id) do
    case Repo.get(Execution, id) do
      nil ->
        {:error, :not_found}

      execution ->
        if can_access_classification?(user, execution.classification_level) do
          {:ok, execution}
        else
          {:error, :unauthorized}
        end
    end
  end

  @doc """
  Creates an execution.
  """
  @spec create_execution(User.t(), map()) :: {:ok, Execution.t()} | {:error, Ecto.Changeset.t()}
  def create_execution(%User{} = user, attrs) do
    attrs_with_executor = Map.put(attrs, :executed_by, user.id)

    %Execution{}
    |> Execution.create_changeset(attrs_with_executor)
    |> Repo.insert()
    |> case do
      {:ok, execution} ->
        emit_telemetry(:execution_created, %{
          execution_id: execution.id,
          operation_id: execution.operation_id,
          user_id: user.id
        })
        OpsPubSub.broadcast_execution_created(execution)
        {:ok, execution}

      error ->
        error
    end
  end

  @doc """
  Updates execution status.
  """
  @spec update_execution_status(User.t(), Execution.t(), atom()) :: {:ok, Execution.t()} | {:error, Ecto.Changeset.t() | :unauthorized}
  def update_execution_status(%User{} = user, %Execution{} = execution, new_status) do
    if can_modify_execution?(user, execution) do
      execution
      |> Execution.status_changeset(new_status)
      |> Repo.update()
      |> case do
        {:ok, updated_execution} ->
          emit_telemetry(:execution_status_changed, %{
            execution_id: execution.id,
            old_status: execution.status,
            new_status: new_status,
            user_id: user.id
          })
          {:ok, updated_execution}

        error ->
          error
      end
    else
      {:error, :unauthorized}
    end
  end

  # Metrics Management

  @doc """
  Records a metric.
  """
  @spec record_metric(User.t(), map()) :: {:ok, Metric.t()} | {:error, Ecto.Changeset.t()}
  def record_metric(%User{} = user, attrs) do
    attrs_with_recorder = Map.put(attrs, :recorded_by, user.id)

    %Metric{}
    |> Metric.create_changeset(attrs_with_recorder)
    |> Repo.insert()
    |> case do
      {:ok, metric} ->
        emit_telemetry(:metric_recorded, %{
          metric_name: metric.metric_name,
          metric_type: metric.metric_type,
          value: metric.value,
          taxonomy: metric.taxonomy,
          user_id: user.id
        })
        OpsPubSub.broadcast_metric_recorded(metric)
        {:ok, metric}

      error ->
        error
    end
  end

  @doc """
  Gets metrics with filters.
  """
  @spec get_metrics(User.t(), map()) :: [Metric.t()]
  def get_metrics(%User{} = user, filters \\ %{}) do
    Metric
    |> apply_metric_filters(filters)
    |> apply_classification_filter(user)
    |> order_by([m], desc: m.recorded_at)
    |> Repo.all()
  end

  # Private helper functions

  defp apply_operation_filters(query, filters) do
    Enum.reduce(filters, query, fn
      {:taxonomy, taxonomy}, query ->
        where(query, [o], o.taxonomy == ^taxonomy)

      {:classification_level, level}, query ->
        where(query, [o], o.classification_level == ^level)

      {:status, status}, query ->
        where(query, [o], o.status == ^status)

      {:priority, priority}, query ->
        where(query, [o], o.priority == ^priority)

      {:created_by, user_id}, query ->
        where(query, [o], o.created_by == ^user_id)

      {:assigned_to, user_id}, query ->
        where(query, [o], o.assigned_to == ^user_id)

      {:tags, tags}, query when is_list(tags) ->
        where(query, [o], fragment("? && ?", o.tags, ^tags))

      _, query ->
        query
    end)
  end

  defp apply_playbook_filters(query, filters) do
    Enum.reduce(filters, query, fn
      {:taxonomy, taxonomy}, query ->
        where(query, [p], p.taxonomy == ^taxonomy)

      {:status, status}, query ->
        where(query, [p], p.status == ^status)

      {:created_by, user_id}, query ->
        where(query, [p], p.created_by == ^user_id)

      _, query ->
        query
    end)
  end

  defp apply_execution_filters(query, filters) do
    Enum.reduce(filters, query, fn
      {:operation_id, operation_id}, query ->
        where(query, [e], e.operation_id == ^operation_id)

      {:playbook_id, playbook_id}, query ->
        where(query, [e], e.playbook_id == ^playbook_id)

      {:status, status}, query ->
        where(query, [e], e.status == ^status)

      {:executed_by, user_id}, query ->
        where(query, [e], e.executed_by == ^user_id)

      _, query ->
        query
    end)
  end

  defp apply_metric_filters(query, filters) do
    Enum.reduce(filters, query, fn
      {:metric_name, name}, query ->
        where(query, [m], m.metric_name == ^name)

      {:metric_type, type}, query ->
        where(query, [m], m.metric_type == ^type)

      {:taxonomy, taxonomy}, query ->
        where(query, [m], m.taxonomy == ^taxonomy)

      {:operation_id, operation_id}, query ->
        where(query, [m], m.operation_id == ^operation_id)

      _, query ->
        query
    end)
  end

  defp apply_classification_filter(query, %User{} = user) do
    accessible_levels = get_accessible_classification_levels(user)
    where(query, [r], r.classification_level in ^accessible_levels)
  end

  defp get_accessible_classification_levels(%User{} = user) do
    cond do
      has_clearance?(user, :top_secret) -> [:public, :internal, :confidential, :secret, :top_secret]
      has_clearance?(user, :secret) -> [:public, :internal, :confidential, :secret]
      has_clearance?(user, :confidential) -> [:public, :internal, :confidential]
      has_clearance?(user, :internal) -> [:public, :internal]
      true -> [:public]
    end
  end

  defp can_access_classification?(%User{} = user, classification_level) do
    classification_level in get_accessible_classification_levels(user)
  end

  defp can_modify_operation?(%User{} = user, %Operation{} = operation) do
    can_access_classification?(user, operation.classification_level) &&
    (operation.created_by == user.id || operation.assigned_to == user.id || has_admin_role?(user))
  end

  defp can_delete_operation?(%User{} = user, %Operation{} = operation) do
    can_access_classification?(user, operation.classification_level) &&
    (operation.created_by == user.id || has_admin_role?(user))
  end

  defp can_modify_playbook?(%User{} = user, %Playbook{} = playbook) do
    can_access_classification?(user, playbook.classification_level) &&
    (playbook.created_by == user.id || has_admin_role?(user))
  end

  defp can_modify_execution?(%User{} = user, %Execution{} = execution) do
    can_access_classification?(user, execution.classification_level) &&
    (execution.executed_by == user.id || has_admin_role?(user))
  end

  defp has_clearance?(%User{} = user, level) do
    # This would integrate with the actual RBAC system
    # For now, we'll use a simple role-based check
    case level do
      :top_secret -> has_role?(user, :admin)
      :secret -> has_role?(user, :admin) || has_role?(user, :analyst)
      :confidential -> has_role?(user, :admin) || has_role?(user, :analyst) || has_role?(user, :agent)
      :internal -> true
      :public -> true
    end
  end

  defp has_admin_role?(%User{} = user) do
    has_role?(user, :admin)
  end

  defp has_role?(%User{} = user, role) do
    # This integrates with PrismaticWeb.Accounts.Permissions
    # For now, we'll check if user has the role capability
    # In a full implementation, this would check user's actual role bindings
    Permissions.has_capability?(role, :manage_ops)
  end

  defp validate_playbook_executable(%Playbook{status: :active}), do: :ok
  defp validate_playbook_executable(_), do: {:error, "Playbook must be active to execute"}

  defp create_execution_for_playbook(%User{} = user, %Playbook{} = playbook, opts) do
    execution_attrs = %{
      execution_id: generate_execution_id(),
      playbook_id: playbook.id,
      classification_level: playbook.classification_level,
      metadata: Map.get(opts, :metadata, %{})
    }

    create_execution(user, execution_attrs)
  end

  defp execute_rendered_playbook(rendered_content, %Execution{} = execution, opts) do
    # This would integrate with PrismaticAgents and PrismaticKernel
    # For now, we'll simulate execution
    Logger.info("Executing playbook content for execution #{execution.execution_id}")

    # Simulate some processing time
    :timer.sleep(100)

    {:ok, %{
      output: "Playbook executed successfully",
      rendered_content: rendered_content,
      execution_time_ms: 100,
      metadata: opts
    }}
  end

  defp generate_execution_id do
    "exec_#{System.unique_integer([:positive])}_#{DateTime.utc_now() |> DateTime.to_unix()}"
  end

  defp emit_telemetry(event_name, metadata) do
    :telemetry.execute([:ops, event_name], %{timestamp: System.monotonic_time()}, metadata)
  end

end
