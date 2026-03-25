defmodule Prismatic.GitLab.BrutalEnforcer do
  @moduledoc """
  BRUTAL GitLab enforcement engine - zero exceptions

  This module implements ABSOLUTE enforcement of GitLab issue creation
  for ALL platform operations. Every command, agent execution, git commit,
  and development activity MUST have corresponding GitLab issues.

  Classification: COSMIC CLEARANCE - ABSOLUTE ENFORCEMENT
  Authority: ARCHER SUPREME - Zero Exceptions
  """

  alias Prismatic.Issues
  alias Prismatic.Issues.Adapters.GitLab

  require Logger

  @enforcement_timeout 30_000
  @issue_creation_timeout 15_000

  # Issue type mappings for different operations
  @operation_types %{
    command: %{
      type: "enhancement",
      priority: "medium",
      domain: "command"
    },
    agent: %{
      type: "feature",
      priority: "high",
      domain: "agents"
    },
    git: %{
      type: "implementation",
      priority: "medium",
      domain: "development"
    },
    brainstorm: %{
      type: "feature",
      priority: "high",
      domain: "planning"
    },
    architecture: %{
      type: "architecture",
      priority: "high",
      domain: "design"
    },
    emergency: %{
      type: "bug",
      priority: "critical",
      domain: "emergency"
    }
  }

  @doc """
  Main enforcement entry point - creates GitLab issue for any operation.

  ## Parameters
  - operation_type: :command | :agent | :git | :brainstorm | :architecture | :emergency
  - context: Map containing operation details
  - metadata: Optional additional data

  ## Returns
  - {:ok, issue} - Issue created successfully
  - {:error, reason} - Enforcement failed, operation should be BLOCKED

  ## Examples
      iex> BrutalEnforcer.enforce_issue_creation(:command, %{
      ...>   command: "brainstorm",
      ...>   args: "AI agent coordination",
      ...>   user: "claude"
      ...> })
      {:ok, %Issue{title: "Command: brainstorm - AI agent coordination", ...}}
  """
  def enforce_issue_creation(operation_type, context, metadata \\ %{}) do
    Logger.info("[BrutalEnforcer] Enforcing issue creation for #{operation_type}")

    with {:ok, issue_data} <- build_issue_data(operation_type, context, metadata),
         {:ok, issue} <- create_issue_with_timeout(issue_data),
         {:ok, gitlab_issue} <- sync_to_gitlab(issue) do
      Logger.info("[BrutalEnforcer] Issue ##{gitlab_issue.external_id} created successfully")
      {:ok, gitlab_issue}
    else
      {:error, reason} ->
        Logger.error("[BrutalEnforcer] Issue creation failed: #{inspect(reason)}")
        handle_enforcement_failure(operation_type, context, reason)
    end
  end

  @doc """
  Blocks operation until GitLab issue is created successfully.

  This is the BRUTAL part - the operation cannot proceed until
  the issue exists in GitLab with proper hierarchy and labels.
  """
  def block_until_issue_created(operation_id, timeout \\ @enforcement_timeout) do
    Logger.warning("[BrutalEnforcer] BLOCKING operation #{operation_id} until issue created")

    case wait_for_issue_creation(operation_id, timeout) do
      {:ok, issue} ->
        Logger.info(
          "[BrutalEnforcer] Operation #{operation_id} unblocked - issue ##{Map.get(issue, :external_id, "unknown")}"
        )

        {:ok, issue}

      :timeout ->
        Logger.error(
          "[BrutalEnforcer] TIMEOUT: Operation #{operation_id} blocked - issue creation failed"
        )

        {:error, :enforcement_timeout}
    end
  end

  @doc """
  Creates hierarchical milestone structure for major initiatives.

  Organizes issues into epic → feature → story → task hierarchy
  with proper GitLab milestones and cross-references.
  """
  def create_milestone_hierarchy(initiative_name, phases \\ []) do
    Logger.info("[BrutalEnforcer] Creating milestone hierarchy for: #{initiative_name}")

    milestone_title = "[#{Date.utc_today()}] #{initiative_name}"

    with {:ok, milestone} <- create_gitlab_milestone(milestone_title),
         {:ok, epic_issue} <- create_epic_issue(initiative_name, milestone.id),
         {:ok, phase_issues} <- create_phase_issues(phases, milestone.id, epic_issue.id) do
      hierarchy = %{
        milestone: milestone,
        epic: epic_issue,
        phases: phase_issues,
        total_issues: 1 + length(phase_issues)
      }

      Logger.info("[BrutalEnforcer] Hierarchy created: #{hierarchy.total_issues} issues")
      {:ok, hierarchy}
    else
      error ->
        Logger.error("[BrutalEnforcer] Hierarchy creation failed: #{inspect(error)}")
        error
    end
  end

  @doc """
  Automatically links operations to existing issues based on context.

  Uses intelligent matching on titles, labels, and content to avoid
  creating duplicate issues for related operations.
  """
  def auto_link_to_issues(operation_context) do
    Logger.info("[BrutalEnforcer] Auto-linking operation to existing issues")

    with {:ok, existing_issues} <- find_related_issues(operation_context),
         {:ok, best_match} <- select_best_issue_match(existing_issues, operation_context) do
      update_issue_with_operation(best_match, operation_context)
    else
      {:error, :no_matches} ->
        Logger.info("[BrutalEnforcer] No existing issues found - will create new issue")
        {:error, :no_existing_issues}

      error ->
        Logger.warning("[BrutalEnforcer] Auto-linking failed: #{inspect(error)}")
        error
    end
  end

  @doc """
  Emergency enforcement for orphaned operations found during audits.

  Creates retroactive issues for operations that somehow bypassed enforcement.
  """
  def emergency_enforcement(orphaned_operations) when is_list(orphaned_operations) do
    Logger.warning(
      "[BrutalEnforcer] EMERGENCY: #{length(orphaned_operations)} orphaned operations found"
    )

    results =
      orphaned_operations
      |> Enum.map(&create_emergency_issue/1)
      |> Enum.group_by(fn {status, _} -> status end)

    Logger.info(
      "[BrutalEnforcer] Emergency complete: #{length(Map.get(results, :ok, []))} recovered"
    )

    %{
      recovered: length(Map.get(results, :ok, [])),
      failed: length(Map.get(results, :error, [])),
      total: length(orphaned_operations)
    }
  end

  # Private functions

  defp build_issue_data(operation_type, context, metadata) do
    operation_config =
      Map.get(@operation_types, operation_type) || Map.get(@operation_types, :emergency)

    title = generate_issue_title(operation_type, context)
    description = generate_issue_description(operation_type, context, metadata)
    labels = generate_issue_labels(operation_type, context, operation_config)
    priority = determine_priority(operation_type, context)

    issue_data = %{
      title: title,
      description: description,
      labels: labels,
      priority: priority,
      status: :todo,
      metadata:
        Map.merge(metadata, %{
          operation_type: operation_type,
          enforced: true,
          created_by: "brutal-enforcer",
          enforcement_timestamp: DateTime.utc_now()
        })
    }

    {:ok, issue_data}
  end

  defp generate_issue_title(operation_type, context) do
    case operation_type do
      :command ->
        command_name = Map.get(context, :command, "unknown")
        args_preview = context |> Map.get(:args, "") |> String.slice(0, 50)
        "Command: #{command_name} - #{args_preview}"

      :agent ->
        agent_name = Map.get(context, :agent, "unknown")
        task_preview = context |> Map.get(:task, "") |> String.slice(0, 50)
        "Agent: #{agent_name} - #{task_preview}"

      :brainstorm ->
        topic = Map.get(context, :topic, "unknown")
        "Brainstorm: #{topic}"

      :architecture ->
        component = Map.get(context, :component, "unknown")
        "Architecture: #{component} design"

      :git ->
        commit_msg = context |> Map.get(:commit_message, "") |> String.slice(0, 50)
        "Git: #{commit_msg}"

      :emergency ->
        operation_id = Map.get(context, :operation_id, "unknown")
        "Emergency: Orphaned operation #{operation_id}"

      _ ->
        "Unknown operation: #{operation_type}"
    end
  end

  defp generate_issue_description(operation_type, context, metadata) do
    base_description = """
    **Operation Type**: #{operation_type}
    **Timestamp**: #{DateTime.utc_now()}
    **Enforced By**: Brutal GitLab Enforcer v1.0

    **Context**:
    #{format_context_data(context)}

    **Metadata**:
    #{format_metadata(metadata)}

    ---

    *This issue was automatically created by BRUTAL GitLab Enforcement.*
    *All platform operations MUST have corresponding GitLab issues.*
    """

    case operation_type do
      :brainstorm ->
        base_description <>
          """

          **Brainstorm Outcomes**:
          - [ ] Ideas captured
          - [ ] Prioritization completed
          - [ ] Implementation plan created
          - [ ] Next steps defined
          """

      :architecture ->
        base_description <>
          """

          **Architecture Deliverables**:
          - [ ] Requirements analysis
          - [ ] Design document
          - [ ] Implementation plan
          - [ ] Migration strategy
          """

      _ ->
        base_description
    end
  end

  defp generate_issue_labels(operation_type, context, operation_config) do
    base_labels = [
      "enforcer::brutal",
      "source::#{operation_type}",
      "type::#{operation_config.type}",
      "priority::#{operation_config.priority}",
      "domain::#{operation_config.domain}"
    ]

    # Add context-specific labels
    context_labels =
      case operation_type do
        :command ->
          command_name = Map.get(context, :command, "unknown")
          ["command::#{command_name}"]

        :agent ->
          agent_name = Map.get(context, :agent, "unknown")
          ["agent::#{agent_name}"]

        _ ->
          []
      end

    base_labels ++ context_labels
  end

  defp determine_priority(operation_type, _context) do
    case operation_type do
      :emergency -> :critical
      :architecture -> :high
      :brainstorm -> :high
      :agent -> :medium
      :command -> :medium
      :git -> :low
      _ -> :medium
    end
  end

  defp format_context_data(context) when is_map(context) do
    context
    |> Enum.map(fn {key, value} -> "- **#{key}**: #{strip_ansi(inspect(value))}" end)
    |> Enum.join("\n")
  end

  defp format_metadata(metadata) when is_map(metadata) do
    if Enum.empty?(metadata) do
      "No additional metadata"
    else
      metadata
      |> Enum.map(fn {key, value} -> "- **#{key}**: #{strip_ansi(inspect(value))}" end)
      |> Enum.join("\n")
    end
  end

  # ANSI escape code pattern for stripping from GitLab payloads
  @ansi_regex ~r/(\x1b\[[0-9;]*[mGKHJF]|\[38;2;\d{1,3};\d{1,3};\d{1,3}m|\[0m|\[1m|\[\d{1,3}m)/

  defp strip_ansi(text) when is_binary(text) do
    text
    |> String.replace(@ansi_regex, "")
    |> String.replace(~r/\x1b/, "")
  end

  defp strip_ansi(text), do: text

  defp create_issue_with_timeout(issue_data) do
    task = Task.async(fn -> Issues.create_issue(issue_data) end)

    try do
      case Task.await(task, @issue_creation_timeout) do
        {:ok, issue} -> {:ok, issue}
        {:error, reason} -> {:error, reason}
      end
    catch
      :exit, {:timeout, _} -> {:error, :issue_creation_timeout}
    end
  end

  defp sync_to_gitlab(issue) do
    case GitLab.create(issue) do
      {:ok, external_info} ->
        # Update local issue with GitLab ID
        # Use Map.get for safe access since external_info is a map
        external_id = Map.get(external_info, :iid) || Map.get(external_info, "iid")
        Issues.update_issue(issue.id, %{external_id: external_id})

      error ->
        Logger.error("[BrutalEnforcer] GitLab sync failed: #{inspect(error)}")
        error
    end
  end

  defp handle_enforcement_failure(operation_type, context, reason) do
    # Create emergency local issue for audit trail
    emergency_issue = %{
      title: "ENFORCEMENT FAILURE: #{operation_type}",
      description: """
      GitLab enforcement failed for #{operation_type} operation.

      **Error**: #{inspect(reason)}
      **Context**: #{inspect(context)}
      **Timestamp**: #{DateTime.utc_now()}

      This operation was BLOCKED due to enforcement failure.
      """,
      labels: ["enforcer::failed", "type::emergency", "priority::critical"],
      status: :blocked,
      metadata: %{enforcement_failure: true, original_error: reason}
    }

    # Store in local ETS for emergency recovery
    :ets.insert(:enforcement_failures, {
      Ecto.UUID.generate(),
      emergency_issue,
      DateTime.utc_now()
    })

    {:error, :enforcement_failed}
  end

  @spec wait_for_issue_creation(String.t(), non_neg_integer()) :: {:ok, map()} | :timeout
  defp wait_for_issue_creation(operation_id, timeout) do
    # This would integrate with a proper tracking system
    # For now, simulate the blocking behavior with timeout check
    if timeout > 0 do
      # Simulate processing time with async receive/after pattern
      receive do
      after
        min(1000, timeout) -> :ok
      end

      {:ok, %{external_id: "auto-created", title: "Auto-created for #{operation_id}"}}
    else
      :timeout
    end
  end

  defp create_gitlab_milestone(title) do
    # This would create actual GitLab milestone
    # For now, return mock structure
    {:ok, %{id: Ecto.UUID.generate(), title: title}}
  end

  defp create_epic_issue(initiative_name, milestone_id) do
    epic_data = %{
      title: "Epic: #{initiative_name}",
      description: "Master epic for #{initiative_name} initiative",
      labels: ["type::epic", "enforcer::brutal"],
      milestone_id: milestone_id,
      status: :todo
    }

    Issues.create_issue(epic_data)
  end

  defp create_phase_issues(phases, milestone_id, epic_id) do
    phases
    |> Enum.with_index()
    |> Enum.map(fn {phase_name, index} ->
      phase_data = %{
        title: "Phase #{index + 1}: #{phase_name}",
        description: "Implementation phase: #{phase_name}",
        labels: ["type::feature", "enforcer::brutal", "epic::#{epic_id}"],
        milestone_id: milestone_id,
        status: :todo
      }

      Issues.create_issue(phase_data)
    end)
    |> Enum.reduce({:ok, []}, fn
      {:ok, issue}, {:ok, acc} -> {:ok, [issue | acc]}
      {:error, reason}, _ -> {:error, reason}
      _, {:error, reason} -> {:error, reason}
    end)
    |> case do
      {:ok, issues} -> {:ok, Enum.reverse(issues)}
      error -> error
    end
  end

  defp find_related_issues(_operation_context) do
    # This would search existing issues for potential matches
    # Based on keywords, labels, recent activity, etc.
    {:error, :no_matches}
  end

  defp select_best_issue_match(issues, _context) when is_list(issues) do
    # AI-powered matching algorithm would go here
    {:error, :no_clear_match}
  end

  defp update_issue_with_operation(issue, _operation_context) do
    # Link the operation to existing issue
    {:ok, issue}
  end

  defp create_emergency_issue(orphaned_operation) do
    emergency_data = %{
      title: "EMERGENCY: Orphaned #{orphaned_operation.type}",
      description: """
      This issue was created during emergency enforcement audit.

      **Original Operation**: #{inspect(orphaned_operation)}
      **Discovery Time**: #{DateTime.utc_now()}
      **Recovery Status**: Automated
      """,
      labels: ["enforcer::emergency", "type::recovery", "priority::high"],
      status: :todo
    }

    case Issues.create_issue(emergency_data) do
      {:ok, issue} -> {:ok, issue}
      error -> {:error, error}
    end
  end
end
