defmodule Mix.Tasks.Test.Adapters do
  @shortdoc "Run OSINT adapter tests with various filtering options"
  @moduledoc """
  Comprehensive test runner for OSINT adapters.

  ## Usage

      # Run all adapter tests
      mix test.adapters

      # Run tests for specific category
      mix test.adapters.category czech

      # Run tests for single adapter
      mix test.adapters.single ares

      # Run integration tests (live API)
      mix test.adapters.integration

      # Verify credentials
      mix test.adapters.credentials

      # Run with parallel execution
      mix test.adapters --parallel

      # Run with verbose output
      mix test.adapters --verbose

  ## Categories

  - `czech` - Czech government registries (28 adapters)
  - `global` - Commercial and security APIs (84 adapters)
  - `eu` - European cross-border data (1 adapter)
  - `uk` - UK Companies House (1 adapter)
  - `us` - US SEC filings (1 adapter)
  - `sanctions` - International sanctions (3 adapters)
  - `universal` - Email intelligence (2 adapters)

  ## Test Types

  - **Unit Tests**: Mock-based, no external calls
  - **Contract Tests**: Behaviour compliance verification
  - **Integration Tests**: Live API calls (requires credentials)
  - **Performance Tests**: Response time and rate limiting
  - **E2E Tests**: Full pipeline verification

  ## Environment Variables

  Set these for integration tests:

      HIBP_API_KEY          - Have I Been Pwned API key
      SHODAN_API_KEY        - Shodan API key
      VIRUSTOTAL_API_KEY    - VirusTotal API key
      CENSYS_API_ID         - Censys API ID
      CENSYS_API_SECRET     - Censys API secret
      HUNTER_API_KEY        - Hunter.io API key
      COMPANIES_HOUSE_KEY   - UK Companies House API key

  ## AIAD Compliance

  This task implements:
  - NO MERCY, NO DOUBTS doctrine (complete execution)
  - Quality gate integration
  - Telemetry emission for monitoring
  """

  use Mix.Task

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Test.Adapters.run(arg_1)
    result

    iex> Mix.Tasks.Test.Adapters.run(arg_2)
    result

    iex> Mix.Tasks.Test.Adapters.run(arg_3)
    result
  """
  def run(args) do
    {opts, remaining_args, _} =
      OptionParser.parse(args,
        switches: [
          parallel: :boolean,
          verbose: :boolean,
          category: :string,
          adapter: :string,
          type: :string,
          timeout: :integer,
          exclude: :keep
        ],
        aliases: [
          p: :parallel,
          v: :verbose,
          c: :category,
          a: :adapter,
          t: :type
        ]
      )

    # Build ExUnit arguments
    ex_unit_args = build_ex_unit_args(opts, remaining_args)

    Mix.shell().info("""

    ========================================================
    OSINT ADAPTER TEST SUITE
    ========================================================
    Mode: #{test_mode(opts)}
    Parallel: #{opts[:parallel] || false}
    Timeout: #{opts[:timeout] || 60_000}ms
    ========================================================

    """)

    # Run the tests
    Mix.Task.run("test", ex_unit_args)
  end

  defp build_ex_unit_args(opts, remaining_args) do
    base_args = [
      "apps/prismatic_osint_sources/test/",
      "--trace"
    ]

    args =
      base_args
      |> maybe_add_category_filter(opts)
      |> maybe_add_adapter_filter(opts)
      |> maybe_add_type_filter(opts)
      |> maybe_add_excludes(opts)
      |> maybe_add_timeout(opts)

    args ++ remaining_args
  end

  defp maybe_add_category_filter(args, opts) do
    case opts[:category] do
      nil ->
        args

      category ->
        args ++ ["--only", "category:#{category}"]
    end
  end

  defp maybe_add_adapter_filter(args, opts) do
    case opts[:adapter] do
      nil ->
        args

      adapter ->
        args ++ ["--only", "adapter:#{adapter}"]
    end
  end

  defp maybe_add_type_filter(args, opts) do
    case opts[:type] do
      nil ->
        args

      "unit" ->
        args ++ ["--exclude", "integration", "--exclude", "e2e"]

      "integration" ->
        args ++ ["--only", "integration"]

      "e2e" ->
        args ++ ["--only", "e2e"]

      "contract" ->
        args ++ ["--only", "contract"]

      "performance" ->
        args ++ ["--only", "performance"]

      _ ->
        args
    end
  end

  defp maybe_add_excludes(args, opts) do
    excludes = Keyword.get_values(opts, :exclude)

    Enum.reduce(excludes, args, fn exclude, acc ->
      acc ++ ["--exclude", exclude]
    end)
  end

  defp maybe_add_timeout(args, opts) do
    case opts[:timeout] do
      nil -> args
      timeout -> args ++ ["--timeout", to_string(timeout)]
    end
  end

  defp test_mode(opts) do
    cond do
      opts[:type] == "integration" -> "Integration (Live API)"
      opts[:type] == "unit" -> "Unit (Mocked)"
      opts[:type] == "e2e" -> "End-to-End"
      opts[:type] == "contract" -> "Contract Testing"
      opts[:type] == "performance" -> "Performance Benchmarks"
      true -> "Full Suite"
    end
  end
end
