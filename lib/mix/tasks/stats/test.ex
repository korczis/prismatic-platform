defmodule Mix.Tasks.Stats.Test do
  @moduledoc """
  Test the dynamic statistics system.

  Quick validation that the statistics engine is working correctly.
  """

  use Mix.Task

  @shortdoc "Test dynamic statistics system"

  def run(_args) do
    Mix.Task.run("app.start")

    # Test basic statistics gathering
    Mix.shell().info("🚀 Testing Dynamic Statistics Engine...")
    Mix.shell().info("")

    # Test agent counting
    test_agent_counting()

    # Test code metrics
    test_code_metrics()

    # Test command counting
    test_command_counting()

    # Test formatted output
    test_formatted_output()

    Mix.shell().info("")
    Mix.shell().info("✅ Dynamic Statistics Engine test complete!")
  end

  defp test_agent_counting do
    Mix.shell().info("📊 Testing Agent Counting...")

    agent_provider = PrismaticStats.Providers.AgentProvider
    stats = agent_provider.get_statistics()

    Mix.shell().info("  Total AIAD Agents: #{stats["aiad_agents_total"]}")
    Mix.shell().info("  Agents by Domain: #{inspect(stats["aiad_agents_by_domain"])}")
    Mix.shell().info("  Color Team Agents: #{stats["color_team_agents"]}")
    Mix.shell().info("")
  end

  defp test_code_metrics do
    Mix.shell().info("📊 Testing Code Metrics...")

    code_provider = PrismaticStats.Providers.CodeMetricsProvider
    stats = code_provider.get_statistics()

    Mix.shell().info("  Total LOC: #{stats["total_loc"]}")
    Mix.shell().info("  Apps Count: #{stats["apps_count"]}")
    Mix.shell().info("  Prismatic Apps: #{stats["prismatic_apps_count"]}")
    Mix.shell().info("  Mix Tasks: #{stats["mix_tasks_count"]}")
    Mix.shell().info("  Compilation Warnings: #{stats["compilation_warnings"]}")
    Mix.shell().info("")
  end

  defp test_command_counting do
    Mix.shell().info("📊 Testing Command Counting...")

    command_provider = PrismaticStats.Providers.CommandProvider
    stats = command_provider.get_statistics()

    Mix.shell().info("  AIAD Commands: #{stats["aiad_commands_total"]}")
    Mix.shell().info("  Mix Tasks: #{stats["mix_tasks_count"]}")
    Mix.shell().info("  Total Commands: #{stats["total_commands"]}")
    Mix.shell().info("")
  end

  defp test_formatted_output do
    Mix.shell().info("📊 Testing Formatted Output...")

    # This would normally come from the registry, but test providers directly
    all_stats = %{
      "agents" => PrismaticStats.Providers.AgentProvider.get_statistics(),
      "code" => PrismaticStats.Providers.CodeMetricsProvider.get_statistics(),
      "commands" => PrismaticStats.Providers.CommandProvider.get_statistics()
    }

    formatted = format_for_claude_md(all_stats)
    Mix.shell().info("  Formatted for CLAUDE.md:")
    Mix.shell().info("  #{formatted}")
    Mix.shell().info("")
  end

  defp format_for_claude_md(stats) do
    agent_count = stats["agents"]["aiad_agents_total"] || 0
    command_count = stats["commands"]["aiad_commands_total"] || 0
    mix_count = stats["commands"]["mix_tasks_count"] || 0
    app_count = stats["code"]["apps_count"] || 0
    loc_count = stats["code"]["total_loc"] || 0
    warnings = stats["code"]["compilation_warnings"] || 0

    "#{agent_count} AIAD agents | #{command_count} AIAD commands | #{mix_count} mix tasks | #{app_count} apps | #{format_loc(loc_count)} LOC | **#{warnings} COMPILATION WARNINGS**"
  end

  defp format_loc(count) when is_integer(count) do
    cond do
      count >= 1_000_000 -> "#{Float.round(count / 1_000_000, 1)}M"
      count >= 1_000 -> "#{Float.round(count / 1_000, 0)}K"
      true -> to_string(count)
    end
  end
end
