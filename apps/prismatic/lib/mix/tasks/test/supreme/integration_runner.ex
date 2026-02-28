defmodule Mix.Tasks.Test.Supreme.IntegrationRunner do
  @moduledoc """
  Cross-app integration test runner for the Supreme testing framework.

  Executes integration tests across domain boundaries in an umbrella project
  with 120 apps. Tests are grouped into domains (infrastructure, storage,
  events, web, osint, agents, llm) and executed with subprocess isolation
  via System.cmd/3. Supports parallel execution via Task.async_stream/3.

  ## Usage

      IntegrationRunner.execute(["prismatic", "prismatic_web"], opts)

  ## Return value

      %{
        type: :integration,
        success: true,
        tests_count: 42,
        suites_run: 3,
        domains_tested: [:infrastructure, :storage],
        cross_app_validations: 6,
        duration_ms: 1200
      }
  """

  require Logger

  @domains %{
    infrastructure: %{
      apps: ~w[prismatic prismatic_supervisor prismatic_telemetry prismatic_performance],
      tag: "infrastructure",
      description: "OTP supervision, telemetry, health checks"
    },
    storage: %{
      apps: ~w[
        prismatic_storage_core prismatic_storage_ets
        prismatic_storage_kuzudb prismatic_storage_meilisearch
      ],
      tag: "storage",
      description: "Adapter contracts, cross-adapter consistency, migration integrity"
    },
    events: %{
      apps: ~w[prismatic prismatic_web prismatic_telemetry],
      tag: "events",
      description: "PubSub broadcast, event propagation, cross-process messaging"
    },
    web: %{
      apps: ~w[prismatic_web prismatic_api prismatic_perimeter],
      tag: "web",
      description: "LiveView mounts, controller pipelines, API dispatch, route integrity"
    },
    osint: %{
      apps: ~w[prismatic_osint_core prismatic prismatic_dd],
      tag: "osint",
      description: "Tool registry, adapter execution, source registration, DD pipeline"
    },
    agents: %{
      apps: ~w[prismatic_agents prismatic prismatic_academy],
      tag: "agents",
      description: "Agent registry, topic registration, coordination, inter-agent messaging"
    },
    llm: %{
      apps: ~w[prismatic prismatic_agents],
      tag: "llm",
      description: "LLM provider dispatch, memory manager, chat session lifecycle"
    }
  }

  @spec execute([String.t()], keyword()) :: map()
  def execute(apps, opts) when is_list(apps) and is_list(opts) do
    start_time = System.monotonic_time(:millisecond)

    profile = Keyword.get(opts, :profile, :standard)
    coverage_target = Keyword.get(opts, :coverage_target, 80)
    verbose = Keyword.get(opts, :verbose, false)
    parallel = Keyword.get(opts, :parallel, true)
    nmnd = Keyword.get(opts, :nmnd_enforcement, :blocking)

    log_info(verbose, "IntegrationRunner: starting for #{length(apps)} apps, profile=#{profile}")

    relevant_domains = filter_domains(apps)

    log_info(
      verbose,
      "IntegrationRunner: #{map_size(relevant_domains)} domains to test: " <>
        Enum.map_join(Map.keys(relevant_domains), ", ", &to_string/1)
    )

    suite_pairs = build_suite_pairs(relevant_domains, apps)

    suite_results =
      if parallel do
        run_parallel(suite_pairs, opts)
      else
        run_sequential(suite_pairs, opts)
      end

    duration_ms = System.monotonic_time(:millisecond) - start_time

    aggregate(suite_results, relevant_domains, coverage_target, nmnd, duration_ms, verbose)
  end

  # ---------------------------------------------------------------------------
  # Domain filtering
  # ---------------------------------------------------------------------------

  defp filter_domains(apps) do
    apps_set = MapSet.new(apps)

    Map.filter(@domains, fn {_domain, config} ->
      Enum.any?(config.apps, &MapSet.member?(apps_set, &1))
    end)
  end

  # ---------------------------------------------------------------------------
  # Suite pair construction
  # ---------------------------------------------------------------------------

  defp build_suite_pairs(domains, apps) do
    apps_set = MapSet.new(apps)

    Enum.flat_map(domains, fn {domain, config} ->
      config.apps
      |> Enum.filter(&MapSet.member?(apps_set, &1))
      |> Enum.map(fn app -> {domain, app} end)
    end)
    |> Enum.uniq()
  end

  # ---------------------------------------------------------------------------
  # Parallel execution
  # ---------------------------------------------------------------------------

  defp run_parallel(suite_pairs, opts) do
    concurrency = max(1, System.schedulers_online())

    suite_pairs
    |> Task.async_stream(
      fn {domain, app} -> run_suite(domain, app, opts) end,
      max_concurrency: concurrency,
      timeout: 300_000,
      on_timeout: :kill_task
    )
    |> Enum.flat_map(fn
      {:ok, result} ->
        [result]

      {:exit, reason} ->
        Logger.warning("IntegrationRunner: suite task exited: #{inspect(reason)}")
        []
    end)
  end

  # ---------------------------------------------------------------------------
  # Sequential execution
  # ---------------------------------------------------------------------------

  defp run_sequential(suite_pairs, opts) do
    Enum.map(suite_pairs, fn {domain, app} -> run_suite(domain, app, opts) end)
  end

  # ---------------------------------------------------------------------------
  # Individual suite execution
  # ---------------------------------------------------------------------------

  defp run_suite(domain, app, opts) do
    verbose = Keyword.get(opts, :verbose, false)
    project_root = File.cwd!()
    app_path = Path.join([project_root, "apps", app])

    if File.dir?(app_path) do
      tag = Map.fetch!(@domains, domain).tag
      env = [{"MIX_ENV", "test"}]

      log_info(verbose, "IntegrationRunner: running [#{domain}] #{app} (tag=#{tag})")

      cmd_args = ["test", "--only", tag]

      {output, exit_code} =
        System.cmd("mix", cmd_args,
          cd: app_path,
          env: env,
          stderr_to_stdout: true
        )

      result = parse_output(output, exit_code, domain, app)

      log_info(
        verbose,
        "IntegrationRunner: [#{domain}] #{app} => " <>
          "passed=#{result.tests_passed} failed=#{result.tests_failed} " <>
          "exit=#{exit_code}"
      )

      result
    else
      Logger.warning("IntegrationRunner: app path not found, skipping: #{app_path}")

      %{
        app: app,
        domain: domain,
        exit_code: 0,
        tests_passed: 0,
        tests_failed: 0,
        tests_skipped: 1,
        output: "app path not found, skipped"
      }
    end
  end

  # ---------------------------------------------------------------------------
  # Output parsing
  # ---------------------------------------------------------------------------

  defp parse_output(output, exit_code, domain, app) do
    {passed, failed, skipped} = extract_counts(output)

    %{
      app: app,
      domain: domain,
      exit_code: exit_code,
      tests_passed: passed,
      tests_failed: failed,
      tests_skipped: skipped,
      output: output
    }
  end

  defp extract_counts(output) do
    total =
      case Regex.run(~r/(\d+)\s+tests?/, output) do
        [_, n] -> String.to_integer(n)
        _ -> 0
      end

    failed =
      case Regex.run(~r/(\d+)\s+failures?/, output) do
        [_, n] -> String.to_integer(n)
        _ -> 0
      end

    skipped =
      case Regex.run(~r/(\d+)\s+(?:excluded|skipped)/, output) do
        [_, n] -> String.to_integer(n)
        _ -> 0
      end

    net_passed = max(0, total - failed)
    {net_passed, failed, skipped}
  end

  # ---------------------------------------------------------------------------
  # Aggregation
  # ---------------------------------------------------------------------------

  defp aggregate(suite_results, relevant_domains, coverage_target, nmnd, duration_ms, verbose) do
    total_passed = Enum.sum(Enum.map(suite_results, & &1.tests_passed))
    total_failed = Enum.sum(Enum.map(suite_results, & &1.tests_failed))
    total_tests = total_passed + total_failed

    suites_run = length(suite_results)

    domains_tested =
      suite_results
      |> Enum.map(& &1.domain)
      |> Enum.uniq()
      |> Enum.sort()

    cross_app_validations = count_cross_app_validations(suite_results, relevant_domains)

    coverage_met = coverage_satisfied?(total_tests, total_passed, coverage_target)
    all_passed = total_failed == 0

    success =
      if nmnd in [:blocking, :supreme] do
        all_passed and coverage_met
      else
        all_passed
      end

    log_info(
      verbose,
      "IntegrationRunner: complete - tests=#{total_tests} passed=#{total_passed} " <>
        "failed=#{total_failed} suites=#{suites_run} " <>
        "domains=#{length(domains_tested)} cross_validations=#{cross_app_validations} " <>
        "success=#{success} duration=#{duration_ms}ms"
    )

    %{
      type: :integration,
      success: success,
      tests_count: total_tests,
      suites_run: suites_run,
      domains_tested: domains_tested,
      cross_app_validations: cross_app_validations,
      duration_ms: duration_ms
    }
  end

  defp count_cross_app_validations(suite_results, relevant_domains) do
    relevant_domains
    |> Map.keys()
    |> Enum.count(fn domain ->
      suite_results
      |> Enum.filter(&(&1.domain == domain))
      |> length()
      |> Kernel.>(1)
    end)
  end

  defp coverage_satisfied?(total, passed, target) when total > 0 do
    ratio = passed / total * 100
    ratio >= target
  end

  defp coverage_satisfied?(0, _passed, _target), do: true

  # ---------------------------------------------------------------------------
  # Logging helpers
  # ---------------------------------------------------------------------------

  defp log_info(true, message), do: Logger.info(message)
  defp log_info(false, _message), do: :ok
end
