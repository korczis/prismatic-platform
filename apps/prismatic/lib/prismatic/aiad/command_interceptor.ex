defmodule Prismatic.AIAD.CommandInterceptor do
  @moduledoc """
  AIAD command interceptor for BRUTAL GitLab enforcement.

  This module intercepts ALL AIAD commands before execution to ensure
  every command operation has a corresponding GitLab issue.

  Classification: COSMIC CLEARANCE - MANDATORY INTERCEPTION
  Authority: ARCHER SUPREME - Zero Bypass
  """

  alias Prismatic.GitLab.BrutalEnforcer

  require Logger

  @doc """
  Intercepts command before execution to enforce GitLab issue creation.

  ## Command Flow
  1. User executes: `/brainstorm AI agent coordination`
  2. Interceptor creates GitLab issue: "Command: brainstorm - AI agent coordination"
  3. Command executes normally with issue reference
  4. Results are linked to the issue

  ## Enforced Commands
  All AIAD commands are enforced, including:
  - /brainstorm, /code, /explain, /quickstart
  - /architect, /evolve, /svihadlo, /investigate
  - /orchestrate, /fix, /optimize, /refactor
  - /archer-supreme, /emergency

  Returns {:ok, context} with issue_id or {:error, reason} to block command
  """
  def before_command_execute(command_name, args, context \\ %{}) do
    Logger.info("[CommandInterceptor] Enforcing GitLab issue for command: #{command_name}")

    # Determine if this command should be enforced
    if should_enforce_command?(command_name) do
      enforce_command_issue(command_name, args, context)
    else
      Logger.debug("[CommandInterceptor] Command #{command_name} exempted from enforcement")
      {:ok, context}
    end
  end

  @doc """
  Updates issue after command completion with results and deliverables.
  """
  def after_command_complete(command_name, _args, context, results) do
    case Map.get(context, :issue_id) do
      nil ->
        Logger.warning("[CommandInterceptor] No issue_id in context for #{command_name}")
        {:ok, results}

      issue_id ->
        update_issue_with_results(issue_id, command_name, results)
        {:ok, results}
    end
  end

  @doc """
  Handles command execution failures by updating the corresponding issue.
  """
  def on_command_error(command_name, _args, context, error) do
    case Map.get(context, :issue_id) do
      nil ->
        Logger.error(
          "[CommandInterceptor] Command error without issue tracking: #{inspect(error)}"
        )

      issue_id ->
        update_issue_with_error(issue_id, command_name, error)
    end

    # Continue error propagation
    {:error, error}
  end

  # Private functions

  @enforced_commands [
    # Core development commands
    "brainstorm",
    "code",
    "explain",
    "quickstart",
    "fix",
    "doc",
    "test",

    # Architecture and planning
    "architect",
    "analyze",
    "focus",
    "evolve",
    "svihadlo",

    # Intelligence and investigation
    "investigate",
    "email-osint",
    "google-hacking",
    "osint-engines",
    "ghost-recon",
    "delta-force",
    "navy-seal",
    "green-beret",

    # Operations and deployment
    "orchestrate",
    "optimize",
    "refactor",
    "ui-enhance",
    "security-audit",
    "perf-profile",
    "validate",
    "health",
    "deploy",

    # Crisis management
    "emergency",
    "archer-supreme",
    "supreme-coordinator",

    # Quality and maintenance
    "quality-enforce",
    "mycelialize",
    "evolve"
  ]

  @exempted_commands [
    # Simple status commands
    "help",
    "status",
    "version",
    "list",

    # Internal system commands that shouldn't create external issues
    "debug",
    "test-internal",
    "config-check"
  ]

  defp should_enforce_command?(command_name) do
    cond do
      command_name in @exempted_commands -> false
      command_name in @enforced_commands -> true
      # Default: enforce unknown commands to be safe
      true -> true
    end
  end

  defp enforce_command_issue(command_name, args, context) do
    command_context = %{
      command: command_name,
      args: format_args(args),
      user: Map.get(context, :user, "claude"),
      session_id: Map.get(context, :session_id, Ecto.UUID.generate()),
      timestamp: DateTime.utc_now(),
      platform: "aiad"
    }

    metadata = %{
      interception_point: "before_execute",
      command_type: determine_command_type(command_name),
      estimated_duration: estimate_command_duration(command_name),
      complexity: estimate_command_complexity(command_name)
    }

    case BrutalEnforcer.enforce_issue_creation(:command, command_context, metadata) do
      {:ok, issue} ->
        Logger.info(
          "[CommandInterceptor] Issue ##{issue.external_id} created for #{command_name}"
        )

        enhanced_context =
          Map.merge(context, %{
            issue_id: issue.id,
            external_issue_id: issue.external_id,
            issue_title: issue.title,
            enforcement_success: true
          })

        {:ok, enhanced_context}

      {:error, reason} ->
        Logger.error("[CommandInterceptor] BLOCKING command #{command_name}: #{inspect(reason)}")

        # Create emergency blocking response
        blocking_error = %{
          type: :brutal_enforcement_failure,
          command: command_name,
          reason: reason,
          message: """
          ❌ COMMAND BLOCKED BY BRUTAL GITLAB ENFORCEMENT

          Command: #{command_name}
          Error: #{inspect(reason)}

          This command cannot execute without a corresponding GitLab issue.
          The enforcement system is protecting project tracking integrity.

          🚨 If this is an emergency, use manual override:
          export GITLAB_BRUTAL_OVERRIDE="EMERGENCY_$(date +%s)"
          """,
          timestamp: DateTime.utc_now()
        }

        {:error, blocking_error}
    end
  end

  defp format_args(args) when is_binary(args), do: args
  defp format_args(args) when is_list(args), do: Enum.join(args, " ")
  defp format_args(args), do: inspect(args)

  defp determine_command_type(command_name) do
    cond do
      command_name in ["brainstorm", "architect", "focus"] -> :planning
      command_name in ["code", "quickstart", "svihadlo"] -> :development
      command_name in ["investigate", "email-osint", "google-hacking"] -> :intelligence
      command_name in ["fix", "debug", "optimize"] -> :maintenance
      command_name in ["deploy", "health", "emergency"] -> :operations
      command_name in ["archer-supreme", "orchestrate"] -> :coordination
      true -> :general
    end
  end

  defp estimate_command_duration(command_name) do
    case command_name do
      # Quick commands (< 5 minutes)
      name when name in ["status", "list", "help"] -> :quick
      # Medium commands (5-30 minutes)
      name when name in ["fix", "explain", "doc"] -> :medium
      # Long commands (30 minutes - 2 hours)
      name when name in ["code", "architect", "investigate"] -> :long
      # Extended commands (> 2 hours)
      name when name in ["evolve", "archer-supreme", "orchestrate"] -> :extended
      # Default to medium for unknown commands
      _ -> :medium
    end
  end

  defp estimate_command_complexity(command_name) do
    case command_name do
      # Simple commands
      name when name in ["help", "status", "doc"] -> :simple
      # Medium complexity
      name when name in ["fix", "code", "explain"] -> :medium
      # Complex commands
      name when name in ["architect", "investigate", "orchestrate"] -> :complex
      # Ultra-complex
      name when name in ["archer-supreme", "evolve"] -> :ultra
      # Default
      _ -> :medium
    end
  end

  defp update_issue_with_results(issue_id, command_name, results) do
    Logger.info(
      "[CommandInterceptor] Updating issue #{issue_id} with results for #{command_name}"
    )

    update_data = %{
      status: :done,
      completion_time: DateTime.utc_now(),
      results_summary: format_results_summary(results),
      metadata: %{
        command_completed: true,
        completion_status: :success,
        results_available: true
      }
    }

    # This would update the actual issue
    # For now, just log the action
    Logger.info("[CommandInterceptor] Issue update: #{inspect(update_data)}")
  end

  defp update_issue_with_error(issue_id, command_name, error) do
    Logger.error("[CommandInterceptor] Updating issue #{issue_id} with error for #{command_name}")

    update_data = %{
      status: :blocked,
      error_time: DateTime.utc_now(),
      error_details: format_error_details(error),
      metadata: %{
        command_failed: true,
        completion_status: :error,
        requires_debugging: true
      }
    }

    # This would update the actual issue
    Logger.error("[CommandInterceptor] Issue error update: #{inspect(update_data)}")
  end

  defp format_results_summary(results) when is_binary(results) do
    # Truncate very long results
    if String.length(results) > 500 do
      String.slice(results, 0, 500) <> "\n\n... (truncated)"
    else
      results
    end
  end

  defp format_results_summary(results) do
    inspect(results, limit: 500)
  end

  defp format_error_details(error) when is_binary(error), do: error
  defp format_error_details(error), do: inspect(error, limit: 500)
end
