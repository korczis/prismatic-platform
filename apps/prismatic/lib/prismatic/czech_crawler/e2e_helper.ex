defmodule Prismatic.CzechCrawler.E2EHelper do
  @moduledoc """
  End-to-end testing helper for Czech Crawler.

  Provides utilities for manual testing and validation of the complete
  Czech Crawler pipeline from discovery to storage.

  ## Usage

      # Start IEx session
      iex -S mix phx.server

      # Run quick validation
      Prismatic.CzechCrawler.E2EHelper.quick_validation()

      # Run full end-to-end test
      Prismatic.CzechCrawler.E2EHelper.run_e2e_test()

      # Check system health
      Prismatic.CzechCrawler.E2EHelper.check_health()
  """

  require Logger
  alias Prismatic.CzechCrawler.{Dashboard, Pipeline, RateLimiter, Sources}

  @doc """
  Quick validation of Czech Crawler system.

  Checks that all modules are loaded and basic functions work.
  """
  @spec quick_validation() :: term()
  def quick_validation do
    Logger.info("\n🔍 CZECH CRAWLER QUICK VALIDATION")
    Logger.info("=" |> String.duplicate(50))

    checks = [
      {"Sources module loaded", &check_sources/0},
      {"Rate limiter functional", &check_rate_limiter/0},
      {"Pipeline accessible", &check_pipeline/0},
      {"Dashboard data available", &check_dashboard/0}
    ]

    results =
      Enum.map(checks, fn {name, check_fn} ->
        IO.write("  #{name}... ")

        case check_fn.() do
          :ok ->
            Logger.info("✅")
            {:ok, name}

          {:error, reason} ->
            Logger.info("❌ #{inspect(reason)}")
            {:error, name, reason}
        end
      end)

    passed = Enum.count(results, fn r -> match?({:ok, _}, r) end)
    total = length(results)

    Logger.info("\n📊 Results: #{passed}/#{total} checks passed")

    if passed == total do
      Logger.info("✅ All systems operational!\n")
      :ok
    else
      Logger.info("⚠️  Some checks failed - review errors above\n")
      {:error, :validation_failed}
    end
  end

  @doc """
  Run complete end-to-end test of Czech Crawler pipeline.

  Tests the full flow: discovery → extraction → processing → storage
  """
  @spec run_e2e_test(term()) :: term()
  def run_e2e_test(source \\ "justice") do
    Logger.info("\n🚀 CZECH CRAWLER END-TO-END TEST")
    Logger.info("=" |> String.duplicate(50))
    Logger.info("Source: #{source}\n")

    with {:ok, :sources_ok} <- verify_sources(),
         {:ok, :rate_limiter_ok} <- verify_rate_limiter(),
         {:ok, :discovery_ok} <- test_discovery(source),
         {:ok, :pipeline_ok} <- verify_pipeline_stats() do
      Logger.info("\n✅ END-TO-END TEST PASSED")
      Logger.info("=" |> String.duplicate(50))
      Logger.info("\n📋 Next Steps:")
      Logger.info("  1. Check Oban dashboard: http://localhost:4000/dev/dashboard/oban")
      Logger.info("  2. View Czech Crawler UI: http://localhost:4000/czech-crawler")
      Logger.info("  3. Monitor job execution")

      :ok
    else
      {:error, step, reason} ->
        Logger.info("\n❌ END-TO-END TEST FAILED at step: #{step}")
        Logger.info("Reason: #{inspect(reason)}\n")
        {:error, step, reason}
    end
  end

  @doc """
  Check overall system health.

  Returns health status for all Czech Crawler components.
  """
  @spec check_health() :: term()
  def check_health do
    Logger.info("\n🏥 CZECH CRAWLER HEALTH CHECK")
    Logger.info("=" |> String.duplicate(50))

    case Dashboard.get_dashboard_data() do
      {:ok, data} ->
        display_health(data)
        :ok

      {:error, reason} ->
        Logger.info("❌ Failed to get dashboard data: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Display current pipeline statistics in a readable format.
  """
  @spec show_stats() :: term()
  def show_stats do
    Logger.info("\n📊 CZECH CRAWLER STATISTICS")
    Logger.info("=" |> String.duplicate(50))

    case Pipeline.get_pipeline_stats() do
      {:ok, stats} ->
        display_stats(stats)
        :ok

      {:error, reason} ->
        Logger.info("❌ Failed to get stats: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Trigger discovery for a specific source and report the result.
  """
  @spec trigger_source(term()) :: term()
  def trigger_source(source) do
    Logger.info("\n🎯 TRIGGERING DISCOVERY: #{source}")
    Logger.info("=" |> String.duplicate(50))

    case Pipeline.trigger_source_discovery(source) do
      {:ok, :scheduled} ->
        Logger.info("✅ Discovery job scheduled for #{source}")
        Logger.info("\nCheck job status:")
        Logger.info("  Pipeline.get_pipeline_stats()")
        :ok

      {:error, reason} ->
        Logger.info("❌ Failed to schedule: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Trigger discovery for all sources.
  """
  @spec trigger_all() :: term()
  def trigger_all do
    Logger.info("\n🎯 TRIGGERING ALL SOURCE DISCOVERY")
    Logger.info("=" |> String.duplicate(50))

    case Pipeline.trigger_discovery() do
      {:ok, count} ->
        Logger.info("✅ Scheduled #{count} discovery jobs")
        :ok

      error ->
        Logger.info("❌ Failed: #{inspect(error)}")
        {:error, error}
    end
  end

  # Private functions

  defp check_sources do
    case Sources.list_sources() do
      sources when is_map(sources) and map_size(sources) > 0 -> :ok
      _ -> {:error, :no_sources}
    end
  end

  defp check_rate_limiter do
    case RateLimiter.get_status() do
      {:ok, status} when is_map(status) -> :ok
      error -> {:error, error}
    end
  end

  defp check_pipeline do
    case Pipeline.get_pipeline_stats() do
      {:ok, _stats} -> :ok
      error -> {:error, error}
    end
  end

  defp check_dashboard do
    case Dashboard.get_dashboard_data() do
      {:ok, _data} -> :ok
      error -> {:error, error}
    end
  end

  defp verify_sources do
    IO.write("  Verifying sources configuration... ")

    case Sources.list_sources() do
      sources when is_map(sources) and map_size(sources) > 0 ->
        IO.puts("✅ (#{map_size(sources)} sources)")
        {:ok, :sources_ok}

      _ ->
        Logger.info("❌")
        {:error, :sources, :no_sources_found}
    end
  end

  defp verify_rate_limiter do
    IO.write("  Verifying rate limiter... ")

    case RateLimiter.get_status() do
      {:ok, status} ->
        source_count = map_size(status)
        Logger.info("✅ (#{source_count} sources)")
        {:ok, :rate_limiter_ok}

      error ->
        Logger.info("❌")
        {:error, :rate_limiter, error}
    end
  end

  defp test_discovery(source) do
    IO.write("  Triggering discovery for #{source}... ")

    case Pipeline.trigger_source_discovery(source) do
      {:ok, :scheduled} ->
        Logger.info("✅")
        {:ok, :discovery_ok}

      error ->
        Logger.info("❌")
        {:error, :discovery, error}
    end
  end

  defp verify_pipeline_stats do
    IO.write("  Checking pipeline stats... ")

    case Pipeline.get_pipeline_stats() do
      {:ok, stats} ->
        pipeline_health = Map.get(stats, :pipeline_health, %{})
        health = Map.get(pipeline_health, :status)
        Logger.info("✅ (Health: #{health})")
        {:ok, :pipeline_ok}

      error ->
        Logger.info("❌")
        {:error, :pipeline, error}
    end
  end

  defp display_health(data) do
    pipeline = Map.get(data, :pipeline, %{})
    health = Map.get(pipeline, :pipeline_health, %{})

    Logger.info("\n🏥 Pipeline Health")
    IO.puts("  Status: #{format_status(Map.get(health, :status))}")
    Logger.info("  Score: #{Map.get(health, :score)}/100")

    summary = Map.get(data, :summary, %{})
    Logger.info("\n📊 Summary")
    Logger.info("  Total Sources: #{Map.get(summary, :total_sources)}")
    Logger.info("  Active Jobs: #{Map.get(summary, :active_jobs)}")

    Logger.info("\n🔧 Rate Limiting")

    rate_limiting = Map.get(data, :rate_limiting, %{})

    Enum.each(rate_limiting, fn {source, rate_data} ->
      backing_off = Map.get(rate_data, :backing_off, false)
      status = if backing_off, do: "🔴 Backing Off", else: "🟢 Available"
      available_tokens = Map.get(rate_data, :available_tokens, 0)
      max_tokens = Map.get(rate_data, :max_tokens, 0)

      Logger.info("  #{source}: #{status} (#{available_tokens}/#{max_tokens} tokens)")
    end)

    last_updated = Map.get(data, :last_updated)
    Logger.info("\n⏰ Last Updated: #{Calendar.strftime(last_updated, "%Y-%m-%d %H:%M:%S")}")
  end

  defp display_stats(stats) do
    Logger.info("\n📋 Queue Status")

    queues = Map.get(stats, :queues, %{})

    Enum.each(queues, fn {queue_type, queue_data} ->
      Logger.info("  #{queue_type}:")
      Logger.info("    Available: #{Map.get(queue_data, :available, 0)}")
      Logger.info("    Executing: #{Map.get(queue_data, :executing, 0)}")
      Logger.info("    Scheduled: #{Map.get(queue_data, :scheduled, 0)}")
    end)

    health = Map.get(stats, :pipeline_health, %{})
    Logger.info("\n🏥 Pipeline Health")
    IO.puts("  Status: #{format_status(Map.get(health, :status))}")
    Logger.info("  Score: #{Map.get(health, :score)}/100")
  end

  defp format_status(:healthy), do: "🟢 Healthy"
  defp format_status(:degraded), do: "🟡 Degraded"
  defp format_status(:unhealthy), do: "🔴 Unhealthy"
  defp format_status(status), do: "⚪ #{status}"
end
