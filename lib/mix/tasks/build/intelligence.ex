defmodule Mix.Tasks.Build.Intelligence do
  @moduledoc """
  Build Intelligence - Intelligent Build System Management

  Provides advanced build optimization, cache management, and performance analytics
  based on crisis-informed build intelligence and dependency analysis.

  ## Usage

      # Analyze current build requirements
      mix build.intelligence analyze

      # Execute selective compilation
      mix build.intelligence compile [--strategy STRATEGY]

      # Optimize build cache
      mix build.intelligence cache [--cleanup] [--analyze]

      # Get comprehensive build metrics
      mix build.intelligence status [--verbose]

      # Execute emergency rebuild
      mix build.intelligence emergency [--force]

      # Performance analytics and recommendations
      mix build.intelligence performance [--recommendations]

      # Dependency analysis and optimization
      mix build.intelligence dependencies [--graph] [--order]

  ## Strategies

  - `incremental` - Only compile changed files (default)
  - `selective` - Compile changed apps and their dependents
  - `full` - Full compilation of all applications
  - `emergency` - Emergency rebuild with cache bust

  ## Options

  - `--strategy STRATEGY` - Override build strategy
  - `--cleanup` - Perform cache cleanup
  - `--analyze` - Detailed cache analysis
  - `--verbose` - Verbose output
  - `--force` - Force operation without confirmation
  - `--recommendations` - Include optimization recommendations
  - `--graph` - Display dependency graph
  - `--order` - Show compilation order

  ## Examples

      # Quick selective compilation
      mix build.intelligence compile --strategy selective

      # Cache optimization with cleanup
      mix build.intelligence cache --cleanup --analyze

      # Emergency rebuild (interactive)
      mix build.intelligence emergency

      # Performance analysis with recommendations
      mix build.intelligence performance --recommendations --verbose

      # Dependency graph analysis
      mix build.intelligence dependencies --graph --order

  """

  use Mix.Task

  alias Prismatic.Safety.BuildIntelligence

  @shortdoc "Intelligent build system management and optimization"

  @switches [
    strategy: :string,
    cleanup: :boolean,
    analyze: :boolean,
    verbose: :boolean,
    force: :boolean,
    recommendations: :boolean,
    graph: :boolean,
    order: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, parsed_args, _} = OptionParser.parse(args, switches: @switches)

    case parsed_args do
      [] ->
        show_help()

      ["analyze"] ->
        analyze_build_requirements(opts)

      ["compile"] ->
        execute_compilation(opts)

      ["cache"] ->
        manage_cache(opts)

      ["status"] ->
        show_build_status(opts)

      ["emergency"] ->
        execute_emergency_rebuild(opts)

      ["performance"] ->
        show_performance_analytics(opts)

      ["dependencies"] ->
        analyze_dependencies(opts)

      [unknown] ->
        Mix.shell().error("Unknown command: #{unknown}")
        show_help()
        System.halt(1)

      _ ->
        Mix.shell().error("Invalid command format")
        show_help()
        System.halt(1)
    end
  end

  ## Command Implementations

  @spec show_help() :: :ok
  defp show_help do
    Mix.shell().info("""
    Build Intelligence - Intelligent Build System Management

    Usage: mix build.intelligence COMMAND [options]

    Commands:
      analyze        Analyze current build requirements
      compile        Execute intelligent compilation
      cache          Manage and optimize build cache
      status         Show comprehensive build status
      emergency      Execute emergency rebuild protocol
      performance    Show performance analytics
      dependencies   Analyze dependency structure

    Options:
      --strategy STRATEGY    Build strategy (incremental, selective, full, emergency)
      --cleanup             Perform cache cleanup
      --analyze             Detailed analysis output
      --verbose             Verbose output
      --force               Force without confirmation
      --recommendations     Include optimization recommendations
      --graph               Display dependency graph
      --order               Show compilation order

    Examples:
      mix build.intelligence analyze
      mix build.intelligence compile --strategy selective
      mix build.intelligence cache --cleanup --analyze
      mix build.intelligence emergency --force
    """)
  end

  @spec analyze_build_requirements(keyword()) :: :ok
  defp analyze_build_requirements(opts) do
    ensure_build_intelligence_running()

    Mix.shell().info("🔍 Analyzing build requirements...")

    case BuildIntelligence.analyze_build_requirements() do
      {:ok, analysis} ->
        display_build_analysis(analysis, opts)

      {:error, reason} ->
        Mix.shell().error("Build analysis failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  @spec execute_compilation(keyword()) :: :ok
  defp execute_compilation(opts) do
    ensure_build_intelligence_running()

    strategy = Keyword.get(opts, :strategy, "auto")
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("🔨 Executing intelligent compilation...")

    if verbose do
      Mix.shell().info("Strategy: #{strategy}")
    end

    case BuildIntelligence.selective_compile() do
      {:ok, result} ->
        display_compilation_result(result, opts)

      {:error, reason} ->
        Mix.shell().error("Compilation failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  @spec manage_cache(keyword()) :: :ok
  defp manage_cache(opts) do
    ensure_build_intelligence_running()

    cleanup = Keyword.get(opts, :cleanup, false)
    analyze = Keyword.get(opts, :analyze, false)

    Mix.shell().info("💾 Managing build cache...")

    case BuildIntelligence.optimize_cache() do
      {:ok, optimization_result} ->
        display_cache_management_result(optimization_result, opts)

        if cleanup do
          Mix.shell().info("🧹 Performing cache cleanup...")
          # Cleanup is performed as part of optimization
        end

        if analyze do
          display_detailed_cache_analysis(optimization_result)
        end

      {:error, reason} ->
        Mix.shell().error("Cache management failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  @spec show_build_status(keyword()) :: :ok
  defp show_build_status(opts) do
    ensure_build_intelligence_running()

    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("📊 Build Intelligence Status")
    Mix.shell().info(String.duplicate("=", 50))

    intelligence = BuildIntelligence.get_build_intelligence()
    display_build_intelligence_status(intelligence, verbose)

    performance = BuildIntelligence.get_performance_analytics()
    display_performance_summary(performance, verbose)
  end

  @spec execute_emergency_rebuild(keyword()) :: :ok
  defp execute_emergency_rebuild(opts) do
    ensure_build_intelligence_running()

    force = Keyword.get(opts, :force, false)

    unless force do
      Mix.shell().error("⚠️ EMERGENCY REBUILD WARNING")
      Mix.shell().error("This will:")
      Mix.shell().error("- Remove all build cache (_build directory)")
      Mix.shell().error("- Refresh all dependencies")
      Mix.shell().error("- Perform full recompilation")
      Mix.shell().error("")

      confirm = Mix.shell().yes?("Are you sure you want to proceed?")

      unless confirm do
        Mix.shell().info("Emergency rebuild cancelled.")
        return
      end
    end

    Mix.shell().info("🚨 Executing emergency rebuild protocol...")

    case BuildIntelligence.emergency_rebuild() do
      {:ok, result} ->
        display_emergency_rebuild_result(result)

      {:error, reason} ->
        Mix.shell().error("Emergency rebuild failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  @spec show_performance_analytics(keyword()) :: :ok
  defp show_performance_analytics(opts) do
    ensure_build_intelligence_running()

    recommendations = Keyword.get(opts, :recommendations, false)
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("📈 Build Performance Analytics")
    Mix.shell().info(String.duplicate("=", 50))

    performance = BuildIntelligence.get_performance_analytics()
    display_detailed_performance_analytics(performance, verbose)

    if recommendations do
      intelligence = BuildIntelligence.get_build_intelligence()
      display_optimization_recommendations(intelligence)
    end
  end

  @spec analyze_dependencies(keyword()) :: :ok
  defp analyze_dependencies(opts) do
    ensure_build_intelligence_running()

    graph = Keyword.get(opts, :graph, false)
    order = Keyword.get(opts, :order, false)

    Mix.shell().info("🔗 Dependency Analysis")
    Mix.shell().info(String.duplicate("=", 50))

    intelligence = BuildIntelligence.get_build_intelligence()
    display_dependency_analysis(intelligence, graph, order)
  end

  ## Display Functions

  @spec display_build_analysis(map(), keyword()) :: :ok
  defp display_build_analysis(analysis, opts) do
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("📋 Build Requirements Analysis")
    Mix.shell().info(String.duplicate("=", 50))
    Mix.shell().info("Strategy: #{format_strategy(analysis.strategy)}")
    Mix.shell().info("Affected Applications: #{length(analysis.affected_applications)}")
    Mix.shell().info("Estimated Time: #{format_duration(analysis.estimated_time)}")

    if verbose or length(analysis.affected_applications) <= 20 do
      Mix.shell().info("\n📦 Affected Applications:")
      for app <- analysis.affected_applications do
        Mix.shell().info("  - #{app}")
      end
    end

    if length(analysis.parallelization_opportunities) > 0 do
      Mix.shell().info("\n⚡ Parallelization Opportunities:")
      for opportunity <- analysis.parallelization_opportunities do
        Mix.shell().info("  - #{length(opportunity.apps)} apps (#{opportunity.estimated_speedup}x speedup)")
      end
    end

    if length(analysis.optimization_recommendations) > 0 do
      Mix.shell().info("\n💡 Optimization Recommendations:")
      for rec <- analysis.optimization_recommendations do
        Mix.shell().info("  - [#{String.upcase(to_string(rec.priority))}] #{rec.description}")
        Mix.shell().info("    Action: #{rec.action}")
      end
    end

    cache_utilization = analysis.cache_utilization
    Mix.shell().info("\n💾 Cache Utilization:")
    Mix.shell().info("  - Hit Rate: #{Float.round(cache_utilization.hit_rate * 100, 1)}%")
    Mix.shell().info("  - Efficiency Score: #{Float.round(cache_utilization.efficiency_score * 100, 1)}%")

    if verbose do
      Mix.shell().info("\n🔍 Detailed Analysis:")
      Mix.shell().info("  - Cache Size: #{format_cache_size(cache_utilization.size_analytics)}")
      Mix.shell().info("  - Last Optimization: #{format_datetime(cache_utilization.last_optimization)}")
    end
  end

  @spec display_compilation_result(map(), keyword()) :: :ok
  defp display_compilation_result(result, opts) do
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("✅ Compilation Complete")
    Mix.shell().info(String.duplicate("=", 50))
    Mix.shell().info("Strategy: #{format_strategy(result.strategy)}")
    Mix.shell().info("Applications Compiled: #{length(result.applications_compiled)}")
    Mix.shell().info("Compilation Time: #{format_duration(result.compilation_time)}")
    Mix.shell().info("Cache Hit Rate: #{Float.round(result.cache_hit_rate * 100, 1)}%")

    if verbose and length(result.applications_compiled) > 0 do
      Mix.shell().info("\n📦 Compiled Applications:")
      for app <- result.applications_compiled do
        Mix.shell().info("  - #{app}")
      end
    end

    # Performance indicators
    cond do
      result.compilation_time < 30000 ->
        Mix.shell().info("🚀 Excellent performance!")

      result.compilation_time < 120000 ->
        Mix.shell().info("✅ Good performance")

      result.compilation_time < 300000 ->
        Mix.shell().info("⚠️ Moderate performance - consider optimization")

      true ->
        Mix.shell().info("🐌 Slow compilation - optimization recommended")
    end
  end

  @spec display_cache_management_result(map(), keyword()) :: :ok
  defp display_cache_management_result(result, opts) do
    verbose = Keyword.get(opts, :verbose, false)

    analysis = result.analysis

    Mix.shell().info("💾 Cache Management Complete")
    Mix.shell().info(String.duplicate("=", 50))
    Mix.shell().info("Total Size: #{format_size_kb(analysis.total_size)}")
    Mix.shell().info("BEAM Files: #{analysis.beam_files}")
    Mix.shell().info("Cache Age: #{format_duration(analysis.age * 1000)}")
    Mix.shell().info("Efficiency Score: #{Float.round(analysis.efficiency_score * 100, 1)}%")

    cleanup_result = result.cleanup_result

    case cleanup_result.status do
      :success ->
        Mix.shell().info("🧹 Cache cleanup: SUCCESS")

      :partial ->
        Mix.shell().info("⚠️ Cache cleanup: PARTIAL")

      :failed ->
        Mix.shell().info("❌ Cache cleanup: FAILED")

      :skipped ->
        Mix.shell().info("⏭️ Cache cleanup: SKIPPED (#{cleanup_result.reason})")
    end

    if length(result.suggestions) > 0 do
      Mix.shell().info("\n💡 Optimization Suggestions:")
      for suggestion <- result.suggestions do
        priority_icon = case suggestion.priority do
          :high -> "🔴"
          :medium -> "🟡"
          :low -> "🟢"
        end

        Mix.shell().info("  #{priority_icon} #{suggestion.reason}")
        Mix.shell().info("    Action: #{suggestion.action}")
      end
    end

    if verbose do
      dependency_status = analysis.dependency_status
      Mix.shell().info("\n🔗 Dependency Cache Status:")
      Mix.shell().info("  - Total Dependencies: #{dependency_status.dependency_count}")
      Mix.shell().info("  - External Dependencies: #{dependency_status.external_deps}")
      Mix.shell().info("  - Umbrella Dependencies: #{dependency_status.umbrella_deps}")
      Mix.shell().info("  - Status: #{String.upcase(to_string(dependency_status.status))}")
    end
  end

  @spec display_detailed_cache_analysis(map()) :: :ok
  defp display_detailed_cache_analysis(result) do
    analysis = result.analysis

    Mix.shell().info("\n🔍 Detailed Cache Analysis")
    Mix.shell().info(String.duplicate("-", 40))

    # Size breakdown
    avg_beam_size = if analysis.beam_files > 0 do
      analysis.total_size / analysis.beam_files
    else
      0
    end

    Mix.shell().info("Average BEAM size: #{Float.round(avg_beam_size, 1)} KB")

    # Age analysis
    hours = div(analysis.age, 3600)
    minutes = div(rem(analysis.age, 3600), 60)
    Mix.shell().info("Cache age: #{hours}h #{minutes}m")

    # Efficiency breakdown
    efficiency_rating = case analysis.efficiency_score do
      score when score >= 0.9 -> "Excellent"
      score when score >= 0.7 -> "Good"
      score when score >= 0.5 -> "Fair"
      _ -> "Poor"
    end

    Mix.shell().info("Efficiency rating: #{efficiency_rating}")
  end

  @spec display_build_intelligence_status(map(), boolean()) :: :ok
  defp display_build_intelligence_status(intelligence, verbose) do
    status_icon = if intelligence.build_intelligence_active do
      "🟢 ACTIVE"
    else
      "🔴 INACTIVE"
    end

    Mix.shell().info("Status: #{status_icon}")
    Mix.shell().info("Last Analysis: #{format_datetime(intelligence.last_analysis)}")
    Mix.shell().info("Optimization Level: #{String.upcase(to_string(intelligence.optimization_level))}")
    Mix.shell().info("Quality Integration: #{if intelligence.quality_integration, do: "✅ ENABLED", else: "❌ DISABLED"}")
    Mix.shell().info("Build Quality Score: #{intelligence.build_quality_score}/100")

    if verbose do
      Mix.shell().info("\n📊 Build Performance:")
      performance = intelligence.build_performance
      Mix.shell().info("  - Average Build Time: #{format_duration(trunc(performance.average_build_time))}")
      Mix.shell().info("  - Build Trend: #{String.upcase(to_string(performance.build_trend))}")
      Mix.shell().info("  - Recent Builds: #{performance.recent_builds}")

      Mix.shell().info("\n💾 Cache Status:")
      cache_status = intelligence.cache_status
      Mix.shell().info("  - Hit Rate: #{Float.round(cache_status.hit_rate * 100, 1)}%")
      Mix.shell().info("  - Suggestions: #{cache_status.suggestions_count}")
      Mix.shell().info("  - Validity: #{String.upcase(to_string(cache_status.validity))}")

      Mix.shell().info("\n🔗 Dependencies:")
      dep_stats = intelligence.dependency_stats
      Mix.shell().info("  - Total Applications: #{dep_stats.total_applications}")
      Mix.shell().info("  - Changed Applications: #{dep_stats.changed_applications}")
      Mix.shell().info("  - Change Percentage: #{dep_stats.change_percentage}%")
    end
  end

  @spec display_performance_summary(map(), boolean()) :: :ok
  defp display_performance_summary(performance, verbose) do
    Mix.shell().info("\n⚡ Performance Summary")
    Mix.shell().info(String.duplicate("-", 30))
    Mix.shell().info("Average Build Time: #{format_duration(trunc(performance.average_build_time))}")
    Mix.shell().info("Cache Hit Rate: #{Float.round(performance.cache_hit_rate * 100, 1)}%")
    Mix.shell().info("Parallelization Efficiency: #{Float.round(performance.parallelization_efficiency * 100, 1)}%")

    trend = performance.performance_trend
    trend_icon = case trend.direction do
      :improving -> "📈 IMPROVING"
      :stable -> "➡️ STABLE"
      :degrading -> "📉 DEGRADING"
      _ -> "❓ UNKNOWN"
    end

    Mix.shell().info("Performance Trend: #{trend_icon}")

    if verbose and length(performance.optimization_opportunities) > 0 do
      Mix.shell().info("\n🎯 Optimization Opportunities:")
      for opportunity <- performance.optimization_opportunities do
        Mix.shell().info("  - #{String.upcase(to_string(opportunity.type))}: #{opportunity.suggestion}")
      end
    end
  end

  @spec display_detailed_performance_analytics(map(), boolean()) :: :ok
  defp display_detailed_performance_analytics(performance, verbose) do
    Mix.shell().info("Average Build Time: #{format_duration(trunc(performance.average_build_time))}")
    Mix.shell().info("Cache Hit Rate: #{Float.round(performance.cache_hit_rate * 100, 1)}%")
    Mix.shell().info("Parallelization Efficiency: #{Float.round(performance.parallelization_efficiency * 100, 1)}%")

    trend = performance.performance_trend
    Mix.shell().info("Performance Trend: #{String.upcase(to_string(trend.direction))}")

    if verbose do
      Mix.shell().info("\n📊 Detailed Metrics:")
      Mix.shell().info("  - Recent Builds Analyzed: #{length(trend.recent_builds)}")
      Mix.shell().info("  - Trend Average Time: #{format_duration(trunc(trend.average_time))}")
      Mix.shell().info("  - Trend Average Cache Hit: #{Float.round(trend.average_cache_hit_rate * 100, 1)}%")

      if map_size(performance.resource_utilization) > 0 do
        util = performance.resource_utilization
        Mix.shell().info("\n💻 Resource Utilization:")
        Mix.shell().info("  - CPU: #{Float.round(util.cpu_utilization * 100, 1)}%")
        Mix.shell().info("  - Memory: #{Float.round(util.memory_utilization, 2)} GB")
        Mix.shell().info("  - Available Cores: #{util.available_cores}")
      end
    end
  end

  @spec display_optimization_recommendations(map()) :: :ok
  defp display_optimization_recommendations(intelligence) do
    # Extract recommendations from intelligence data
    cache_suggestions = Map.get(intelligence.cache_status.optimization_status, :suggestions, [])

    Mix.shell().info("\n🎯 Optimization Recommendations")
    Mix.shell().info(String.duplicate("-", 40))

    if length(cache_suggestions) > 0 do
      Mix.shell().info("💾 Cache Optimizations:")
      for suggestion <- cache_suggestions do
        priority_icon = case suggestion.priority do
          :high -> "🔴"
          :medium -> "🟡"
          :low -> "🟢"
        end

        Mix.shell().info("  #{priority_icon} #{suggestion.reason}")
        Mix.shell().info("    Action: #{suggestion.action}")
      end
    end

    # Performance recommendations
    if intelligence.build_performance.build_trend == :degrading do
      Mix.shell().info("⚠️ Performance Alert:")
      Mix.shell().info("  Build performance is degrading. Consider:")
      Mix.shell().info("  - Running cache optimization")
      Mix.shell().info("  - Checking for changed dependencies")
      Mix.shell().info("  - Reviewing recent architectural changes")
    end

    # Quality integration recommendations
    unless intelligence.quality_integration do
      Mix.shell().info("🔗 Integration Recommendation:")
      Mix.shell().info("  Enable quality guardian integration for better regression prevention")
    end
  end

  @spec display_dependency_analysis(map(), boolean(), boolean()) :: :ok
  defp display_dependency_analysis(intelligence, show_graph, show_order) do
    dep_stats = intelligence.dependency_stats

    Mix.shell().info("Total Applications: #{dep_stats.total_applications}")
    Mix.shell().info("Changed Applications: #{dep_stats.changed_applications}")
    Mix.shell().info("Change Percentage: #{dep_stats.change_percentage}%")
    Mix.shell().info("Compilation Order Length: #{dep_stats.compilation_order_length}")

    if show_graph do
      Mix.shell().info("\n📊 Dependency Graph Analysis:")
      # In a real implementation, would display ASCII graph or graph statistics
      Mix.shell().info("  Graph visualization not implemented in CLI")
      Mix.shell().info("  Consider using `mix deps.tree` for dependency visualization")
    end

    if show_order do
      Mix.shell().info("\n📋 Compilation Order:")
      Mix.shell().info("  Order length: #{dep_stats.compilation_order_length} applications")
      Mix.shell().info("  Use build intelligence API for detailed order information")
    end
  end

  @spec display_emergency_rebuild_result(map()) :: :ok
  defp display_emergency_rebuild_result(result) do
    Mix.shell().info("🚨 Emergency Rebuild Complete")
    Mix.shell().info(String.duplicate("=", 50))
    Mix.shell().info("Total Time: #{format_duration(result.total_time)}")
    Mix.shell().info("Completed: #{format_datetime(result.emergency_rebuild_at)}")

    Mix.shell().info("\n📋 Rebuild Steps:")

    # Cache bust result
    cache_result = result.cache_bust

    case cache_result.status do
      :success ->
        Mix.shell().info("  ✅ Cache Bust: #{cache_result.action}")

      :failed ->
        Mix.shell().info("  ❌ Cache Bust: #{cache_result.reason}")

      :error ->
        Mix.shell().info("  🚨 Cache Bust: #{cache_result.reason}")
    end

    # Dependency refresh result
    dep_result = result.dependency_refresh

    case dep_result.status do
      :success ->
        Mix.shell().info("  ✅ Dependency Refresh: Successful")

      :failed ->
        Mix.shell().info("  ❌ Dependency Refresh: Failed")

      :error ->
        Mix.shell().info("  🚨 Dependency Refresh: Error")
    end

    # Full recompile result
    compile_result = result.full_recompile

    case compile_result.status do
      :success ->
        Mix.shell().info("  ✅ Full Recompile: Successful")

      :failed ->
        Mix.shell().info("  ❌ Full Recompile: Failed")

      :error ->
        Mix.shell().info("  🚨 Full Recompile: Error")
    end

    # Show warnings for any failed steps
    failed_steps = [
      {result.cache_bust, "Cache Bust"},
      {result.dependency_refresh, "Dependency Refresh"},
      {result.full_recompile, "Full Recompile"}
    ]
    |> Enum.filter(fn {step, _name} -> step.status in [:failed, :error] end)

    if length(failed_steps) > 0 do
      Mix.shell().info("\n⚠️ Warnings:")
      for {step, name} <- failed_steps do
        Mix.shell().info("  #{name}: #{Map.get(step, :reason, "Unknown error")}")
      end
    end
  end

  ## Utility Functions

  @spec ensure_build_intelligence_running() :: :ok
  defp ensure_build_intelligence_running do
    # Ensure the Build Intelligence GenServer is running
    case GenServer.whereis(BuildIntelligence) do
      nil ->
        case BuildIntelligence.start_link() do
          {:ok, _pid} -> :ok
          {:error, {:already_started, _pid}} -> :ok
          {:error, reason} ->
            Mix.shell().error("Failed to start Build Intelligence: #{inspect(reason)}")
            System.halt(1)
        end

      _pid ->
        :ok
    end
  end

  @spec format_strategy(atom()) :: String.t()
  defp format_strategy(strategy) do
    case strategy do
      :incremental -> "Incremental"
      :selective -> "Selective"
      :full -> "Full"
      :emergency -> "Emergency"
      :no_op -> "No Operation"
      _ -> String.capitalize(to_string(strategy))
    end
  end

  @spec format_duration(non_neg_integer()) :: String.t()
  defp format_duration(milliseconds) when is_integer(milliseconds) do
    cond do
      milliseconds < 1000 -> "#{milliseconds}ms"
      milliseconds < 60000 -> "#{Float.round(milliseconds / 1000, 1)}s"
      milliseconds < 3600000 -> "#{Float.round(milliseconds / 60000, 1)}m"
      true -> "#{Float.round(milliseconds / 3600000, 1)}h"
    end
  end

  defp format_duration(seconds) when is_number(seconds) do
    format_duration(trunc(seconds * 1000))
  end

  defp format_duration(_), do: "Unknown"

  @spec format_size_kb(non_neg_integer()) :: String.t()
  defp format_size_kb(kb) when is_integer(kb) do
    cond do
      kb < 1024 -> "#{kb} KB"
      kb < 1024 * 1024 -> "#{Float.round(kb / 1024, 1)} MB"
      true -> "#{Float.round(kb / (1024 * 1024), 1)} GB"
    end
  end

  defp format_size_kb(_), do: "Unknown"

  @spec format_cache_size(map()) :: String.t()
  defp format_cache_size(size_analytics) when is_map(size_analytics) do
    total_size = Map.get(size_analytics, :total_size, 0)
    format_size_kb(total_size)
  end

  defp format_cache_size(_), do: "Unknown"

  @spec format_datetime(DateTime.t() | nil) :: String.t()
  defp format_datetime(%DateTime{} = datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_datetime(nil), do: "Never"
  defp format_datetime(_), do: "Unknown"
end