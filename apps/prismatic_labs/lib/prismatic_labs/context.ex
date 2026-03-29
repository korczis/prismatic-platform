defmodule PrismaticLabs.Context do
  @moduledoc """
  Core business logic for Labs Framework.

  Provides both a user-facing API (with authorization) and an internal/service API
  (ID-based, used by SessionManager) for managing lab sessions, executions, and quotas.
  """

  import Ecto.Query

  alias Prismatic.Repo
  alias PrismaticLabs.Schemas.LabAudit
  alias PrismaticLabs.Schemas.LabExecution
  alias PrismaticLabs.Schemas.LabQuota
  alias PrismaticLabs.Schemas.LabSession

  require Logger

  # ---------------------------------------------------------------------------
  # Session Creation
  # ---------------------------------------------------------------------------

  @doc """
  Create a new lab session.

  Supports two calling conventions:

    * `create_session(attrs)` - Internal/service API. Creates a session directly
      from an attributes map (used by SessionManager).
    * `create_session(user, params)` - User-facing API with authorization,
      validation, audit trail, and PubSub broadcast.
  """
  @spec create_session(map()) :: {:ok, term()} | {:error, term()}
  @spec create_session(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_session(attrs) when is_map(attrs) and not is_map_key(attrs, :id) do
    %LabSession{}
    |> LabSession.create_changeset(attrs)
    |> Repo.insert()
  end

  def create_session(user, params) do
    with :ok <- validate_session_params(params),
         {:ok, session} <- do_create_session(user, params) do
      log_audit_event(session, user, "session_created", %{
        lab_type: params["lab_type"],
        classification_level: params["classification_level"]
      })

      Phoenix.PubSub.broadcast(Prismatic.PubSub, "labs:sessions", {:session_created, session})

      {:ok, session}
    end
  end

  # ---------------------------------------------------------------------------
  # Session Retrieval
  # ---------------------------------------------------------------------------

  @doc """
  Get a lab session by ID with proper authorization.
  """
  @spec get_session(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_session(user, session_id) do
    case Repo.get(LabSession, session_id) do
      nil ->
        {:error, :not_found}

      session ->
        if session.user_id == user.id do
          {:ok, session}
        else
          {:error, :unauthorized}
        end
    end
  end

  @doc """
  Get a lab session with preloaded associations.
  """
  @spec get_session_with_executions(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_session_with_executions(user, session_id) do
    case get_session(user, session_id) do
      {:ok, session} ->
        session_with_executions =
          Repo.preload(session,
            executions: from(e in LabExecution, order_by: [desc: e.inserted_at])
          )

        {:ok, session_with_executions}

      error ->
        error
    end
  end

  @doc """
  List user's lab sessions with optional filtering.
  """
  @spec list_user_sessions(term(), term()) :: list()
  def list_user_sessions(user, filters \\ %{}) do
    LabSession
    |> where([s], s.user_id == ^user.id)
    |> apply_session_filters(filters)
    |> order_by([s], desc: s.last_activity_at)
    |> limit(1000)
    |> Repo.all()
  end

  # ---------------------------------------------------------------------------
  # Session State Updates
  # ---------------------------------------------------------------------------

  @doc """
  Update session state and activity timestamp.

  Supports two calling conventions:

    * `update_session_state(session_id, state_updates)` - Internal API, fetches by ID.
    * `update_session_state(session_struct, state_updates)` - Direct struct update.
  """
  @spec update_session_state(binary() | LabSession.t(), map()) :: {:ok, term()} | {:error, term()}
  def update_session_state(session_id, state_updates) when is_binary(session_id) do
    case Repo.get(LabSession, session_id) do
      nil -> {:error, :not_found}
      session -> update_session_state(session, state_updates)
    end
  end

  def update_session_state(%LabSession{} = session, state_updates) do
    session
    |> LabSession.update_changeset(%{
      state: Map.merge(session.state || %{}, state_updates),
      last_activity_at: DateTime.truncate(DateTime.utc_now(), :second)
    })
    |> Repo.update()
  end

  # ---------------------------------------------------------------------------
  # Session Termination
  # ---------------------------------------------------------------------------

  @doc """
  Terminate a lab session.

  Supports two calling conventions:

    * `terminate_session(session_id, reason)` - Internal/service API (ID-based).
    * `terminate_session(user, session_id, reason)` - User-facing API with
      authorization, audit trail, and PubSub broadcast.
  """
  @spec terminate_session(binary(), binary()) :: {:ok, term()} | {:error, term()}
  @spec terminate_session(term(), term(), term()) :: term()
  def terminate_session(session_id, reason) when is_binary(session_id) and is_binary(reason) do
    case Repo.get(LabSession, session_id) do
      nil -> {:error, :not_found}
      session -> do_terminate_session(session, reason)
    end
  end

  def terminate_session(user, session_id, reason \\ "user_terminated") do
    with {:ok, session} <- get_session(user, session_id),
         {:ok, updated_session} <- do_terminate_session(session, reason) do
      log_audit_event(updated_session, user, "session_terminated", %{
        reason: reason,
        duration_seconds: calculate_session_duration(updated_session)
      })

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "labs:session:#{session_id}",
        {:session_terminated, updated_session}
      )

      {:ok, updated_session}
    else
      {:error, reason} -> {:error, reason}
      error -> {:error, {:terminate_failed, error}}
    end
  end

  # ---------------------------------------------------------------------------
  # Execution Management
  # ---------------------------------------------------------------------------

  @doc """
  Create a new execution record.

  Supports two calling conventions:

    * `create_execution(session_id, params)` - Internal API (string ID).
    * `create_execution(session_struct, params)` - Direct struct usage.
  """
  @spec create_execution(binary() | LabSession.t(), map()) :: {:ok, term()} | {:error, term()}
  def create_execution(session_id, params) when is_binary(session_id) do
    %LabExecution{}
    |> LabExecution.create_changeset(Map.put(params, "session_id", session_id))
    |> Repo.insert()
  end

  def create_execution(%LabSession{} = session, params) do
    %LabExecution{}
    |> LabExecution.create_changeset(Map.put(params, "session_id", session.id))
    |> Repo.insert()
  end

  @doc """
  Update execution status.
  """
  @spec update_execution_status(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_execution_status(execution, status) do
    execution
    |> LabExecution.status_changeset(status)
    |> Repo.update()
  end

  @doc """
  Complete an execution with results.

  Supports two calling conventions:

    * `complete_execution(execution_id, output_data)` - Internal API (string ID).
    * `complete_execution(execution_struct, output_data, execution_time_ms)` - Direct struct.
  """
  @spec complete_execution(binary(), term()) :: {:ok, term()} | {:error, term()}
  @spec complete_execution(LabExecution.t(), term(), term()) :: term()
  def complete_execution(execution_id, output_data) when is_binary(execution_id) do
    case Repo.get(LabExecution, execution_id) do
      nil -> {:error, :not_found}
      execution -> complete_execution(execution, output_data, nil)
    end
  end

  def complete_execution(%LabExecution{} = execution, output_data, execution_time_ms \\ nil) do
    execution
    |> LabExecution.complete_changeset(output_data, execution_time_ms)
    |> Repo.update()
  end

  @doc """
  Fail an execution with error message.

  Supports two calling conventions:

    * `fail_execution(execution_id, error_data)` - Internal API (string ID).
    * `fail_execution(execution_struct, error_message, execution_time_ms)` - Direct struct.
  """
  @spec fail_execution(binary(), term()) :: {:ok, term()} | {:error, term()}
  @spec fail_execution(LabExecution.t(), term(), term()) :: term()
  def fail_execution(execution_id, error_data) when is_binary(execution_id) do
    case Repo.get(LabExecution, execution_id) do
      nil -> {:error, :not_found}
      execution -> fail_execution(execution, error_data, nil)
    end
  end

  def fail_execution(%LabExecution{} = execution, error_message, execution_time_ms \\ nil) do
    execution
    |> LabExecution.fail_changeset(error_message, execution_time_ms)
    |> Repo.update()
  end

  @doc """
  Timeout an execution.
  """
  @spec timeout_execution(term()) :: term()
  def timeout_execution(execution) do
    execution
    |> LabExecution.timeout_changeset()
    |> Repo.update()
  end

  # ---------------------------------------------------------------------------
  # Quota Management
  # ---------------------------------------------------------------------------

  @doc """
  Get user's quota for a specific lab type.
  """
  @spec get_user_quota(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_user_quota(user_id, lab_type) do
    case Repo.get_by(LabQuota, user_id: user_id, lab_type: lab_type) do
      nil ->
        get_default_quota(lab_type)

      quota ->
        quota
    end
  end

  @doc """
  Create a user-specific quota.
  """
  @spec create_user_quota(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def create_user_quota(user_id, lab_type, limits) do
    %LabQuota{}
    |> LabQuota.create_user_changeset(
      Map.merge(limits, %{
        "user_id" => user_id,
        "lab_type" => lab_type
      })
    )
    |> Repo.insert()
  end

  @doc """
  Create a role-based quota.
  """
  @spec create_role_quota(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def create_role_quota(role_name, lab_type, limits) do
    %LabQuota{}
    |> LabQuota.create_role_changeset(
      Map.merge(limits, %{
        "role_name" => role_name,
        "lab_type" => lab_type
      })
    )
    |> Repo.insert()
  end

  # ---------------------------------------------------------------------------
  # Statistics & Counting
  # ---------------------------------------------------------------------------

  @doc """
  Count user's executions for today.
  """
  @spec count_user_executions_today(term(), term()) :: non_neg_integer()
  def count_user_executions_today(user_id, date \\ nil) do
    date = date || Date.utc_today()
    start_of_day = DateTime.new!(date, ~T[00:00:00], "Etc/UTC")
    end_of_day = DateTime.new!(date, ~T[23:59:59], "Etc/UTC")

    Repo.aggregate(
      from(e in LabExecution,
        join: s in LabSession,
        on: e.session_id == s.id,
        where: s.user_id == ^user_id,
        where: e.inserted_at >= ^start_of_day and e.inserted_at <= ^end_of_day
      ),
      :count
    )
  end

  @doc """
  Count user's active sessions.
  """
  @spec count_user_active_sessions(term(), term()) :: non_neg_integer()
  def count_user_active_sessions(user_id, lab_type \\ nil) do
    query =
      from(s in LabSession,
        where: s.user_id == ^user_id,
        where: s.status == "active"
      )

    query =
      if lab_type do
        where(query, [s], s.lab_type == ^lab_type)
      else
        query
      end

    Repo.aggregate(query, :count)
  end

  @doc """
  Get session statistics for a user.
  """
  @spec get_user_session_stats(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_user_session_stats(user_id, timeframe \\ :last_30_days) do
    {start_date, end_date} = get_timeframe_dates(timeframe)

    base_query =
      from(s in LabSession,
        where: s.user_id == ^user_id,
        where: s.inserted_at >= ^start_date and s.inserted_at <= ^end_date
      )

    %{
      total_sessions: Repo.aggregate(base_query, :count),
      active_sessions: Repo.aggregate(where(base_query, [s], s.status == "active"), :count),
      completed_sessions: Repo.aggregate(where(base_query, [s], s.status == "completed"), :count),
      failed_sessions: Repo.aggregate(where(base_query, [s], s.status == "failed"), :count)
    }
  end

  # ---------------------------------------------------------------------------
  # Private Helper Functions
  # ---------------------------------------------------------------------------

  defp validate_session_params(params) do
    required_fields = ["lab_type", "classification_level"]

    missing_fields =
      Enum.filter(required_fields, fn field ->
        is_nil(params[field]) or params[field] == ""
      end)

    if Enum.empty?(missing_fields) do
      :ok
    else
      {:error, "Missing required fields: #{Enum.join(missing_fields, ", ")}"}
    end
  end

  defp do_create_session(user, params) do
    %LabSession{}
    |> LabSession.create_changeset(Map.put(params, "user_id", user.id))
    |> Repo.insert()
  end

  defp do_terminate_session(session, reason) do
    session
    |> LabSession.terminate_changeset(reason)
    |> Repo.update()
  end

  defp calculate_session_duration(session) do
    if session.terminated_at do
      DateTime.diff(session.terminated_at, session.inserted_at, :second)
    else
      DateTime.utc_now()
      |> DateTime.truncate(:second)
      |> DateTime.diff(session.inserted_at, :second)
    end
  end

  defp log_audit_event(session, user, action, metadata) do
    %LabAudit{}
    |> LabAudit.create_changeset(%{
      "session_id" => session.id,
      "user_id" => user.id,
      "action" => action,
      "metadata" => metadata
    })
    |> Repo.insert()
  end

  defp apply_session_filters(query, filters) do
    Enum.reduce(filters, query, fn {key, value}, acc_query ->
      case key do
        "lab_type" -> where(acc_query, [s], s.lab_type == ^value)
        "status" -> where(acc_query, [s], s.status == ^value)
        "classification_level" -> where(acc_query, [s], s.classification_level == ^value)
        _ -> acc_query
      end
    end)
  end

  defp get_default_quota(lab_type) do
    default_limits =
      case lab_type do
        "cognitive_modeling" -> %{max_daily_executions: 100, max_concurrent_sessions: 5}
        "validation_testing" -> %{max_daily_executions: 50, max_concurrent_sessions: 3}
        "experimental" -> %{max_daily_executions: 20, max_concurrent_sessions: 2}
        _ -> %{max_daily_executions: 10, max_concurrent_sessions: 1}
      end

    %LabQuota{
      lab_type: lab_type,
      max_daily_executions: default_limits.max_daily_executions,
      max_concurrent_sessions: default_limits.max_concurrent_sessions,
      max_memory_mb: 512,
      max_cpu_percent: 50,
      max_execution_time_ms: 30_000
    }
  end

  defp get_timeframe_dates(timeframe) do
    end_date = DateTime.truncate(DateTime.utc_now(), :second)

    start_date =
      case timeframe do
        :last_7_days -> DateTime.add(end_date, -7, :day)
        :last_30_days -> DateTime.add(end_date, -30, :day)
        :last_90_days -> DateTime.add(end_date, -90, :day)
        _ -> DateTime.add(end_date, -30, :day)
      end

    {start_date, end_date}
  end
end
