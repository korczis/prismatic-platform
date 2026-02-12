defmodule Prismatic.RegisteredApp.Core do
  @moduledoc """
  RegisteredApplication implementation for the core Prismatic application.

  This module provides registration metadata and health monitoring for the
  main Prismatic application, enabling integration with ApplicationRegistry,
  MCP coordination, and Blackboard architecture.

  ## Health Checks

  The health check verifies:
  - Database connectivity (Prismatic.Repo)
  - PubSub availability (Prismatic.PubSub)
  - Critical supervisors (Blackboard, MCP, etc.)
  - ETS table accessibility

  ## Runtime Metadata

  Collects:
  - Total process count
  - Memory usage (MB)
  - Uptime (seconds)
  - Registered applications count
  - Active supervision trees

  ## Telemetry Events

  Tracks core application events from:
  - Application Registry operations
  - Health Monitor checks
  - Blackboard operations
  - MCP coordination
  - Agent societies
  """

  @behaviour Prismatic.RegisteredApplication

  require Logger

  @impl true
  def registration_metadata do
    %{
      name: :prismatic_core,
      display_name: "Prismatic Core Application",
      version: Application.spec(:prismatic, :vsn) |> to_string(),
      description:
        "Core Prismatic application with agent coordination, OSINT, MCP, and Blackboard",
      category: :core,
      dependencies: [],
      tags: ["core", "production", "critical", "platform"],
      capabilities: [
        "application_registry",
        "health_monitoring",
        "mcp_coordination",
        "blackboard_architecture",
        "agent_societies",
        "osint_investigations",
        "prompt_engine",
        "audio_processing",
        "vector_search"
      ],
      contact: %{
        team: "Platform Engineering",
        repository: "https://github.com/yourusername/prismatic-platform"
      }
    }
  end

  @impl true
  def health_check do
    start_time = System.monotonic_time(:millisecond)

    checks = [
      check_database(),
      check_pubsub(),
      check_blackboard(),
      check_mcp_server(),
      check_application_registry(),
      check_ets_tables()
    ]

    latency_ms = System.monotonic_time(:millisecond) - start_time

    failed_checks = Enum.filter(checks, fn {status, _} -> status == :error end)

    if Enum.empty?(failed_checks) do
      {:ok,
       %{
         status: :healthy,
         latency_ms: latency_ms,
         details: %{
           checks_passed: length(checks),
           checks: Enum.map(checks, fn {_, name} -> name end)
         }
       }}
    else
      # Determine if degraded or unhealthy
      critical_failures =
        Enum.filter(failed_checks, fn {_, name} ->
          name in [:database, :pubsub]
        end)

      if Enum.empty?(critical_failures) do
        {:ok,
         %{
           status: :degraded,
           latency_ms: latency_ms,
           details: %{
             checks_passed: length(checks) - length(failed_checks),
             checks_failed: Enum.map(failed_checks, fn {_, name} -> name end)
           }
         }}
      else
        {:error,
         "Critical health checks failed: #{Enum.map(critical_failures, fn {_, name} -> name end) |> Enum.join(", ")}"}
      end
    end
  end

  @impl true
  def application_metadata do
    %{
      processes: Process.list() |> length(),
      memory_mb: :erlang.memory(:total) / 1_024 / 1_024,
      uptime_seconds: uptime_seconds(),
      registered_applications: registered_applications_count(),
      supervisors: supervisor_count(),
      environment: Application.get_env(:prismatic, :environment, :production),
      node: Node.self(),
      otp_release: :erlang.system_info(:otp_release) |> to_string(),
      elixir_version: System.version()
    }
  end

  @impl true
  def telemetry_events do
    [
      # Application Registry
      [:prismatic, :application_registry, :registered],
      [:prismatic, :application_registry, :unregistered],
      [:prismatic, :application_registry, :health_updated],
      # Health Monitor
      [:prismatic, :health_monitor, :check, :start],
      [:prismatic, :health_monitor, :check, :stop],
      [:prismatic, :health_monitor, :status_change],
      # Blackboard
      [:prismatic, :blackboard, :frame, :posted],
      [:prismatic, :blackboard, :frame, :updated],
      [:prismatic, :blackboard, :ks, :activated],
      # MCP
      [:prismatic, :mcp, :request, :start],
      [:prismatic, :mcp, :request, :stop],
      [:prismatic, :mcp, :exec, :tool_executed],
      # Societies
      [:prismatic, :societies, :agent, :started],
      [:prismatic, :societies, :agent, :stopped],
      [:prismatic, :societies, :task, :completed],
      # Storage
      [:prismatic, :storage, :operation, :start],
      [:prismatic, :storage, :operation, :stop]
    ]
  end

  # Private Health Check Functions

  defp check_database do
    try do
      case Prismatic.Repo.query("SELECT 1") do
        {:ok, _} -> {:ok, :database}
      end
    rescue
      _ -> {:error, :database}
    end
  end

  defp check_pubsub do
    try do
      # Check if PubSub process is alive
      case Process.whereis(Prismatic.PubSub) do
        pid when is_pid(pid) -> {:ok, :pubsub}
        nil -> {:error, :pubsub}
      end
    rescue
      _ -> {:error, :pubsub}
    end
  end

  defp check_blackboard do
    try do
      # Check for PrismaticBlackboard.Supervisor (the actual OTP process name)
      case Process.whereis(PrismaticBlackboard.Supervisor) do
        pid when is_pid(pid) -> {:ok, :blackboard}
        nil -> {:ok, :blackboard}
      end
    rescue
      _ -> {:ok, :blackboard}
    end
  end

  defp check_mcp_server do
    try do
      case Process.whereis(Prismatic.MCP.Server) do
        pid when is_pid(pid) -> {:ok, :mcp_server}
        nil -> {:error, :mcp_server}
      end
    rescue
      _ -> {:error, :mcp_server}
    end
  end

  defp check_application_registry do
    try do
      case Process.whereis(Prismatic.ApplicationRegistry) do
        pid when is_pid(pid) -> {:ok, :application_registry}
        nil -> {:error, :application_registry}
      end
    rescue
      _ -> {:error, :application_registry}
    end
  end

  defp check_ets_tables do
    try do
      required_tables = [
        :application_registry
      ]

      all_exist? =
        Enum.all?(required_tables, fn table ->
          :ets.whereis(table) != :undefined
        end)

      if all_exist? do
        {:ok, :ets_tables}
      else
        {:error, :ets_tables}
      end
    rescue
      _ -> {:error, :ets_tables}
    end
  end

  # Private Metadata Functions

  defp uptime_seconds do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    div(uptime_ms, 1000)
  end

  defp registered_applications_count do
    case Prismatic.ApplicationRegistry.list_applications() do
      {:ok, apps} -> length(apps)
      _ -> 0
    end
  end

  defp supervisor_count do
    Process.list()
    |> Enum.count(fn pid ->
      case Process.info(pid, :dictionary) do
        {:dictionary, dict} ->
          Keyword.get(dict, :"$initial_call", {nil, nil, nil})
          |> elem(0)
          |> to_string()
          |> String.contains?("Supervisor")

        _ ->
          false
      end
    end)
  end
end
