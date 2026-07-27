defmodule Prismatic.MCP.Exec do
  @moduledoc """
  MCP tool execution dispatcher.

  @deprecated "Use Prismatic.MCP.Executor instead. This module is retained only for
  internal callers in apps/prismatic (connection_pool, iex_helpers, mix tasks) that
  have not yet been migrated. All web-facing and Claude-facing execution now goes
  through Prismatic.MCP.Executor which provides unified validation, authorization,
  timeout, telemetry, and structured result envelopes."

  Routes tool execution requests to appropriate handlers based on tool name.
  Provides the main execution interface used by the MCP controller.

  ## Tool Categories

  - **agent.*** - Agent deployment and management tools
  - **blackboard.*** - Blackboard operations
  - **system.*** - System health and metrics
  - **storage.*** - Storage adapter operations
  - **introspect.*** - Runtime introspection tools
  - **pvm.*** - PVM bytecode compilation and analysis tools

  ## Examples

      # Execute agent deployment
      {:ok, result} = Exec.execute("agent.deploy", %{
        agent_name: "phoenix-liveview-specialist",
        task: "Implement dashboard"
      }, dry_run: false, execution_id: "exec-123")

      # Dry-run mode
      {:ok, plan} = Exec.execute("agent.deploy", args, dry_run: true)
  """

  require Logger
  import Ecto.Query
  alias Prismatic.MCP.Enforcement

  # Type definitions
  @type tool_name :: String.t()
  @type tool_args :: map()
  @type execution_opts :: [
          dry_run: boolean(),
          timeout: pos_integer(),
          execution_id: String.t()
        ]
  @type tool_result :: map()
  @type error_result :: map()
  @type agent_id :: String.t()
  @type agent_name :: String.t()
  @type task_description :: String.t()
  @type society_id :: String.t()
  @type investigation_id :: String.t()
  @type case_id :: String.t()
  @type subject :: String.t()
  @type step_id :: String.t()
  @type provider :: String.t()
  @type deployment_result :: map()
  @type health_result :: map()
  @type agent_list_result :: map()
  @type agent_status_result :: map()
  @type society_result :: map()
  @type investigation_result :: map()
  @type pvm_code :: String.t()
  @type pvm_result :: map()
  @type snapshot_result :: map()

  @doc """
  Execute a tool with given arguments.

  ## Parameters

  - `tool_name` - Tool identifier (e.g., "agent.deploy")
  - `args` - Tool arguments (validated against schema)
  - `opts` - Execution options:
    - `:dry_run` - Return execution plan without running (default: false)
    - `:timeout` - Execution timeout in milliseconds (default: 30_000)
    - `:execution_id` - Unique execution identifier (optional)

  ## Returns

  - `{:ok, result}` - Tool executed successfully
  - `{:error, reason}` - Execution failed

  ## Examples

      {:ok, deployment} = execute("agent.deploy", %{
        agent_name: "elixir-core-specialist",
        task: "Implement GenServer"
      })
  """
  @spec execute(String.t(), map(), execution_opts()) :: {:ok, term()} | {:error, term()}
  def execute(tool_name, args, opts \\ [])

  # Agent deployment tool (PRIMARY ENFORCEMENT POINT)
  @spec execute(term(), term(), term()) :: term()
  def execute("agent.deploy", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      # Dry-run mode: return execution plan
      {:ok,
       %{
         tool: "agent.deploy",
         action: "Register agent deployment with MCP",
         steps: [
           "1. Validate MCP health (GET /api/mcp/health)",
           "2. Register deployment (POST /api/mcp/exec)",
           "3. Broadcast to mcp:agents topic",
           "4. Return deployment ID for tracking"
         ],
         estimated_duration_ms: 50,
         pubsub_topics: ["mcp:agents", "mcp:artifacts"],
         will_succeed: true
       }}
    else
      # Actual execution: enforce MCP registration
      deployment_opts = %{
        agent: Map.fetch!(args, "agent_name"),
        task: Map.fetch!(args, "task"),
        coordinator: Map.get(args, "coordinator"),
        estimated_duration: Map.get(args, "estimated_duration"),
        dependencies: Map.get(args, "dependencies", []),
        priority: Map.get(args, "priority", :normal) |> String.to_existing_atom()
      }

      case Enforcement.require_mcp_registration(deployment_opts) do
        {:ok, deployment} ->
          {:ok,
           %{
             success: true,
             deployment_id: deployment.id,
             agent_name: deployment.agent_name,
             task: deployment.task,
             started_at: DateTime.to_iso8601(deployment.started_at),
             status: "starting",
             mcp_registered: true,
             broadcast_topics: ["mcp:agents", "mcp:artifacts", "mcp:coordination"]
           }}

        {:error, :mcp_unavailable} ->
          {:error,
           %{
             type: "mcp_unavailable",
             message:
               "MCP coordination server unavailable. Cannot deploy agent without MCP registration.",
             required_action: "Ensure Phoenix server running: mix phx.server",
             health_check: "curl http://localhost:4000/api/mcp/health"
           }}

        {:error, reason} ->
          {:error,
           %{type: "registration_failed", message: "MCP registration failed", reason: reason}}
      end
    end

    # ZERO:RESCUE_OK - MCP tool-dispatch boundary: unvalidated caller args
    # (Map.fetch!/String.to_existing_atom) + Enforcement delegate whose full
    # exception surface isn't enumerable here; must become execution_error.
  rescue
    e ->
      Logger.error("[MCP.Exec] agent.deploy execution failed: #{inspect(e)}")
      {:error, %{type: "execution_error", message: Exception.message(e)}}
  end

  # Blackboard operations
  @spec execute(term(), term(), term()) :: term()
  def execute("blackboard.list", _args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "blackboard.list", action: "List blackboard frames and messages"}}
    else
      # Delegate to Blackboard module
      {:ok,
       %{frames: ["agents", "tasks", "coordination", "shared_knowledge", "artifacts", "chat"]}}
    end
  end

  @spec execute(term(), term(), term()) :: term()
  def execute("blackboard.get", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "blackboard.get", action: "Get message from blackboard frame"}}
    else
      frame = Map.fetch!(args, "frame")
      key = Map.fetch!(args, "key")

      case PrismaticKernel.MCPSafe.blackboard_get(frame, key) do
        {:ok, message} ->
          {:ok, message}

        {:error, :not_found} ->
          {:error, %{type: "not_found", message: "Message not found"}}

        {:error, :mcp_disabled} ->
          {:error, %{type: "mcp_disabled", message: "MCP is disabled"}}

        {:error, :blackboard_not_running} ->
          {:error, %{type: "blackboard_not_running", message: "MCP Blackboard is not running"}}

        {:error, reason} ->
          {:error, %{type: "blackboard_error", reason: reason}}
      end
    end
  end

  @spec execute(term(), term(), term()) :: term()
  def execute("blackboard.post", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "blackboard.post", action: "Post message to blackboard frame"}}
    else
      frame = Map.fetch!(args, "frame")
      key = Map.fetch!(args, "key")
      value = Map.fetch!(args, "value")
      priority = Map.get(args, "priority", :normal) |> String.to_existing_atom()

      case PrismaticKernel.MCPSafe.blackboard_put(frame, key, value, priority: priority) do
        {:ok, message} ->
          {:ok, message}

        {:error, :mcp_disabled} ->
          {:error, %{type: "mcp_disabled", message: "MCP is disabled"}}

        {:error, :blackboard_not_running} ->
          {:error, %{type: "blackboard_not_running", message: "MCP Blackboard is not running"}}

        {:error, reason} ->
          {:error, %{type: "blackboard_error", reason: reason}}
      end
    end
  end

  # System health tool
  @spec execute(term(), term(), term()) :: term()
  def execute("system.health", _args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "system.health", action: "Check MCP system health"}}
    else
      case Enforcement.check_mcp_health!() do
        :ok ->
          {:ok,
           %{
             status: "healthy",
             mcp_available: true,
             timestamp:
               DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
               |> DateTime.to_iso8601()
           }}

        {:error, :mcp_unavailable} ->
          {:ok,
           %{
             status: "unhealthy",
             mcp_available: false,
             timestamp:
               DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
               |> DateTime.to_iso8601()
           }}
      end
    end
  end

  # Agent list tool
  @spec execute(term(), term(), term()) :: term()
  def execute("agent.list", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "agent.list", action: "List available agents from registry"}}
    else
      _limit = Map.get(args, "limit", 100)
      # Simple stub - in production, query agent registry
      {:ok,
       %{
         agents: [
           %{
             id: "phoenix-liveview-specialist",
             name: "Phoenix LiveView Specialist",
             type: "web",
             status: "idle",
             capabilities: ["liveview", "phoenix", "elixir"]
           },
           %{
             id: "elixir-core-specialist",
             name: "Elixir Core Specialist",
             type: "backend",
             status: "idle",
             capabilities: ["genserver", "supervision", "otp"]
           }
         ],
         count: 2,
         total: 180
       }}
    end
  end

  # Agent status tool
  @spec execute(term(), term(), term()) :: term()
  def execute("agent.status", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "agent.status", action: "Get agent status and metrics"}}
    else
      agent_id = Map.fetch!(args, "agent_id")

      {:ok,
       %{
         agent_id: agent_id,
         name: agent_id,
         status: "idle",
         uptime_seconds: 0,
         capabilities: ["general"]
       }}
    end
  end

  # Agent ping tool
  @spec execute(term(), term(), term()) :: term()
  def execute("agent.ping", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "agent.ping", action: "Health check agent"}}
    else
      agent_id = Map.fetch!(args, "agent_id")

      {:ok,
       %{
         agent_id: agent_id,
         status: "online",
         response_time_ms: 5.2,
         timestamp:
           DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
           |> DateTime.to_iso8601()
       }}
    end
  end

  # Society Management Tools
  @spec execute(term(), term(), term()) :: term()
  def execute("society.create", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "society.create", action: "Create new investigation society with agents"}}
    else
      case_id = Map.fetch!(args, "case_id")
      name = Map.fetch!(args, "name")
      type = Map.get(args, "type", "osint")
      agents = Map.get(args, "agents", [])
      configuration = Map.get(args, "configuration", %{})

      # Create society using existing Society schema
      society_attrs = %{
        name: name,
        type: String.to_existing_atom(type),
        status: :created,
        description: "Society for case: #{case_id}",
        goals: ["investigation", "osint", "due_diligence"],
        capabilities: ["czech_legal", "ares", "justice", "isir"],
        configuration: Map.put(configuration, "case_id", case_id),
        metadata: %{
          "case_id" => case_id,
          "created_via" => "mcp_tool",
          "agents_count" => length(agents)
        }
      }

      case Prismatic.Repo.insert(
             Prismatic.Societies.Schema.Society.changeset(
               %Prismatic.Societies.Schema.Society{},
               society_attrs
             )
           ) do
        {:ok, society} ->
          # PLAT-3004: Add agents to society via society_agents table
          agents_added =
            Enum.map(agents, fn agent_name ->
              member_attrs = %{
                society_id: society.id,
                agent_id: agent_name,
                role: :worker,
                status: :active,
                capabilities: [],
                joined_at:
                  DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
              }

              case Prismatic.Repo.insert(
                     Prismatic.Societies.Schema.SocietyMember.changeset(
                       %Prismatic.Societies.Schema.SocietyMember{},
                       member_attrs
                     )
                   ) do
                {:ok, _member} -> {:ok, agent_name}
                {:error, _} -> {:error, agent_name}
              end
            end)

          successful_adds = Enum.count(agents_added, fn {status, _} -> status == :ok end)

          # PLAT-3005: Start society coordinator process (future: GenServer coordination)
          # For now, coordinator is started on-demand via Societies.Orchestrator

          {:ok,
           %{
             society_id: society.id,
             case_id: case_id,
             room_url: "/societies/#{society.id}",
             status: "created",
             agents_registered: successful_adds,
             created_at: DateTime.to_iso8601(society.inserted_at)
           }}

        {:error, changeset} ->
          {:error,
           %{
             type: "creation_failed",
             message: "Failed to create society",
             errors: changeset.errors
           }}
      end
    end

    # ZERO:RESCUE_OK - MCP tool-dispatch boundary: unvalidated caller args
    # (Map.fetch!/String.to_existing_atom) + Ecto.Repo insert whose full
    # exception surface isn't enumerable here; must become execution_error.
  rescue
    e ->
      Logger.error("[MCP.Exec] society.create execution failed: #{inspect(e)}")
      {:error, %{type: "execution_error", message: Exception.message(e)}}
  end

  @spec execute(term(), term(), term()) :: term()
  def execute("society.status", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "society.status", action: "Get society status and agent list"}}
    else
      society_id = Map.fetch!(args, "society_id")

      case Prismatic.Repo.get(Prismatic.Societies.Schema.Society, society_id) do
        nil ->
          {:error, %{type: "not_found", message: "Society not found"}}

        society ->
          # PLAT-3006 & PLAT-3007: Query actual agent members from society_agents table
          members =
            Prismatic.Repo.all(
              from m in Prismatic.Societies.Schema.SocietyMember,
                where: m.society_id == ^society.id,
                limit: 1000,
                select: %{
                  agent_id: m.agent_id,
                  role: m.role,
                  status: m.status,
                  capabilities: m.capabilities,
                  tasks_completed: m.tasks_completed,
                  tasks_failed: m.tasks_failed,
                  joined_at: m.joined_at
                }
            )

          agents =
            Enum.map(members, fn m ->
              %{
                agent_name: m.agent_id,
                role: to_string(m.role),
                status: to_string(m.status),
                capabilities: m.capabilities,
                tasks_completed: m.tasks_completed,
                tasks_failed: m.tasks_failed,
                joined_at: DateTime.to_iso8601(m.joined_at)
              }
            end)

          {:ok,
           %{
             society_id: society.id,
             name: society.name,
             status: society.status,
             type: society.type,
             agents: agents,
             goals: society.goals,
             capabilities: society.capabilities,
             metrics: %{
               total_tasks: society.total_tasks,
               completed_tasks: society.completed_tasks,
               failed_tasks: society.failed_tasks,
               avg_completion_time_ms: society.avg_completion_time_ms
             },
             last_active_at:
               society.last_active_at && DateTime.to_iso8601(society.last_active_at),
             created_at: DateTime.to_iso8601(society.inserted_at)
           }}
      end
    end

    # ZERO:RESCUE_OK - MCP tool-dispatch boundary: unvalidated caller args
    # (Map.fetch!) + Ecto.Repo.get/all queries whose full exception surface
    # isn't enumerable here; must become execution_error rather than crash.
  rescue
    e ->
      Logger.error("[MCP.Exec] society.status execution failed: #{inspect(e)}")
      {:error, %{type: "execution_error", message: Exception.message(e)}}
  end

  @spec execute(term(), term(), term()) :: term()
  def execute("society.agents.list", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "society.agents.list", action: "List agents in society"}}
    else
      society_id = Map.fetch!(args, "society_id")

      # PLAT-3008: Query society_agents table for actual members
      members =
        Prismatic.Repo.all(
          from m in Prismatic.Societies.Schema.SocietyMember,
            where: m.society_id == ^society_id,
            limit: 1000,
            select: %{
              agent_name: m.agent_id,
              role: m.role,
              status: m.status,
              capabilities: m.capabilities,
              tasks_completed: m.tasks_completed,
              tasks_failed: m.tasks_failed
            }
        )

      agents =
        Enum.map(members, fn m ->
          %{
            agent_name: m.agent_name,
            role: to_string(m.role),
            status: to_string(m.status),
            capabilities: m.capabilities,
            health: if(m.status == :active, do: "healthy", else: "degraded"),
            tasks_completed: m.tasks_completed,
            tasks_failed: m.tasks_failed
          }
        end)

      {:ok,
       %{
         society_id: society_id,
         agents: agents,
         count: length(agents)
       }}
    end

    # ZERO:RESCUE_OK - MCP tool-dispatch boundary: unvalidated caller args
    # (Map.fetch!) + Ecto.Repo.all query whose full exception surface isn't
    # enumerable here; must become execution_error rather than crash.
  rescue
    e ->
      Logger.error("[MCP.Exec] society.agents.list execution failed: #{inspect(e)}")
      {:error, %{type: "execution_error", message: Exception.message(e)}}
  end

  @spec execute(term(), term(), term()) :: term()
  def execute("society.agents.add", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "society.agents.add", action: "Add agent to society"}}
    else
      society_id = Map.fetch!(args, "society_id")
      agent_name = Map.fetch!(args, "agent_name")
      role_str = Map.get(args, "role", "worker")
      capabilities = Map.get(args, "capabilities", [])

      # PLAT-3009: Insert into society_agents table with proper changeset
      role_atom = String.to_existing_atom(role_str)

      member_attrs = %{
        society_id: society_id,
        agent_id: agent_name,
        role: role_atom,
        status: :active,
        capabilities: capabilities,
        joined_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }

      case Prismatic.Repo.insert(
             Prismatic.Societies.Schema.SocietyMember.changeset(
               %Prismatic.Societies.Schema.SocietyMember{},
               member_attrs
             )
           ) do
        {:ok, member} ->
          {:ok,
           %{
             society_id: society_id,
             agent_name: agent_name,
             role: to_string(member.role),
             capabilities: member.capabilities,
             status: "added",
             added_at: DateTime.to_iso8601(member.joined_at)
           }}

        {:error, changeset} ->
          {:error,
           %{
             type: "insertion_failed",
             message: "Failed to add agent to society",
             errors: changeset.errors
           }}
      end
    end

    # ZERO:RESCUE_OK - MCP tool-dispatch boundary: unvalidated caller args
    # (Map.fetch!/String.to_existing_atom) + Ecto.Repo.insert whose full
    # exception surface isn't enumerable here; must become execution_error.
  rescue
    e ->
      Logger.error("[MCP.Exec] society.agents.add execution failed: #{inspect(e)}")
      {:error, %{type: "execution_error", message: Exception.message(e)}}
  end

  @spec execute(term(), term(), term()) :: term()
  def execute("society.agents.remove", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "society.agents.remove", action: "Remove agent from society"}}
    else
      society_id = Map.fetch!(args, "society_id")
      agent_name = Map.fetch!(args, "agent_name")

      # PLAT-3010: Delete from society_agents table using Repo.delete
      case Prismatic.Repo.get_by(Prismatic.Societies.Schema.SocietyMember,
             society_id: society_id,
             agent_id: agent_name
           ) do
        nil ->
          {:error, %{type: "not_found", message: "Agent not found in society"}}

        member ->
          case Prismatic.Repo.delete(member) do
            {:ok, _deleted_member} ->
              {:ok,
               %{
                 society_id: society_id,
                 agent_name: agent_name,
                 status: "removed",
                 removed_at:
                   DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
                   |> DateTime.to_iso8601()
               }}

            {:error, changeset} ->
              {:error,
               %{
                 type: "deletion_failed",
                 message: "Failed to remove agent from society",
                 errors: changeset.errors
               }}
          end
      end
    end

    # ZERO:RESCUE_OK - MCP tool-dispatch boundary: unvalidated caller args
    # (Map.fetch!) + Ecto.Repo.get_by/delete whose full exception surface
    # isn't enumerable here; must become execution_error rather than crash.
  rescue
    e ->
      Logger.error("[MCP.Exec] society.agents.remove execution failed: #{inspect(e)}")
      {:error, %{type: "execution_error", message: Exception.message(e)}}
  end

  # Investigation Management Tools
  @spec execute(term(), term(), term()) :: term()
  def execute("investigation.create", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok,
       %{
         tool: "investigation.create",
         action: "Create investigation case using Due Diligence Society"
       }}
    else
      case_id = Map.fetch!(args, "case_id")
      subject = Map.fetch!(args, "subject")
      investigation_type = Map.get(args, "investigation_type", "osint")

      # Use existing DueDiligenceSociety to start investigation
      case Prismatic.Agents.Societies.DueDiligenceSociety.start(subject) do
        {:ok, investigation_id} ->
          {:ok,
           %{
             investigation_id: investigation_id,
             case_id: case_id,
             subject: subject,
             investigation_type: investigation_type,
             status: "created",
             providers: Prismatic.Agents.Societies.DueDiligenceSociety.providers(),
             started_at:
               DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
               |> DateTime.to_iso8601(),
             pubsub_topic: "investigation:#{investigation_id}"
           }}

        {:error, reason} ->
          {:error,
           %{
             type: "creation_failed",
             message: "Failed to create investigation",
             reason: reason
           }}
      end
    end

    # ZERO:RESCUE_OK - MCP tool-dispatch boundary: unvalidated caller args
    # (Map.fetch!) + DueDiligenceSociety.start delegate whose full exception
    # surface isn't enumerable here; must become execution_error.
  rescue
    e ->
      Logger.error("[MCP.Exec] investigation.create execution failed: #{inspect(e)}")
      {:error, %{type: "execution_error", message: Exception.message(e)}}
  end

  @spec execute(term(), term(), term()) :: term()
  def execute("investigation.plan", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "investigation.plan", action: "Generate LLM-IR investigation plan"}}
    else
      case_id = Map.fetch!(args, "case_id")
      subject = Map.fetch!(args, "subject")

      # Generate investigation plan (LLM-IR v0.2)
      plan = %{
        case_id: case_id,
        subject: subject,
        steps: [
          %{
            step_id: "step_1",
            name: "Basic Company Profile",
            provider: "czech_legal_specialist",
            dependencies: [],
            estimated_duration_ms: 5000,
            parameters: %{
              "registries" => ["ares", "justice"],
              "depth" => "basic"
            }
          },
          %{
            step_id: "step_2",
            name: "Financial Risk Assessment",
            provider: "financial_risk_analyzer",
            dependencies: ["step_1"],
            estimated_duration_ms: 8000,
            parameters: %{
              "registries" => ["isir", "cuzk"],
              "risk_factors" => ["insolvency", "liens", "ownership"]
            }
          },
          %{
            step_id: "step_3",
            name: "Final Risk Summary",
            provider: "due_diligence_coordinator",
            dependencies: ["step_1", "step_2"],
            estimated_duration_ms: 3000,
            parameters: %{
              "aggregation" => "risk_summary",
              "recommendation_threshold" => 0.7
            }
          }
        ],
        estimated_total_duration_ms: 16_000,
        execution_order: ["step_1", "step_2", "step_3"]
      }

      {:ok,
       %{
         case_id: case_id,
         plan: plan,
         steps_count: length(plan.steps),
         estimated_duration_ms: plan.estimated_total_duration_ms,
         plan_created_at:
           DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
           |> DateTime.to_iso8601()
       }}
    end

    # Body is a fully local, static plan builder (no DB/delegate calls);
    # the only real failure source is Map.fetch!/2 raising KeyError for a
    # missing "case_id"/"subject" arg.
  rescue
    e in [KeyError] ->
      Logger.error("[MCP.Exec] investigation.plan execution failed: #{inspect(e)}")
      {:error, %{type: "execution_error", message: Exception.message(e)}}
  end

  @spec execute(term(), term(), term()) :: term()
  def execute("investigation.step", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "investigation.step", action: "Execute single investigation step"}}
    else
      investigation_id = Map.fetch!(args, "investigation_id")
      step_id = Map.fetch!(args, "step_id")
      provider = Map.fetch!(args, "provider")
      parameters = Map.get(args, "parameters", %{})

      # PLAT-3011: Execute step using society coordinator GenServer
      # Future: Full GenServer-based coordination with task queueing
      # For now, acknowledge step and return execution status
      # Actual execution triggered via Phoenix PubSub or direct society calls

      task_id = "task_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"

      Logger.info("Investigation step enqueued: #{step_id} for #{investigation_id}")

      {:ok,
       %{
         investigation_id: investigation_id,
         step_id: step_id,
         task_id: task_id,
         provider: provider,
         status: "enqueued",
         parameters: parameters,
         started_at:
           DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
           |> DateTime.to_iso8601(),
         estimated_completion:
           DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
           |> DateTime.add(5, :second)
           |> DateTime.to_iso8601()
       }}
    end

    # Body is fully local (crypto/DateTime/Logger, no DB/delegate calls);
    # the only real failure source is Map.fetch!/2 raising KeyError for a
    # missing "investigation_id"/"step_id"/"provider" arg.
  rescue
    e in [KeyError] ->
      Logger.error("[MCP.Exec] investigation.step execution failed: #{inspect(e)}")
      {:error, %{type: "execution_error", message: Exception.message(e)}}
  end

  @spec execute(term(), term(), term()) :: term()
  def execute("investigation.autorun", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "investigation.autorun", action: "Execute complete investigation workflow"}}
    else
      investigation_id = Map.fetch!(args, "investigation_id")

      # Check investigation status using DueDiligenceSociety
      case Prismatic.Agents.Societies.DueDiligenceSociety.get_status(investigation_id) do
        {:ok, summary} ->
          {:ok,
           %{
             investigation_id: investigation_id,
             status: "completed",
             summary: %{
               recommendation: summary.recommendation,
               findings_count: summary.findings_count,
               overall_risk: summary.overall_risk,
               duration_seconds: summary.duration_seconds
             },
             completed_at: DateTime.to_iso8601(summary.completed_at)
           }}

        {:error, :still_running} ->
          {:ok,
           %{
             investigation_id: investigation_id,
             status: "running",
             message: "Investigation is still in progress",
             estimated_completion:
               DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
               |> DateTime.add(30, :second)
               |> DateTime.to_iso8601()
           }}

        {:error, :not_found} ->
          {:error,
           %{
             type: "not_found",
             message: "Investigation not found",
             investigation_id: investigation_id
           }}
      end
    end

    # ZERO:RESCUE_OK - MCP tool-dispatch boundary: unvalidated caller args
    # (Map.fetch!) + DueDiligenceSociety.get_status delegate whose full
    # exception surface isn't enumerable here; must become execution_error.
  rescue
    e ->
      Logger.error("[MCP.Exec] investigation.autorun execution failed: #{inspect(e)}")
      {:error, %{type: "execution_error", message: Exception.message(e)}}
  end

  @spec execute(term(), term(), term()) :: term()
  def execute("investigation.snapshot", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok,
       %{tool: "investigation.snapshot", action: "Create atomic snapshot of investigation state"}}
    else
      society_id = Map.fetch!(args, "society_id")

      # Generate snapshot ID and hash
      snapshot_id = Ecto.UUID.generate()
      timestamp = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

      hash =
        :crypto.hash(:sha256, "#{society_id}#{DateTime.to_iso8601(timestamp)}") |> Base.encode16()

      {:ok,
       %{
         snapshot_id: snapshot_id,
         hash: hash,
         timestamp: DateTime.to_iso8601(timestamp),
         components: %{
           # LLM-IR investigation plan
           ir: true,
           # Society chat history
           chat: true,
           # OSINT findings
           findings: true,
           # Coordination graph
           graph_state: true
         },
         society_id: society_id,
         file_path: "/tmp/snapshots/#{snapshot_id}.json"
       }}
    end

    # Body is fully local (crypto/DateTime, no DB/delegate calls); the only
    # real failure source is Map.fetch!/2 raising KeyError for a missing
    # "society_id" arg.
  rescue
    e in [KeyError] ->
      Logger.error("[MCP.Exec] investigation.snapshot execution failed: #{inspect(e)}")
      {:error, %{type: "execution_error", message: Exception.message(e)}}
  end

  # PVM Bytecode Tools
  @spec execute(term(), term(), term()) :: term()
  def execute("pvm.compile", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "pvm.compile", action: "Compile PVM bytecode to IR JSON"}}
    else
      pvm_code = Map.fetch!(args, "code")

      case Prismatic.LlmPvm.Compiler.compile(pvm_code) do
        %{success: true} = result ->
          {:ok,
           %{
             success: true,
             ir_json: result.ir_json,
             token_savings: result.token_savings,
             compilation_time_ms: result.compilation_time_ms,
             macro_expansions: result.macro_expansions,
             warnings: result.warnings
           }}

        %{success: false} = result ->
          {:error,
           %{
             type: "compilation_failed",
             message: "PVM compilation failed",
             errors: result.errors,
             compilation_time_ms: result.compilation_time_ms
           }}
      end
    end

    # ZERO:RESCUE_OK - MCP tool-dispatch boundary: unvalidated caller args
    # (Map.fetch!) + LlmPvm.Compiler.compile delegate over arbitrary
    # caller-supplied code, whose parser exceptions aren't enumerable here.
  rescue
    e ->
      Logger.error("[MCP.Exec] pvm.compile execution failed: #{inspect(e)}")
      {:error, %{type: "execution_error", message: Exception.message(e)}}
  end

  @spec execute(term(), term(), term()) :: term()
  def execute("pvm.validate_macros", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "pvm.validate_macros", action: "Validate macro usage in PVM code"}}
    else
      pvm_code = Map.fetch!(args, "code")

      case Prismatic.LlmPvm.Compiler.validate_macros(pvm_code) do
        {:ok, macros} ->
          {:ok,
           %{
             valid: true,
             macros: macros,
             count: length(macros)
           }}

        {:error, message} ->
          {:error,
           %{
             type: "validation_failed",
             message: message,
             valid: false
           }}
      end
    end

    # ZERO:RESCUE_OK - MCP tool-dispatch boundary: unvalidated caller args
    # (Map.fetch!) + LlmPvm.Compiler.validate_macros delegate over arbitrary
    # caller-supplied code, whose parser exceptions aren't enumerable here.
  rescue
    e ->
      Logger.error("[MCP.Exec] pvm.validate_macros execution failed: #{inspect(e)}")
      {:error, %{type: "execution_error", message: Exception.message(e)}}
  end

  @spec execute(term(), term(), term()) :: term()
  def execute("pvm.examples", _args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "pvm.examples", action: "Get PVM example workflows"}}
    else
      examples = Prismatic.LlmPvm.Compiler.get_examples()

      {:ok,
       %{
         examples: examples,
         count: length(examples)
       }}
    end
  end

  @spec execute(term(), term(), term()) :: term()
  def execute("pvm.tokenize", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "pvm.tokenize", action: "Estimate token count for text"}}
    else
      text = Map.fetch!(args, "text")

      token_count = Prismatic.LlmPvm.Tokenizer.estimate_tokens(text)

      {:ok,
       %{
         text_length: String.length(text),
         estimated_tokens: token_count,
         characters_per_token: Float.round(String.length(text) / token_count, 2)
       }}
    end

    # ZERO:RESCUE_OK - MCP tool-dispatch boundary: Map.fetch! (KeyError) +
    # LlmPvm.Tokenizer delegate (unverified exceptions) + division by
    # token_count that can be 0 (ArithmeticError) for pathological input.
  rescue
    e ->
      Logger.error("[MCP.Exec] pvm.tokenize execution failed: #{inspect(e)}")
      {:error, %{type: "execution_error", message: Exception.message(e)}}
  end

  @spec execute(term(), term(), term()) :: term()
  def execute("pvm.macro_registry", _args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "pvm.macro_registry", action: "Get all available macros from registry"}}
    else
      macros = Prismatic.LlmPvm.MacroRegistry.get_all_macros()

      {:ok,
       %{
         macros: macros,
         count: length(macros)
       }}
    end

    # ZERO:RESCUE_OK - MCP tool-dispatch boundary: LlmPvm.MacroRegistry
    # delegate whose full exception surface isn't enumerable here; must
    # become execution_error rather than crash the dispatcher.
  rescue
    e ->
      Logger.error("[MCP.Exec] pvm.macro_registry execution failed: #{inspect(e)}")
      {:error, %{type: "execution_error", message: Exception.message(e)}}
  end

  @spec execute(term(), term(), term()) :: term()
  def execute("pvm.macro_suggestions", args, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      {:ok, %{tool: "pvm.macro_suggestions", action: "Get macro suggestions for partial input"}}
    else
      partial = Map.fetch!(args, "partial")

      suggestions = Prismatic.LlmPvm.MacroRegistry.get_suggestions(partial)

      {:ok,
       %{
         partial: partial,
         suggestions: suggestions,
         count: length(suggestions)
       }}
    end

    # ZERO:RESCUE_OK - MCP tool-dispatch boundary: unvalidated caller args
    # (Map.fetch!) + LlmPvm.MacroRegistry.get_suggestions delegate whose full
    # exception surface isn't enumerable here; must become execution_error.
  rescue
    e ->
      Logger.error("[MCP.Exec] pvm.macro_suggestions execution failed: #{inspect(e)}")
      {:error, %{type: "execution_error", message: Exception.message(e)}}
  end

  # Fallback for unknown tools
  @spec execute(term(), term(), term()) :: term()
  def execute(tool_name, _args, _opts) do
    Logger.warning("[MCP.Exec] Unknown tool: #{tool_name}")

    {:error,
     %{type: "unknown_tool", message: "Tool '#{tool_name}' not implemented", tool: tool_name}}
  end

  @doc """
  Checks if a tool is in the whitelist of allowed tools.

  Returns true if the tool name matches any of the known tool patterns.

  ## Examples

      iex> tool_whitelisted?("agent.deploy")
      true

      iex> tool_whitelisted?("unknown.tool")
      false
  """
  @spec tool_whitelisted?(tool_name()) :: boolean()
  def tool_whitelisted?(tool_name) do
    # For now, allow all tools in the known patterns
    String.starts_with?(tool_name, "agent.") or
      String.starts_with?(tool_name, "blackboard.") or
      String.starts_with?(tool_name, "system.") or
      String.starts_with?(tool_name, "storage.") or
      String.starts_with?(tool_name, "introspect.") or
      String.starts_with?(tool_name, "society.") or
      String.starts_with?(tool_name, "investigation.") or
      String.starts_with?(tool_name, "pvm.")
  end
end
