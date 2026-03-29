defmodule PrismaticWeb.Contexts.AgentManagement do
  @moduledoc """
  Agent Management Context - Production-ready CRUD operations for agent registry.

  Provides comprehensive agent lifecycle management:
  - Create new agents with validation
  - Read agent details and status
  - Update agent configuration and metadata
  - Delete agents with proper cleanup
  - Bulk operations for enterprise management
  - Health monitoring and performance tracking
  """

  import Ecto.Query

  alias PrismaticWeb.Repo
  alias PrismaticWeb.Schemas.AgentExecution
  alias PrismaticWeb.Schemas.AgentRegistry

  require Logger

  ## Agent CRUD Operations

  @doc """
  Lists all agents with optional filtering and pagination.
  """
  @spec list_agents(term()) :: list()
  def list_agents(opts \\ []) do
    query = from(a in AgentRegistry, order_by: [desc: a.inserted_at])

    query =
      case Keyword.get(opts, :status) do
        nil -> query
        status -> from(a in query, where: a.status == ^status)
      end

    query =
      case Keyword.get(opts, :type) do
        nil -> query
        type -> from(a in query, where: a.type == ^type)
      end

    limit = Keyword.get(opts, :limit, 100)
    query = from(a in query, limit: ^limit)

    Repo.all(query)
  end

  @doc """
  Gets a single agent by ID.
  """
  @spec get_agent(term()) :: {:ok, term()} | {:error, term()}
  def get_agent(id) do
    case Repo.get(AgentRegistry, id) do
      nil -> {:error, :not_found}
      agent -> {:ok, agent}
    end
  end

  @doc """
  Gets a single agent by agent_key.
  """
  @spec get_agent_by_key(term()) :: {:ok, term()} | {:error, term()}
  def get_agent_by_key(agent_key) do
    case Repo.get_by(AgentRegistry, agent_key: agent_key) do
      nil -> {:error, :not_found}
      agent -> {:ok, agent}
    end
  end

  @doc """
  Creates a new agent with validation.
  """
  @spec create_agent(term()) :: {:ok, term()} | {:error, term()}
  def create_agent(attrs) do
    %AgentRegistry{}
    |> AgentRegistry.changeset(attrs)
    |> Repo.insert()
    |> case do
      {:ok, agent} ->
        Logger.info("Created agent: #{agent.agent_key}")
        {:ok, agent}

      {:error, changeset} ->
        Logger.error("Failed to create agent: #{inspect(changeset.errors)}")
        {:error, changeset}
    end
  end

  @doc """
  Updates an existing agent.
  """
  @spec update_agent(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_agent(%AgentRegistry{} = agent, attrs) do
    agent
    |> AgentRegistry.changeset(attrs)
    |> Repo.update()
    |> case do
      {:ok, updated_agent} ->
        Logger.info("Updated agent: #{updated_agent.agent_key}")
        {:ok, updated_agent}

      {:error, changeset} ->
        Logger.error("Failed to update agent: #{inspect(changeset.errors)}")
        {:error, changeset}
    end
  end

  @doc """
  Updates agent status.
  """
  def update_agent_status(agent_id, status)
      when status in ["active", "idle", "busy", "failed", "maintenance", "deprecated"] do
    case get_agent(agent_id) do
      {:ok, agent} ->
        agent
        |> Ecto.Changeset.change(status: status, last_health_check_at: DateTime.truncate(DateTime.utc_now(), :second))
        |> Repo.update()
        |> case do
          {:ok, updated_agent} ->
            Logger.info("Updated agent status: #{updated_agent.agent_key} -> #{status}")
            {:ok, updated_agent}

          {:error, changeset} ->
            {:error, changeset}
        end

      error ->
        error
    end
  end

  @doc """
  Deletes an agent and all associated executions.
  """
  @spec delete_agent(term()) :: :ok | {:error, term()}
  def delete_agent(%AgentRegistry{} = agent) do
    Repo.transaction(fn ->
      # Delete all executions first
      Repo.delete_all(from(e in AgentExecution, where: e.agent_id == ^agent.id))

      # Delete the agent
      case Repo.delete(agent) do
        {:ok, deleted_agent} ->
          Logger.info("Deleted agent: #{deleted_agent.agent_key}")
          deleted_agent

        {:error, changeset} ->
          Repo.rollback(changeset)
      end
    end)
  end

  @doc """
  Deletes an agent by ID.
  """
  @spec delete_agent_by_id(term()) :: :ok | {:error, term()}
  def delete_agent_by_id(agent_id) do
    case get_agent(agent_id) do
      {:ok, agent} -> delete_agent(agent)
      error -> error
    end
  end

  ## Agent Execution Tracking

  @doc """
  Records a new agent execution.
  """
  @spec record_execution(term(), term()) :: term()
  def record_execution(agent_id, execution_attrs) do
    attrs = Map.put(execution_attrs, :agent_id, agent_id)

    %AgentExecution{}
    |> AgentExecution.changeset(attrs)
    |> Repo.insert()
    |> case do
      {:ok, execution} ->
        # Update agent metrics
        update_agent_metrics(agent_id)
        {:ok, execution}

      error ->
        error
    end
  end

  @doc """
  Gets execution history for an agent.
  """
  @spec get_agent_executions(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_agent_executions(agent_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)

    query =
      from(e in AgentExecution,
        where: e.agent_id == ^agent_id,
        order_by: [desc: e.started_at],
        limit: ^limit
      )

    Repo.all(query)
  end

  ## Health and Performance

  @doc """
  Updates agent health metrics based on recent executions.
  """
  @spec update_agent_health(term()) :: {:ok, term()} | {:error, term()}
  def update_agent_health(agent_id) do
    case get_agent(agent_id) do
      {:ok, agent} ->
        health_score = calculate_health_score(agent_id)

        agent
        |> Ecto.Changeset.change(
          health_score: health_score,
          last_health_check_at: DateTime.truncate(DateTime.utc_now(), :second)
        )
        |> Repo.update()

      error ->
        error
    end
  end

  @doc """
  Gets comprehensive agent statistics.
  """
  @spec get_agent_stats() :: {:ok, term()} | {:error, term()}
  def get_agent_stats do
    total_agents = Repo.aggregate(AgentRegistry, :count, :id)
    active_agents = Repo.aggregate(from(a in AgentRegistry, where: a.status == "active"), :count, :id)
    busy_agents = Repo.aggregate(from(a in AgentRegistry, where: a.status == "busy"), :count, :id)

    total_executions = Repo.aggregate(AgentExecution, :count, :id)

    today_start = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_date() |> DateTime.new!(~T[00:00:00])

    executions_today =
      Repo.aggregate(
        from(e in AgentExecution, where: e.started_at >= ^today_start),
        :count,
        :id
      )

    avg_health_score =
      Repo.aggregate(
        from(a in AgentRegistry, where: not is_nil(a.health_score)),
        :avg,
        :health_score
      ) || 1.0

    # Calculate additional stats for compatibility
    total_tasks = total_executions

    completed_tasks =
      Repo.aggregate(
        from(e in AgentExecution, where: e.status == "completed"),
        :count,
        :id
      )

    average_tasks_per_agent =
      if total_agents > 0 do
        Float.round(total_tasks / total_agents, 2)
      else
        0.0
      end

    %{
      total_agents: total_agents,
      active_agents: active_agents,
      # Add missing field
      active_tasks: busy_agents,
      total_executions: total_executions,
      total_tasks: total_tasks,
      completed_tasks: completed_tasks,
      executions_today: executions_today,
      average_tasks_per_agent: average_tasks_per_agent,
      avg_health_score: Float.round(avg_health_score, 2),
      last_updated: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  ## Private Helper Functions

  defp update_agent_metrics(agent_id) do
    # Calculate metrics from executions
    executions = get_agent_executions(agent_id, limit: 1000)

    total_executions = length(executions)
    successful_executions = Enum.count(executions, &(&1.status == "completed"))
    failed_executions = Enum.count(executions, &(&1.status == "failed"))

    avg_execution_time =
      if total_executions > 0 do
        executions
        |> Enum.filter(& &1.duration_ms)
        |> Enum.map(& &1.duration_ms)
        |> case do
          [] -> nil
          durations -> Enum.sum(durations) / length(durations)
        end
      end

    last_execution_at =
      executions
      |> Enum.map(& &1.started_at)
      |> Enum.max(DateTime, fn -> nil end)

    # Update agent with calculated metrics
    case get_agent(agent_id) do
      {:ok, agent} ->
        agent
        |> Ecto.Changeset.change(%{
          total_executions: total_executions,
          successful_executions: successful_executions,
          failed_executions: failed_executions,
          avg_execution_time_ms: avg_execution_time,
          last_execution_at: last_execution_at
        })
        |> Repo.update()

      error ->
        error
    end
  end

  defp calculate_health_score(agent_id) do
    executions = get_agent_executions(agent_id, limit: 100)

    if Enum.empty?(executions) do
      1.0
    else
      success_rate = Enum.count(executions, &(&1.status == "completed")) / length(executions)

      # Factor in recency - more recent executions have higher weight
      now = DateTime.truncate(DateTime.utc_now(), :second)

      recency_score =
        executions
        |> Enum.map(fn exec ->
          hours_ago = DateTime.diff(now, exec.started_at, :hour)
          # Decay over a week
          max(0.1, 1.0 - hours_ago / 168)
        end)
        |> Enum.sum()
        |> Kernel./(length(executions))

      # Combine success rate and recency
      health_score = success_rate * 0.7 + recency_score * 0.3
      Float.round(health_score, 3)
    end
  end

  ## Validation Helpers

  @doc """
  Validates agent creation parameters.
  """
  @spec validate_agent_params(term()) :: :ok | {:error, term()}
  def validate_agent_params(params) do
    errors = []

    errors =
      if is_nil(params["agent_key"]) or String.trim(params["agent_key"]) == "" do
        ["Agent key is required" | errors]
      else
        errors
      end

    errors =
      if is_nil(params["name"]) or String.trim(params["name"]) == "" do
        ["Agent name is required" | errors]
      else
        errors
      end

    errors =
      if is_nil(params["type"]) or String.trim(params["type"]) == "" do
        ["Agent type is required" | errors]
      else
        errors
      end

    # Check for duplicate agent_key
    errors =
      case Repo.get_by(AgentRegistry, agent_key: params["agent_key"]) do
        nil -> errors
        _existing -> ["Agent key already exists" | errors]
      end

    if errors == [] do
      :ok
    else
      {:error, errors}
    end
  end

  ## Bulk Operations

  @doc """
  Performs bulk status update on multiple agents.
  """
  @spec bulk_update_status(term(), term()) :: term()
  def bulk_update_status(agent_ids, status) when is_list(agent_ids) do
    query = from(a in AgentRegistry, where: a.id in ^agent_ids)

    {count, _} =
      Repo.update_all(query,
        set: [
          status: status,
          last_health_check_at: DateTime.truncate(DateTime.utc_now(), :second),
          updated_at: DateTime.truncate(DateTime.utc_now(), :second)
        ]
      )

    Logger.info("Bulk updated #{count} agents to status: #{status}")
    {:ok, count}
  end

  @doc """
  Performs health check on all agents.
  """
  @spec perform_health_check_all() :: term()
  def perform_health_check_all do
    agents = list_agents()

    results =
      Enum.map(agents, fn agent ->
        case update_agent_health(agent.id) do
          {:ok, updated_agent} -> {:ok, updated_agent.id}
          {:error, reason} -> {:error, agent.id, reason}
        end
      end)

    successful = Enum.count(results, &match?({:ok, _}, &1))
    failed = Enum.count(results, &match?({:error, _, _}, &1))

    Logger.info("Health check completed: #{successful} successful, #{failed} failed")

    %{
      total_checked: length(results),
      successful: successful,
      failed: failed,
      results: results
    }
  end

  ## Claude Agents Sync Functionality

  @doc """
  Syncs all .claude/agents/*.md files to the database.
  Parses frontmatter and imports agent definitions.
  """
  @spec sync_claude_agents() :: term()
  def sync_claude_agents do
    # Try multiple possible paths for the .claude/agents directory
    possible_paths = [
      # Current directory
      ".claude/agents",
      # From apps/prismatic_web
      "../../.claude/agents",
      # Absolute from cwd
      Path.join([File.cwd!(), ".claude", "agents"]),
      # Up two levels
      Path.join([File.cwd!(), "..", "..", ".claude", "agents"])
    ]

    agents_dir =
      Enum.find(possible_paths, fn path ->
        File.exists?(path) && File.dir?(path)
      end)

    case agents_dir do
      nil ->
        Logger.error("Could not find .claude/agents directory in any of: #{inspect(possible_paths)}")
        {:error, "Could not find .claude/agents directory"}

      found_path ->
        Logger.info("Found .claude/agents directory at: #{found_path}")
        sync_agents_from_directory(found_path)
    end
  end

  defp sync_agents_from_directory(agents_dir) do
    # Recursively find all .md files in the directory tree
    md_files = find_all_md_files(agents_dir)

    Logger.info("Found #{length(md_files)} .md files to process")

    results =
      Enum.map(md_files, fn file_path ->
        filename = Path.basename(file_path)
        sync_single_agent_file(file_path, filename)
      end)

    successful = Enum.count(results, &match?({:ok, _}, &1))
    failed = Enum.count(results, &match?({:error, _, _}, &1))
    skipped = Enum.count(results, &match?({:skipped, _}, &1))

    Logger.info("Claude agents sync completed: #{successful} successful, #{failed} failed, #{skipped} skipped")

    %{
      total_files: length(md_files),
      successful: successful,
      failed: failed,
      skipped: skipped,
      results: results
    }
  end

  defp find_all_md_files(directory) do
    case File.ls(directory) do
      {:ok, entries} ->
        Enum.flat_map(entries, fn entry ->
          full_path = Path.join(directory, entry)

          cond do
            File.dir?(full_path) ->
              # Recursively scan subdirectories
              find_all_md_files(full_path)

            String.ends_with?(entry, ".md") ->
              # Include .md files
              [full_path]

            true ->
              # Skip other files
              []
          end
        end)

      {:error, reason} ->
        Logger.error("Failed to read directory #{directory}: #{inspect(reason)}")
        []
    end
  end

  defp sync_single_agent_file(file_path, filename) do
    case File.read(file_path) do
      {:ok, content} ->
        case parse_agent_frontmatter(content, filename) do
          {:ok, agent_attrs} ->
            # Check if agent already exists
            case get_agent_by_key(agent_attrs.agent_key) do
              {:ok, existing_agent} ->
                # Update existing agent
                case update_agent(existing_agent, agent_attrs) do
                  {:ok, updated_agent} ->
                    {:ok, %{action: :updated, agent: updated_agent, file: filename}}

                  {:error, changeset} ->
                    {:error, filename, "Update failed: #{format_changeset_errors(changeset)}"}
                end

              {:error, :not_found} ->
                # Create new agent
                case create_agent(agent_attrs) do
                  {:ok, new_agent} ->
                    {:ok, %{action: :created, agent: new_agent, file: filename}}

                  {:error, changeset} ->
                    {:error, filename, "Creation failed: #{format_changeset_errors(changeset)}"}
                end
            end

          {:skipped, reason} ->
            {:skipped, %{file: filename, reason: reason}}

          {:error, reason} ->
            {:error, filename, "Parse failed: #{reason}"}
        end

      {:error, reason} ->
        {:error, filename, "File read failed: #{inspect(reason)}"}
    end
  end

  defp parse_agent_frontmatter(content, filename) do
    # Skip certain files
    skip_files = ["README.md", "FRONTMATTER_STANDARD.md", "AGENT_REGISTRY.md", "registry.md"]

    if Enum.any?(skip_files, &String.contains?(filename, &1)) do
      {:skipped, "Documentation file"}
    else
      case extract_frontmatter(content) do
        {:ok, frontmatter} ->
          convert_frontmatter_to_agent_attrs(frontmatter, filename)

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  defp extract_frontmatter(content) do
    case String.split(content, "---", parts: 3) do
      ["", frontmatter_text, _body] ->
        try do
          # Parse YAML frontmatter
          case YamlElixir.read_from_string(frontmatter_text) do
            {:ok, frontmatter} -> {:ok, frontmatter}
            {:error, reason} -> {:error, "YAML parse error: #{inspect(reason)}"}
          end
        rescue
          _e in [RuntimeError, ArgumentError, FunctionClauseError] -> {:error, "Failed to parse YAML frontmatter"}
        end

      _ ->
        {:error, "No valid frontmatter found"}
    end
  end

  defp convert_frontmatter_to_agent_attrs(frontmatter, filename) do
    # Extract agent key from filename or frontmatter
    agent_key =
      frontmatter["name"] || frontmatter["task_agent_name"] ||
        filename |> Path.basename(".md") |> String.replace("-", "_")

    # Determine agent type based on category
    agent_type =
      case frontmatter["category"] do
        "Core" -> "supreme_coordinator"
        "UI/UX" -> "domain_specialist"
        "Infrastructure" -> "tactical_command"
        "Intelligence" -> "intelligence_unit"
        "Quality" -> "domain_specialist"
        "Domain-Specific" -> "domain_specialist"
        _ -> "tactical_squad"
      end

    # Extract capabilities from tools and domains
    capabilities =
      %{}
      |> maybe_add_capabilities_from_tools(frontmatter["tools"])
      |> maybe_add_capabilities_from_domains(frontmatter["primary_domains"])
      |> maybe_add_capabilities_from_domains(frontmatter["knowledge_areas"])

    # Build configuration from frontmatter
    configuration = %{
      "model" => frontmatter["model"],
      "priority" => frontmatter["priority"],
      "scope" => frontmatter["scope"],
      "coordinates_with" => frontmatter["coordinates_with"] || [],
      "delegates_to" => frontmatter["delegates_to"] || [],
      "escalates_to" => frontmatter["escalates_to"] || []
    }

    # Build metadata
    metadata = %{
      "source" => "claude_agents_sync",
      "filename" => filename,
      "last_updated" => frontmatter["last_updated"],
      "category" => frontmatter["category"],
      "platform_components" => frontmatter["platform_components"] || [],
      "compliance_requirements" => frontmatter["compliance_requirements"] || [],
      "testing_requirements" => frontmatter["testing_requirements"] || []
    }

    # Determine specialization domain
    specialization_domain =
      case frontmatter["primary_domains"] do
        [domain | _] -> domain
        _ -> frontmatter["category"] |> to_string() |> String.downcase()
      end

    # Determine hierarchy level based on category and type
    hierarchy_level =
      case frontmatter["category"] do
        "Core" -> 0
        "Infrastructure" -> 1
        "Intelligence" -> 2
        _ -> 3
      end

    attrs = %{
      agent_key: agent_key,
      name:
        frontmatter["description"] ||
          agent_key |> String.replace("_", " ") |> String.split() |> Enum.map_join(" ", &String.capitalize/1),
      type: agent_type,
      status: "active",
      version: frontmatter["version"] || "1.0.0",
      capabilities: capabilities,
      configuration: configuration,
      metadata: metadata,
      specialization_domain: specialization_domain,
      hierarchy_level: hierarchy_level,
      health_score: 1.0,
      last_health_check_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    {:ok, attrs}
  rescue
    error in [RuntimeError, ArgumentError, FunctionClauseError, KeyError] ->
      {:error, "Conversion failed: #{inspect(error)}"}
  end

  defp maybe_add_capabilities_from_tools(capabilities, nil), do: capabilities

  defp maybe_add_capabilities_from_tools(capabilities, tools) when is_list(tools) do
    tool_capabilities = Map.new(tools, &{String.downcase(to_string(&1)), true})

    Map.merge(capabilities, tool_capabilities)
  end

  defp maybe_add_capabilities_from_tools(capabilities, _), do: capabilities

  defp maybe_add_capabilities_from_domains(capabilities, nil), do: capabilities

  defp maybe_add_capabilities_from_domains(capabilities, domains) when is_list(domains) do
    domain_capabilities = Map.new(domains, &{String.downcase(to_string(&1)), true})

    Map.merge(capabilities, domain_capabilities)
  end

  defp maybe_add_capabilities_from_domains(capabilities, _), do: capabilities

  defp format_changeset_errors(changeset) do
    Enum.map_join(changeset.errors, ", ", fn {field, {message, _}} -> "#{field}: #{message}" end)
  end
end
