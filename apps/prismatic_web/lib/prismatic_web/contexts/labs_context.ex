defmodule PrismaticWeb.Contexts.LabsContext do
  @moduledoc """
  Core business logic for Labs Framework
  """

  import Ecto.Query

  alias PrismaticWeb.Repo
  alias PrismaticWeb.Schemas.LabAudit
  alias PrismaticWeb.Schemas.LabExecution
  alias PrismaticWeb.Schemas.LabQuota
  alias PrismaticWeb.Schemas.LabSession

  require Logger

  @doc """
  Create a new lab session with proper authorization and resource checking
  """
  @spec create_session(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_session(user, params) do
    with :ok <- validate_session_params(params),
         {:ok, session} <- do_create_session(user, params) do
      # Log audit trail
      log_audit_event(session, user, "session_created", %{
        lab_type: params["lab_type"],
        classification_level: params["classification_level"]
      })

      # Broadcast session created event
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "labs:sessions", {:session_created, session})

      {:ok, session}
    end
  end

  @doc """
  Get a lab session by ID with proper authorization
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
  Get a lab session with preloaded associations
  """
  @spec get_session_with_executions(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_session_with_executions(user, session_id) do
    case get_session(user, session_id) do
      {:ok, session} ->
        session_with_executions =
          Repo.preload(session, executions: from(e in LabExecution, order_by: [desc: e.inserted_at]))

        {:ok, session_with_executions}

      error ->
        error
    end
  end

  @doc """
  List user's lab sessions with optional filtering
  """
  @spec list_user_sessions(term(), term()) :: list()
  def list_user_sessions(user, filters \\ %{}) do
    LabSession
    |> where([s], s.user_id == ^user.id)
    |> apply_session_filters(filters)
    |> order_by([s], desc: s.last_activity_at)
    |> Repo.all()
  end

  @doc """
  Update session state and activity timestamp
  """
  @spec update_session_state(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_session_state(session, state_updates) do
    session
    |> LabSession.update_changeset(%{
      state: Map.merge(session.state || %{}, state_updates),
      last_activity_at: DateTime.truncate(DateTime.utc_now(), :second)
    })
    |> Repo.update()
  end

  @doc """
  Terminate a lab session
  """
  @spec terminate_session(term(), term(), term()) :: term()
  def terminate_session(user, session_id, reason \\ "user_terminated") do
    with {:ok, session} <- get_session(user, session_id),
         {:ok, updated_session} <- do_terminate_session(session, reason) do
      # Log audit trail
      log_audit_event(updated_session, user, "session_terminated", %{
        reason: reason,
        duration_seconds: calculate_session_duration(updated_session)
      })

      # Broadcast session terminated event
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

  @doc """
  Create a new execution record
  """
  @spec create_execution(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_execution(session, params) do
    %LabExecution{}
    |> LabExecution.create_changeset(Map.put(params, "session_id", session.id))
    |> Repo.insert()
  end

  @doc """
  Update execution status
  """
  @spec update_execution_status(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_execution_status(execution, status) do
    execution
    |> LabExecution.status_changeset(status)
    |> Repo.update()
  end

  @doc """
  Complete an execution with results
  """
  @spec complete_execution(term(), term(), term()) :: term()
  def complete_execution(execution, output_data, execution_time_ms \\ nil) do
    execution
    |> LabExecution.complete_changeset(output_data, execution_time_ms)
    |> Repo.update()
  end

  @doc """
  Fail an execution with error message
  """
  @spec fail_execution(term(), term(), term()) :: term()
  def fail_execution(execution, error_message, execution_time_ms \\ nil) do
    execution
    |> LabExecution.fail_changeset(error_message, execution_time_ms)
    |> Repo.update()
  end

  @doc """
  Timeout an execution
  """
  @spec timeout_execution(term()) :: term()
  def timeout_execution(execution) do
    execution
    |> LabExecution.timeout_changeset()
    |> Repo.update()
  end

  @doc """
  Get user's quota for a specific lab type
  """
  @spec get_user_quota(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_user_quota(user_id, lab_type) do
    # First try to find user-specific quota
    case Repo.get_by(LabQuota, user_id: user_id, lab_type: lab_type) do
      nil ->
        # Fall back to role-based quota (would need role information)
        get_default_quota(lab_type)

      quota ->
        quota
    end
  end

  @doc """
  Create a user-specific quota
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
  Create a role-based quota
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

  @doc """
  Count user's executions for today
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
  Count user's active sessions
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
  Get session statistics for a user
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

  # Private helper functions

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
      DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(session.inserted_at, :second)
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
    # Default quotas based on lab type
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
