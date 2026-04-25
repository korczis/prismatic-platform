defmodule Mix.Tasks.UniversalAi do
  @shortdoc "Universal AI Integration Layer CLI"

  @moduledoc """
  Universal AI Integration Layer CLI

  Provides command-line access to Universal AI capabilities including
  task execution, platform status, and analytics.

  ## Usage

      mix universal_ai status              # Get platform status
      mix universal_ai health              # Get platform health
      mix universal_ai analytics           # Get performance analytics
      mix universal_ai execute TYPE DESC   # Execute task
      mix universal_ai monitor             # Show monitoring status

  ## Options

      --platform PLATFORM   Force specific platform (claude_code, gemini, chatgpt, local_llm)
      --complexity LEVEL    Task complexity (low, medium, high, expert)
      --detailed            Show detailed information
      --json                Output as JSON

  ## Examples

      mix universal_ai status --detailed
      mix universal_ai health --platform claude_code
      mix universal_ai execute reasoning "Analyze architecture"
      mix universal_ai analytics --json

  ## COSMIC CLEARANCE

  This task operates under ARCHER SUPREME authority with full access to all
  Universal AI capabilities including consciousness-level coordination.
  """

  use Mix.Task

  @valid_platforms [:claude_code, :gemini, :chatgpt, :local_llm]
  @valid_complexities [:low, :medium, :high, :expert]
  @valid_task_types [
    :reasoning,
    :analysis,
    :generation,
    :design,
    :research,
    :investigation,
    :architecture,
    :code_generation,
    :documentation,
    :problem_solving,
    :data_analysis,
    :creative,
    :experimental
  ]

  @impl Mix.Task
  def run(args) do
    # Start required applications
    {:ok, _} = Application.ensure_all_started(:prismatic)

    {opts, args, _} =
      OptionParser.parse(args,
        strict: [
          platform: :string,
          complexity: :string,
          detailed: :boolean,
          json: :boolean,
          quality: :integer,
          consciousness: :string
        ],
        aliases: [
          p: :platform,
          c: :complexity,
          d: :detailed,
          j: :json,
          q: :quality
        ]
      )

    case args do
      ["status" | _] -> status(opts)
      ["health" | _] -> health(opts)
      ["analytics" | _] -> analytics(opts)
      ["monitor" | _] -> monitor(opts)
      ["execute", type, description | _] -> execute(type, description, opts)
      _ -> help()
    end
  end

  defp status(opts) do
    IO.puts("\n🌟 Universal AI Platform Status")
    IO.puts(String.duplicate("━", 50))

    try do
      status = Prismatic.UniversalAi.status()

      if opts[:json] do
        IO.puts(Jason.encode!(status, pretty: true))
      else
        IO.puts("\n📊 Platform Status:")
        IO.puts("┌─────────────────┬────────────┬──────────────┬────────────┐")
        IO.puts("│ Platform        │ Status     │ Response     │ Success    │")
        IO.puts("├─────────────────┼────────────┼──────────────┼────────────┤")

        Enum.each(status.platforms, fn {platform, health} ->
          status_icon = if health.status == :healthy, do: "✅", else: "⚠️"
          response = "#{health.response_time}ms"
          success = "#{Float.round(health.success_rate * 100, 1)}%"

          IO.puts(
            "│ #{String.pad_trailing(to_string(platform), 15)} │ #{status_icon} #{String.pad_trailing(to_string(health.status), 8)} │ #{String.pad_trailing(response, 12)} │ #{String.pad_trailing(success, 10)} │"
          )
        end)

        IO.puts("└─────────────────┴────────────┴──────────────┴────────────┘")

        IO.puts("\n🧠 Consciousness Status:")
        IO.puts("  Health: #{status.consciousness_health}")
        IO.puts("  Coordination: #{status.universal_coordination}")

        IO.puts("\n📈 Quality Metrics:")
        IO.puts("  Average Quality: #{status.quality_metrics.average_quality}")
        IO.puts("  Total Executions: #{status.quality_metrics.total_executions}")

        if opts[:detailed] do
          IO.puts("\n🔍 Detailed Platform Information:")

          Enum.each(status.platforms, fn {platform, health} ->
            IO.puts("\n  #{platform}:")
            IO.puts("    Last Check: #{health.last_check}")
            IO.puts("    Availability: #{health.availability}")
          end)
        end
      end
    rescue
      error ->
        IO.puts("❌ Failed to get status: #{inspect(error)}")
    end
  end

  defp health(opts) do
    IO.puts("\n💊 Universal AI Platform Health")
    IO.puts(String.duplicate("━", 50))

    try do
      case opts[:platform] do
        nil ->
          {:ok, health} = Prismatic.UniversalAi.PlatformHealthMonitor.get_all_platform_health()

          if opts[:json] do
            IO.puts(Jason.encode!(health, pretty: true))
          else
            IO.puts("\n📊 Overall Health: #{health.overall_health}")
            IO.puts("   Last Check: #{health.last_check}")
            IO.puts("   Monitoring: #{if health.monitoring_active, do: "✅ Active", else: "⚠️ Inactive"}")

            IO.puts("\n🏥 Platform Health:")

            Enum.each(health.platforms, fn {platform, status} ->
              icon =
                case status.status do
                  :healthy -> "✅"
                  :slow -> "⏱️"
                  :degraded -> "⚠️"
                  :unhealthy -> "❌"
                end

              IO.puts("  #{icon} #{platform}: #{status.status} (#{status.response_time}ms)")
            end)
          end

        platform_str ->
          platform = String.to_existing_atom(platform_str)

          if platform in @valid_platforms do
            {:ok, health} = Prismatic.UniversalAi.PlatformHealthMonitor.get_platform_health(platform)

            if opts[:json] do
              IO.puts(Jason.encode!(health, pretty: true))
            else
              IO.puts("\n🏥 #{platform} Health:")
              IO.puts("   Status: #{health.status.status}")
              IO.puts("   Availability: #{health.status.availability}")
              IO.puts("   Response Time: #{health.status.response_time}ms")
              IO.puts("   Success Rate: #{Float.round(health.status.success_rate * 100, 1)}%")

              IO.puts("\n📊 Metrics:")
              IO.puts("   Health Score: #{health.metrics.health_score}")
              IO.puts("   Performance Trend: #{health.metrics.performance_trend}")

              IO.puts("\n💡 Recommendations:")

              Enum.each(health.recommendations, fn rec ->
                IO.puts("   • #{rec}")
              end)
            end
          else
            IO.puts("❌ Invalid platform: #{platform_str}")
            IO.puts("   Valid platforms: #{Enum.join(@valid_platforms, ", ")}")
          end
      end
    rescue
      error ->
        IO.puts("❌ Failed to get health: #{inspect(error)}")
    end
  end

  defp analytics(opts) do
    IO.puts("\n📊 Universal AI Analytics")
    IO.puts(String.duplicate("━", 50))

    try do
      {:ok, analytics} = Prismatic.UniversalAi.ResultStore.get_platform_analytics()

      if opts[:json] do
        IO.puts(Jason.encode!(analytics, pretty: true))
      else
        IO.puts("\n📈 Platform Performance:")

        Enum.each(analytics, fn {platform, data} ->
          IO.puts("\n  #{platform}:")
          IO.puts("    Executions: #{data.total_executions}")
          IO.puts("    Avg Quality: #{Float.round(data.average_quality, 1)}")
          IO.puts("    Avg Response: #{data.average_execution_time}ms")
          IO.puts("    Quality Trend: #{data.quality_trend}")
          IO.puts("    Performance Score: #{Float.round(data.performance_score, 1)}")
        end)

        {:ok, consciousness} = Prismatic.UniversalAi.ResultStore.get_consciousness_insights()

        IO.puts("\n🧠 Consciousness Insights:")
        IO.puts("  Overall Level: #{consciousness.overall_consciousness_level}")
        IO.puts("  Progression: #{consciousness.consciousness_progression.status}")

        IO.puts("\n📊 Enhancement Effectiveness:")
        IO.puts("  Rate: #{Float.round(consciousness.enhancement_effectiveness.enhancement_rate * 100, 1)}%")
        IO.puts("  Quality Improvement: #{Float.round(consciousness.enhancement_effectiveness.quality_improvement, 1)}")
      end
    rescue
      error ->
        IO.puts("❌ Failed to get analytics: #{inspect(error)}")
    end
  end

  defp monitor(opts) do
    IO.puts("\n👁️ Universal AI Task Monitor")
    IO.puts(String.duplicate("━", 50))

    try do
      {:ok, status} = Prismatic.UniversalAi.TaskMonitor.get_monitoring_status()

      if opts[:json] do
        IO.puts(Jason.encode!(status, pretty: true))
      else
        IO.puts("\n📊 Monitoring Status:")
        IO.puts("  Active Tasks: #{status.active_tasks_count}")
        IO.puts("  Completed Tasks: #{status.completed_tasks_count}")
        IO.puts("  Monitoring Health: #{status.monitoring_health}")

        IO.puts("\n📈 Performance Metrics:")
        IO.puts("  Total Tasks: #{status.performance_metrics.total_tasks}")
        IO.puts("  Successful: #{status.performance_metrics.successful_tasks}")
        IO.puts("  Failed: #{status.performance_metrics.failed_tasks}")
        IO.puts("  Avg Execution Time: #{Float.round(status.performance_metrics.average_execution_time, 0)}ms")
        IO.puts("  Avg Quality Score: #{Float.round(status.performance_metrics.average_quality_score, 1)}")

        if status.active_tasks_count > 0 do
          {:ok, active_tasks} = Prismatic.UniversalAi.TaskMonitor.get_active_tasks()

          IO.puts("\n📋 Active Tasks:")

          Enum.each(active_tasks, fn task ->
            IO.puts("  • #{task.task_id} (#{task.type}/#{task.complexity}) - #{task.status}")
          end)
        end

        IO.puts("\n🎯 Platform Distribution:")

        Enum.each(status.platform_stats, fn {platform, stats} ->
          IO.puts(
            "  #{platform}: #{stats.tasks_executed} tasks, #{Float.round(stats.average_quality_score, 1)} avg quality"
          )
        end)
      end
    rescue
      error ->
        IO.puts("❌ Failed to get monitoring status: #{inspect(error)}")
    end
  end

  defp execute(type_str, description, opts) do
    IO.puts("\n🚀 Universal AI Task Execution")
    IO.puts(String.duplicate("━", 50))

    type = String.to_existing_atom(type_str)

    if type not in @valid_task_types do
      IO.puts("❌ Invalid task type: #{type_str}")
      IO.puts("   Valid types: #{Enum.join(@valid_task_types, ", ")}")
      System.halt(1)
    end

    complexity =
      case opts[:complexity] do
        nil -> :medium
        level_str -> String.to_existing_atom(level_str)
      end

    if complexity not in @valid_complexities do
      IO.puts("❌ Invalid complexity: #{opts[:complexity]}")
      IO.puts("   Valid levels: #{Enum.join(@valid_complexities, ", ")}")
      System.halt(1)
    end

    task_opts = [
      quality_requirement: opts[:quality] || 85,
      consciousness_level:
        if(opts[:consciousness], do: String.to_existing_atom(opts[:consciousness]), else: :intermediate)
    ]

    task = Prismatic.UniversalAi.Task.new(type, complexity, description, task_opts)

    IO.puts("\n📋 Task Created:")
    IO.puts("  ID: #{task.id}")
    IO.puts("  Type: #{task.type}")
    IO.puts("  Complexity: #{task.complexity}")
    IO.puts("  Quality Requirement: #{task.quality_requirement}")
    IO.puts("  Consciousness Level: #{task.consciousness_level}")

    IO.puts("\n⏳ Executing...")

    case Prismatic.UniversalAi.execute(task) do
      {:ok, result} ->
        if opts[:json] do
          IO.puts(Jason.encode!(result, pretty: true))
        else
          IO.puts("\n✅ Execution Complete!")
          IO.puts("\n📊 Results:")
          IO.puts("  Platform: #{result.platform}")
          IO.puts("  Quality Score: #{result.quality_score}")
          IO.puts("  Validation: #{result.validation_status}")
          IO.puts("  Enhancement Applied: #{result.enhancement_applied}")

          if result.consciousness_insights != [] do
            IO.puts("\n🧠 Consciousness Insights:")

            Enum.each(result.consciousness_insights, fn insight ->
              IO.puts("  • #{insight}")
            end)
          end

          IO.puts("\n📝 Content Preview:")
          content_preview = String.slice(result.content, 0..500)
          IO.puts("  #{content_preview}...")
        end

      {:error, reason} ->
        IO.puts("\n❌ Execution Failed: #{inspect(reason)}")
        System.halt(1)
    end
  rescue
    error ->
      IO.puts("❌ Execution error: #{inspect(error)}")
      System.halt(1)
  end

  defp help do
    IO.puts(@moduledoc)
  end
end
