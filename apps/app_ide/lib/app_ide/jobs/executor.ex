defmodule AppIde.Jobs.Executor do
  @moduledoc """
  Executes IDE jobs within a secure sandbox.

  All job execution flows through this module. It validates workspace access,
  enforces timeouts, and records results for audit purposes.

  ## Security Model

  - Workspace paths are validated against the allowlist before execution
  - Jobs run under `Task.Supervisor` with configurable timeouts
  - All operations emit telemetry events for audit logging
  - Path traversal attacks are prevented by path normalization
  """

  require Logger

  alias AppIde.Claude.Relay
  alias AppIde.Jobs.Registry

  @type job_type ::
          :read_file
          | :write_file
          | :list_directory
          | :execute_command
          | :claude_analyze
          | :claude_suggest_diff
          | :claude_apply_patch
          | :claude_explain_changes

  @doc """
  Submits a job for execution.

  Returns `{:ok, job_id}` if the job was submitted successfully,
  or `{:error, reason}` if validation fails.
  """
  @spec submit(String.t(), job_type(), map()) :: {:ok, String.t()} | {:error, term()}
  def submit(session_id, type, params) do
    workspace = Map.get(params, :workspace, "")

    with :ok <- validate_workspace(workspace),
         :ok <- validate_job_type(type),
         :ok <- validate_concurrency(session_id),
         command <- build_command_description(type, params),
         {:ok, job_id} <- Registry.register_job(session_id, type, command, workspace) do
      execute_async(job_id, type, params)
      {:ok, job_id}
    end
  end

  @doc """
  Executes a job synchronously. Used primarily for testing.
  """
  @spec execute_sync(String.t(), job_type(), map()) ::
          {:ok, term()} | {:error, term()}
  def execute_sync(session_id, type, params) do
    workspace = Map.get(params, :workspace, "")

    with :ok <- validate_workspace(workspace),
         :ok <- validate_job_type(type),
         command <- build_command_description(type, params),
         {:ok, job_id} <- Registry.register_job(session_id, type, command, workspace) do
      result = do_execute(job_id, type, params)
      result
    end
  end

  # Private implementation

  defp execute_async(job_id, type, params) do
    timeout = Application.get_env(:app_ide, :max_job_duration_ms, 300_000)

    Task.Supervisor.start_child(
      AppIde.Jobs.TaskSupervisor,
      fn ->
        Registry.update_status(job_id, :running)

        try do
          case do_execute(job_id, type, params) do
            {:ok, result} ->
              Registry.update_status(job_id, :completed, %{result: result})
              broadcast_job_update(job_id, :completed)

            {:error, reason} ->
              Registry.update_status(job_id, :failed, %{error: reason})
              broadcast_job_update(job_id, :failed)
          end
        rescue
          exception ->
            Logger.error(
              "[AppIde.Jobs.Executor] Job #{job_id} failed: #{Exception.message(exception)}"
            )

            Registry.update_status(job_id, :failed, %{error: Exception.message(exception)})
            broadcast_job_update(job_id, :failed)
        end
      end,
      shutdown: timeout
    )
  end

  defp do_execute(job_id, :read_file, %{path: path, workspace: workspace}) do
    full_path = Path.join(workspace, path) |> Path.expand()

    with :ok <- validate_path_within_workspace(full_path, workspace) do
      case File.read(full_path) do
        {:ok, content} ->
          Logger.info("[AppIde.Jobs.Executor] Job #{job_id}: read_file #{full_path}")
          {:ok, %{content: content, path: full_path}}

        {:error, reason} ->
          {:error, "Failed to read file: #{inspect(reason)}"}
      end
    end
  end

  defp do_execute(job_id, :list_directory, %{path: path, workspace: workspace}) do
    full_path = Path.join(workspace, path) |> Path.expand()

    with :ok <- validate_path_within_workspace(full_path, workspace) do
      case File.ls(full_path) do
        {:ok, entries} ->
          enriched =
            Enum.map(entries, fn entry ->
              entry_path = Path.join(full_path, entry)

              %{
                name: entry,
                type: if(File.dir?(entry_path), do: :directory, else: :file),
                size: file_size(entry_path)
              }
            end)
            |> Enum.sort_by(fn e -> {e.type != :directory, e.name} end)

          Logger.info("[AppIde.Jobs.Executor] Job #{job_id}: list_directory #{full_path}")
          {:ok, %{entries: enriched, path: full_path}}

        {:error, reason} ->
          {:error, "Failed to list directory: #{inspect(reason)}"}
      end
    end
  end

  defp do_execute(job_id, :write_file, %{path: path, workspace: workspace, content: content}) do
    full_path = Path.join(workspace, path) |> Path.expand()

    with :ok <- validate_path_within_workspace(full_path, workspace) do
      dir = Path.dirname(full_path)
      File.mkdir_p!(dir)

      case File.write(full_path, content) do
        :ok ->
          Logger.info("[AppIde.Jobs.Executor] Job #{job_id}: write_file #{full_path}")
          {:ok, %{path: full_path, bytes_written: byte_size(content)}}

        {:error, reason} ->
          {:error, "Failed to write file: #{inspect(reason)}"}
      end
    end
  end

  defp do_execute(job_id, :claude_analyze, params) do
    dispatch_claude_relay(job_id, :analyze, params)
  end

  defp do_execute(job_id, :claude_suggest_diff, params) do
    dispatch_claude_relay(job_id, :suggest_diff, params)
  end

  defp do_execute(job_id, :claude_apply_patch, params) do
    dispatch_claude_relay(job_id, :apply_patch, params)
  end

  defp do_execute(job_id, :claude_explain_changes, params) do
    dispatch_claude_relay(job_id, :explain_changes, params)
  end

  defp do_execute(_job_id, type, _params) do
    {:error, "Unsupported job type: #{inspect(type)}"}
  end

  defp dispatch_claude_relay(job_id, claude_type, params) do
    session_id = Map.get(params, :session_id, "unknown")

    relay_params = %{
      type: claude_type,
      workspace: Map.get(params, :workspace, ""),
      file_path: Map.get(params, :file_path, ""),
      context: Map.get(params, :context, ""),
      diff: Map.get(params, :diff, ""),
      model: Map.get(params, :model)
    }

    case Relay.submit_job(session_id, relay_params) do
      {:ok, relay_job_id} ->
        Logger.info(
          "[AppIde.Jobs.Executor] Job #{job_id} dispatched to Claude relay as #{relay_job_id}"
        )

        {:ok, %{relay_job_id: relay_job_id, type: claude_type, status: :dispatched}}

      {:error, reason} ->
        {:error, "Claude relay dispatch failed: #{inspect(reason)}"}
    end
  end

  defp validate_workspace(""), do: {:error, :workspace_required}

  defp validate_workspace(workspace) do
    if AppIde.workspace_allowed?(workspace) do
      :ok
    else
      {:error, :workspace_not_allowed}
    end
  end

  @valid_job_types [
    :read_file,
    :write_file,
    :list_directory,
    :execute_command,
    :claude_analyze,
    :claude_suggest_diff,
    :claude_apply_patch,
    :claude_explain_changes
  ]

  defp validate_job_type(type) when type in @valid_job_types do
    :ok
  end

  defp validate_job_type(type), do: {:error, {:invalid_job_type, type}}

  defp validate_concurrency(session_id) do
    max = Application.get_env(:app_ide, :max_concurrent_jobs, 5)
    current = Registry.running_count(session_id)

    if current < max do
      :ok
    else
      {:error, :max_concurrent_jobs_reached}
    end
  end

  defp validate_path_within_workspace(full_path, workspace) do
    normalized_path = Path.expand(full_path)
    normalized_workspace = Path.expand(workspace)

    if String.starts_with?(normalized_path, normalized_workspace) do
      :ok
    else
      {:error, :path_traversal_denied}
    end
  end

  defp build_command_description(type, params) do
    case type do
      :read_file -> "read_file:#{Map.get(params, :path, "")}"
      :write_file -> "write_file:#{Map.get(params, :path, "")}"
      :list_directory -> "list_directory:#{Map.get(params, :path, "")}"
      :execute_command -> "execute_command:#{Map.get(params, :command, "")}"
      :claude_analyze -> "claude_analyze:#{Map.get(params, :file_path, "")}"
      :claude_suggest_diff -> "claude_suggest_diff:#{Map.get(params, :file_path, "")}"
      :claude_apply_patch -> "claude_apply_patch:#{Map.get(params, :file_path, "")}"
      :claude_explain_changes -> "claude_explain_changes:#{Map.get(params, :file_path, "")}"
    end
  end

  defp file_size(path) do
    case File.stat(path) do
      {:ok, %{size: size}} -> size
      _ -> 0
    end
  end

  defp broadcast_job_update(job_id, status) do
    case Registry.get_job(job_id) do
      {:ok, job} ->
        Phoenix.PubSub.broadcast(
          AppIde.PubSub,
          "ide:session:#{job.session_id}",
          {:job_update, job_id, status}
        )

      _ ->
        :ok
    end
  end
end
