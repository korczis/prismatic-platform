defmodule Mix.Tasks.Health.Check.AgentChecker do
  @moduledoc """
  Agent system health checker for the doctor task.

  Validates the 370-agent ecosystem:
  - Agent supervisor health
  - Registry functionality
  - Coordination systems
  - AIAD compliance
  """

  def check_all(opts) do
    [
      check_supervisor(opts),
      check_registry(opts),
      check_coordination(opts),
      check_aiad_compliance(opts)
    ]
    |> List.flatten()
  end

  def check_supervisor(_opts) do
    try do
      case Supervisor.which_children(Prismatic.Agents.Supervisor) do
        [] ->
          %{
            name: "Agent Supervisor",
            status: :warning,
            message: "No agent children found (may not be started)"
          }

        children ->
          running = Enum.count(children, fn {_, pid, _, _} -> is_pid(pid) end)
          total = length(children)

          status = if running == total, do: :ok, else: :warning

          %{
            name: "Agent Supervisor",
            status: status,
            message: "#{running}/#{total} agent processes running"
          }
      end
    rescue
      error ->
        %{
          name: "Agent Supervisor",
          status: :critical,
          message: "Agent supervisor check failed",
          details: inspect(error)
        }
    end
  end

  def check_registry(_opts) do
    try do
      # Check AIAD agent registry
      aiad_path = ".aiad/agents/"

      if File.dir?(aiad_path) do
        agent_files = Path.wildcard("#{aiad_path}*.agent.md")
        agent_count = length(agent_files)

        status = cond do
          agent_count >= 300 -> :ok
          agent_count >= 100 -> :warning
          true -> :error
        end

        %{
          name: "Agent Registry",
          status: status,
          message: "#{agent_count} agents registered in AIAD"
        }
      else
        %{
          name: "Agent Registry",
          status: :error,
          message: "AIAD agent directory not found"
        }
      end
    rescue
      error ->
        %{
          name: "Agent Registry",
          status: :critical,
          message: "Agent registry check failed",
          details: inspect(error)
        }
    end
  end

  def check_coordination(_opts) do
    try do
      # Check PubSub for agent coordination
      case Process.whereis(Prismatic.PubSub) do
        nil ->
          %{
            name: "Agent Coordination",
            status: :critical,
            message: "PubSub not running (required for agent coordination)"
          }

        pid when is_pid(pid) ->
          # Test coordination by sending a test message
          Phoenix.PubSub.broadcast(Prismatic.PubSub, "health_check", {:test_coordination})

          %{
            name: "Agent Coordination",
            status: :ok,
            message: "PubSub coordination system healthy"
          }
      end
    rescue
      error ->
        %{
          name: "Agent Coordination",
          status: :critical,
          message: "Coordination system check failed",
          details: inspect(error)
        }
    end
  end

  def check_aiad_compliance(_opts) do
    checks = [
      check_aiad_indexer(),
      check_command_registry(),
      check_agent_specifications()
    ]

    checks
  end

  defp check_aiad_indexer do
    try do
      indexer_path = ".aiad/bin/aiad"

      if File.exists?(indexer_path) and File.stat!(indexer_path).mode |> File.Stat.mode_to_string() |> String.contains?("x") do
        %{
          name: "AIAD Indexer",
          status: :ok,
          message: "AIAD indexer executable found"
        }
      else
        %{
          name: "AIAD Indexer",
          status: :warning,
          message: "AIAD indexer not found or not executable"
        }
      end
    rescue
      error ->
        %{
          name: "AIAD Indexer",
          status: :error,
          message: "AIAD indexer check failed",
          details: inspect(error)
        }
    end
  end

  defp check_command_registry do
    try do
      command_path = ".aiad/commands/"

      if File.dir?(command_path) do
        command_files = Path.wildcard("#{command_path}*.cmd.md")
        command_count = length(command_files)

        status = cond do
          command_count >= 150 -> :ok
          command_count >= 50 -> :warning
          true -> :error
        end

        %{
          name: "Command Registry",
          status: status,
          message: "#{command_count} commands registered"
        }
      else
        %{
          name: "Command Registry",
          status: :error,
          message: "AIAD command directory not found"
        }
      end
    rescue
      error ->
        %{
          name: "Command Registry",
          status: :error,
          message: "Command registry check failed",
          details: inspect(error)
        }
    end
  end

  defp check_agent_specifications do
    try do
      # Sample a few agent files for specification compliance
      agent_files = Path.wildcard(".aiad/agents/*.agent.md") |> Enum.take(5)

      compliance_checks =
        Enum.map(agent_files, fn file ->
          content = File.read!(file)
          filename = Path.basename(file, ".agent.md")

          has_spec_block = String.contains?(content, "agent-spec:")
          has_capabilities = String.contains?(content, "capabilities:")
          has_authority = String.contains?(content, "authority:")

          compliant = has_spec_block and has_capabilities and has_authority

          status = if compliant, do: :ok, else: :warning

          %{
            name: "Agent Spec: #{filename}",
            status: status,
            message: if(compliant, do: "AIAD compliant", else: "Missing specification elements")
          }
        end)

      if Enum.empty?(compliance_checks) do
        [
          %{
            name: "Agent Specifications",
            status: :warning,
            message: "No agent files found for compliance check"
          }
        ]
      else
        compliance_checks
      end
    rescue
      error ->
        [
          %{
            name: "Agent Specifications",
            status: :error,
            message: "Specification compliance check failed",
            details: inspect(error)
          }
        ]
    end
  end
end
