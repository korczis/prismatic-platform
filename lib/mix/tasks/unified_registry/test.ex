defmodule Mix.Tasks.UnifiedRegistry.Test do
  @moduledoc """
  Test and validate unified registry vs hardcoded claims.

  Compares live registry counts with hardcoded values in documentation.
  """

  use Mix.Task

  @shortdoc "Test unified registry and compare with hardcoded claims"

  def run(_args) do
    Mix.Task.run("app.start")

    Mix.shell().info("🚀 Testing Unified Registry vs Hardcoded Claims...")
    Mix.shell().info("")

    # Test file system counts (ground truth)
    test_filesystem_counts()

    # Test registry if available
    test_registry_counts()

    # Compare with documented claims
    compare_with_documented_claims()

    Mix.shell().info("")
    Mix.shell().info("✅ Unified Registry validation complete!")
  end

  defp test_filesystem_counts do
    Mix.shell().info("📊 File System Ground Truth:")

    # Count .aiad agent files
    aiad_agents = Path.wildcard(".aiad/agents/*.agent.md") |> length()
    Mix.shell().info("  AIAD Agents: #{aiad_agents} (.aiad/agents/*.agent.md)")

    # Count .aiad command files
    aiad_commands = Path.wildcard(".aiad/commands/*.cmd.md") |> length()
    Mix.shell().info("  AIAD Commands: #{aiad_commands} (.aiad/commands/*.cmd.md)")

    # Count .claude agent files (including symlinks)
    claude_agents = Path.wildcard(".claude/agents/*.md") |> length()
    Mix.shell().info("  Claude Agents: #{claude_agents} (.claude/agents/*.md)")

    # Count .claude command files
    claude_commands = Path.wildcard(".claude/commands/*.md") |> length()
    Mix.shell().info("  Claude Commands: #{claude_commands} (.claude/commands/*.md)")

    Mix.shell().info("")
  end

  defp test_registry_counts do
    Mix.shell().info("📊 Registry Dynamic Counts:")

    case Process.whereis(Prismatic.UnifiedRegistry) do
      pid when is_pid(pid) ->
        agent_count = Prismatic.UnifiedRegistry.get_agent_count()
        command_count = Prismatic.UnifiedRegistry.get_command_count()

        Mix.shell().info("  Registry Agents: #{agent_count}")
        Mix.shell().info("  Registry Commands: #{command_count}")

        # Get domain breakdown
        domains = Prismatic.UnifiedRegistry.get_dynamic_statistics()["agents_by_domain"]
        Mix.shell().info("  Agent Domains: #{inspect(domains)}")

      nil ->
        Mix.shell().info("  ⚠️  Unified Registry not running - starting it...")
        Prismatic.UnifiedRegistry.start_link()
        Process.sleep(1000)  # Wait for load_content
        test_registry_counts()
    end

    Mix.shell().info("")
  end

  defp compare_with_documented_claims do
    Mix.shell().info("📊 Documented Claims vs Reality:")

    # Read CLAUDE.md for hardcoded claims
    claude_md = File.read!("CLAUDE.md")

    # Extract claimed numbers
    agent_claims = extract_agent_claims(claude_md)
    command_claims = extract_command_claims(claude_md)

    Mix.shell().info("  Claimed in CLAUDE.md:")
    Enum.each(agent_claims, fn claim ->
      Mix.shell().info("    #{claim}")
    end)

    Enum.each(command_claims, fn claim ->
      Mix.shell().info("    #{claim}")
    end)

    # Get actual counts
    actual_agents = Path.wildcard(".aiad/agents/*.agent.md") |> length()
    actual_commands = Path.wildcard(".aiad/commands/*.cmd.md") |> length()

    Mix.shell().info("")
    Mix.shell().info("  ✅ DYNAMIC ACCURACY CHECK:")
    Mix.shell().info("    File System Agents: #{actual_agents}")
    Mix.shell().info("    File System Commands: #{actual_commands}")

    # Check if registry is available for comparison
    case Process.whereis(Prismatic.UnifiedRegistry) do
      pid when is_pid(pid) ->
        registry_agents = Prismatic.UnifiedRegistry.get_agent_count()
        registry_commands = Prismatic.UnifiedRegistry.get_command_count()

        Mix.shell().info("    Registry Agents: #{registry_agents}")
        Mix.shell().info("    Registry Commands: #{registry_commands}")

        if registry_agents == actual_agents do
          Mix.shell().info("    ✅ Registry matches filesystem for agents")
        else
          Mix.shell().info("    ❌ Registry agent count mismatch!")
        end

        if registry_commands == actual_commands do
          Mix.shell().info("    ✅ Registry matches filesystem for commands")
        else
          Mix.shell().info("    ❌ Registry command count mismatch!")
        end

      nil ->
        Mix.shell().info("    ⚠️  Registry not available for comparison")
    end
  end

  defp extract_agent_claims(content) do
    Regex.scan(~r/(\d+,?\d*)\s+(?:AIAD\s+)?agents?/i, content)
    |> Enum.map(fn [full_match, number] ->
      "#{String.replace(number, ",", "")} agents (#{full_match})"
    end)
    |> Enum.uniq()
  end

  defp extract_command_claims(content) do
    Regex.scan(~r/(\d+,?\d*)\s+(?:AIAD\s+)?commands?/i, content)
    |> Enum.map(fn [full_match, number] ->
      "#{String.replace(number, ",", "")} commands (#{full_match})"
    end)
    |> Enum.uniq()
  end
end
