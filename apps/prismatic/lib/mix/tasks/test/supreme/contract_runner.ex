defmodule Mix.Tasks.Test.Supreme.ContractRunner do
  @moduledoc """
  Contract validation runner for the Supreme comprehensive testing framework.

  Discovers and executes contract tests across storage adapters, API modules,
  behaviour implementations, and external OSINT providers. Reports coverage
  and violations with actionable diagnostics.

  Contract categories validated:
  - Storage adapter contracts (ETS, Ecto, Meilisearch, KuzuDB uniform interface)
  - API contracts (REST endpoints match OpenAPI spec)
  - Behaviour contracts (all callbacks satisfied)
  - External API contracts (OSINT providers return expected data shapes)
  """

  require Logger

  @contract_app_patterns %{
    storage_adapters: ~r/prismatic_storage_/,
    api_modules: ~r/prismatic_api/,
    osint_providers: ~r/prismatic_osint/,
    behaviour_impls: ~r/prismatic_storage_core|prismatic_dd|prismatic_academy/
  }

  @contract_file_patterns [
    ~r/contract.*test\.exs$/i,
    ~r/test\/contract\//
  ]

  @contract_test_tag "contract"

  @spec execute([String.t()], keyword()) :: map()
  def execute(apps, opts) when is_list(apps) and is_list(opts) do
    start_ms = System.monotonic_time(:millisecond)
    verbose = Keyword.get(opts, :verbose, false)
    parallel = Keyword.get(opts, :parallel, true)
    nmnd = Keyword.get(opts, :nmnd_enforcement, :blocking)

    if verbose,
      do: Logger.info("[ContractRunner] Starting contract validation for #{length(apps)} apps")

    project_root = File.cwd!()

    {contract_apps, no_contract_apps} = classify_apps(apps, project_root)
    contract_apps_with_files = filter_apps_with_contract_tests(contract_apps, project_root)

    results =
      if parallel do
        contract_apps_with_files
        |> Task.async_stream(
          fn app -> run_contract_tests(app, project_root, verbose) end,
          max_concurrency: System.schedulers_online(),
          timeout: 120_000,
          on_timeout: :kill_task
        )
        |> Enum.map(fn
          {:ok, result} ->
            result

          {:exit, reason} ->
            %{app: "unknown", passed: 0, failed: 0, violations: [{:timeout, inspect(reason)}]}
        end)
      else
        Enum.map(contract_apps_with_files, &run_contract_tests(&1, project_root, verbose))
      end

    violations = Enum.flat_map(results, & &1.violations)
    validated = Enum.sum(Enum.map(results, & &1.passed))

    if nmnd in [:blocking, :supreme] and length(violations) > 0 do
      Logger.error(
        "[ContractRunner] NM/ND VIOLATION: #{length(violations)} contract violations detected"
      )
    end

    duration_ms = System.monotonic_time(:millisecond) - start_ms

    %{
      type: :contract,
      success: violations == [],
      contracts_validated: validated,
      contract_violations: violations,
      apps_with_contracts: length(contract_apps_with_files),
      apps_without_contracts:
        length(no_contract_apps) + (length(contract_apps) - length(contract_apps_with_files)),
      duration_ms: duration_ms
    }
  end

  # ---------------------------------------------------------------------------
  # App Classification
  # ---------------------------------------------------------------------------

  defp classify_apps(apps, root) do
    Enum.split_with(apps, fn app ->
      app_path = Path.join([root, "apps", app])
      should_have_contracts?(app, app_path)
    end)
  end

  defp should_have_contracts?(app_name, app_path) do
    pattern_match =
      @contract_app_patterns
      |> Map.values()
      |> Enum.any?(&Regex.match?(&1, app_name))

    has_behaviour_impl =
      app_path
      |> Path.join("lib")
      |> find_behaviour_implementations()
      |> length()
      |> Kernel.>(0)

    pattern_match or has_behaviour_impl
  end

  defp find_behaviour_implementations(lib_path) do
    if File.dir?(lib_path) do
      lib_path
      |> Path.join("**/*.ex")
      |> Path.wildcard()
      |> Enum.filter(&file_has_behaviour_attribute?/1)
    else
      []
    end
  end

  defp file_has_behaviour_attribute?(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        String.contains?(content, "@behaviour ") or
          String.contains?(content, "use PrismaticStorageCore.Adapter") or
          String.contains?(content, "use PrismaticOsintCore.Tool") or
          String.contains?(content, "use PrismaticDd.Source") or
          String.contains?(content, "use PrismaticAcademy.Topic")

      {:error, _} ->
        false
    end
  end

  # ---------------------------------------------------------------------------
  # Contract Test Discovery
  # ---------------------------------------------------------------------------

  defp filter_apps_with_contract_tests(apps, root) do
    Enum.filter(apps, fn app ->
      app_path = Path.join([root, "apps", app])
      contract_test_files(app_path) != []
    end)
  end

  defp contract_test_files(app_path) do
    test_path = Path.join(app_path, "test")

    if File.dir?(test_path) do
      test_path
      |> Path.join("**/*.exs")
      |> Path.wildcard()
      |> Enum.filter(&is_contract_file?/1)
    else
      []
    end
  end

  defp is_contract_file?(file_path) do
    pattern_match = Enum.any?(@contract_file_patterns, &Regex.match?(&1, file_path))

    content_match =
      case File.read(file_path) do
        {:ok, content} ->
          String.contains?(content, "PrismaticStorage.AdapterContractTest") or
            String.contains?(content, "@moduletag :contract") or
            String.contains?(content, "@tag :contract")

        {:error, _} ->
          false
      end

    pattern_match or content_match
  end

  # ---------------------------------------------------------------------------
  # Test Execution
  # ---------------------------------------------------------------------------

  defp run_contract_tests(app, root, verbose) do
    app_path = Path.join([root, "apps", app])

    if verbose, do: Logger.info("[ContractRunner] Running contracts for #{app}")

    try do
      {output, exit_code} =
        System.cmd(
          "mix",
          ["test", "--only", @contract_test_tag],
          cd: app_path,
          stderr_to_stdout: true,
          env: [{"MIX_ENV", "test"}]
        )

      parse_test_output(app, output, exit_code)
    rescue
      error ->
        %{
          app: app,
          passed: 0,
          failed: 1,
          violations: [{:runner_error, inspect(error)}]
        }
    end
  end

  # ---------------------------------------------------------------------------
  # Output Parsing
  # ---------------------------------------------------------------------------

  defp parse_test_output(app, output, exit_code) do
    passed = parse_passed_count(output)
    failed = parse_failed_count(output)
    violations = if exit_code == 0, do: [], else: extract_violations(app, output, exit_code)

    %{
      app: app,
      passed: passed,
      failed: failed,
      violations: violations
    }
  end

  defp parse_passed_count(output) do
    case Regex.run(~r/(\d+)\s+tests?,\s+0\s+failures/, output) do
      [_, count] ->
        String.to_integer(count)

      _ ->
        case Regex.run(~r/(\d+)\s+tests?/, output) do
          [_, count] -> String.to_integer(count)
          _ -> 0
        end
    end
  end

  defp parse_failed_count(output) do
    case Regex.run(~r/(\d+)\s+failures?/, output) do
      [_, count] -> String.to_integer(count)
      _ -> 0
    end
  end

  defp extract_violations(app, output, exit_code) do
    failure_blocks = parse_failure_blocks(output)
    category = detect_violation_category(app)

    case failure_blocks do
      [] ->
        [
          %{
            app: app,
            exit_code: exit_code,
            category: category,
            description: "Contract test suite failed with exit code #{exit_code}"
          }
        ]

      blocks ->
        Enum.map(blocks, fn block ->
          %{
            app: app,
            exit_code: exit_code,
            category: category,
            description: extract_test_name(block),
            failure_detail: truncate_output(block, 500)
          }
        end)
    end
  end

  defp parse_failure_blocks(output) do
    output
    |> String.split(~r/\n\s*\d+\)\s+/, trim: true)
    |> Enum.drop(1)
    |> Enum.reject(&(String.trim(&1) == ""))
  end

  defp extract_test_name(block) do
    case Regex.run(~r/^(.+?)\n/, block) do
      [_, name] -> String.trim(name)
      _ -> "Unknown contract test failure"
    end
  end

  defp detect_violation_category(app) do
    cond do
      Regex.match?(@contract_app_patterns.storage_adapters, app) -> :storage_adapter_contract
      Regex.match?(@contract_app_patterns.api_modules, app) -> :api_contract
      Regex.match?(@contract_app_patterns.osint_providers, app) -> :external_api_contract
      Regex.match?(@contract_app_patterns.behaviour_impls, app) -> :behaviour_contract
      true -> :general_contract
    end
  end

  defp truncate_output(output, max_bytes) do
    if byte_size(output) > max_bytes do
      binary_part(output, 0, max_bytes) <> "... [truncated]"
    else
      output
    end
  end
end
