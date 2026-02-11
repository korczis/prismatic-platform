defmodule AppIde do
  @moduledoc """
  AppIde - Browser-based Claude Code IDE interface.

  Provides a secure, job-based architecture for AI-assisted development
  through a browser interface. All operations execute as supervised jobs
  with audit logging and workspace allowlisting.

  ## Architecture

  - **No direct shell access** - All commands run through a supervised job system
  - **Workspace allowlisting** - Only pre-approved directories are accessible
  - **Session management** - Isolated sessions with configurable timeouts
  - **Audit logging** - Every operation is recorded for compliance

  ## Usage

      # Check if a workspace path is allowed
      AppIde.workspace_allowed?("/Users/dev/my-project")

      # Get current configuration
      AppIde.config()
  """

  @doc """
  Returns the current AppIde configuration.
  """
  @spec config() :: map()
  def config do
    %{
      max_sessions: Application.get_env(:app_ide, :max_sessions, 10),
      session_timeout_ms: Application.get_env(:app_ide, :session_timeout_ms, 3_600_000),
      workspace_allowlist: Application.get_env(:app_ide, :workspace_allowlist, []),
      max_job_duration_ms: Application.get_env(:app_ide, :max_job_duration_ms, 300_000),
      audit_enabled: Application.get_env(:app_ide, :audit_enabled, true)
    }
  end

  @doc """
  Checks if the given path is within an allowed workspace directory.

  Returns `true` if the path is a subdirectory of any allowlisted workspace.
  Returns `false` if the allowlist is empty or the path is not within any allowed workspace.
  """
  @spec workspace_allowed?(String.t()) :: boolean()
  def workspace_allowed?(path) when is_binary(path) do
    allowlist = Application.get_env(:app_ide, :workspace_allowlist, [])
    normalized = Path.expand(path)

    Enum.any?(allowlist, fn allowed ->
      String.starts_with?(normalized, Path.expand(allowed))
    end)
  end
end
