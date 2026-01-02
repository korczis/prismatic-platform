defmodule Mix.Tasks.Test.Adapters.Integration do
  @shortdoc "Run OSINT adapter integration tests (live API calls)"
  @moduledoc """
  Run integration tests that make live API calls.

  ## Usage

      mix test.adapters.integration
      mix test.adapters.integration --category czech
      mix test.adapters.integration --adapter hibp

  ## Warning

  This task makes REAL API calls. Ensure:
  1. Required API keys are set
  2. You have sufficient API quota
  3. Rate limits are respected

  ## Required Environment Variables

  ### Global Adapters
      HIBP_API_KEY          - Have I Been Pwned
      SHODAN_API_KEY        - Shodan
      VIRUSTOTAL_API_KEY    - VirusTotal
      CENSYS_API_ID         - Censys API ID
      CENSYS_API_SECRET     - Censys API Secret
      HUNTER_API_KEY        - Hunter.io
      CLEARBIT_API_KEY      - Clearbit
      SECURITYTRAILS_KEY    - SecurityTrails
      GREYNOISE_API_KEY     - GreyNoise
      ABUSEIPDB_API_KEY     - AbuseIPDB
      IPINFO_TOKEN          - IPinfo
      FULLCONTACT_API_KEY   - FullContact
      NUMVERIFY_API_KEY     - Numverify
      CRUNCHBASE_API_KEY    - Crunchbase

  ### UK Adapters
      COMPANIES_HOUSE_KEY   - UK Companies House

  ### Czech Adapters (mostly free/open)
      HLIDAC_STATU_TOKEN    - Hlidac Statu (optional)

  ## Options

      --category CATEGORY   Test specific category only
      --adapter ADAPTER     Test specific adapter only
      --timeout MS          Request timeout (default: 30000)
      --max-concurrent N    Max parallel API calls (default: 4)
      --skip-rate-limited   Skip adapters that are rate limited

  ## Examples

      # Run all integration tests
      mix test.adapters.integration

      # Run Czech sources only (mostly free)
      mix test.adapters.integration --category czech

      # Run single adapter integration
      mix test.adapters.integration --adapter ares

      # Run with longer timeout
      mix test.adapters.integration --timeout 60000
  """

  use Mix.Task

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Test.Adapters.Integration.run(arg_1)
    result

    iex> Mix.Tasks.Test.Adapters.Integration.run(arg_2)
    result

    iex> Mix.Tasks.Test.Adapters.Integration.run(arg_3)
    result
  """
  def run(args) do
    {opts, _remaining, _} =
      OptionParser.parse(args,
        switches: [
          category: :string,
          adapter: :string,
          timeout: :integer,
          max_concurrent: :integer,
          skip_rate_limited: :boolean
        ]
      )

    # Verify environment
    check_environment()

    Mix.shell().info("""

    ========================================================
    OSINT ADAPTER INTEGRATION TESTS
    ========================================================
    WARNING: This will make REAL API calls!
    ========================================================
    Category: #{opts[:category] || "all"}
    Adapter: #{opts[:adapter] || "all"}
    Timeout: #{opts[:timeout] || 30_000}ms
    Max Concurrent: #{opts[:max_concurrent] || 4}
    ========================================================

    """)

    # Confirm before proceeding
    unless opts[:yes] do
      Mix.shell().info("Press Enter to continue or Ctrl+C to cancel...")
      IO.read(:line)
    end

    # Build test args
    test_args = build_test_args(opts)

    Mix.Task.run("test", test_args)
  end

  defp check_environment do
    required_vars = [
      {"HIBP_API_KEY", "Have I Been Pwned", false},
      {"SHODAN_API_KEY", "Shodan", false},
      {"VIRUSTOTAL_API_KEY", "VirusTotal", false}
    ]

    Mix.shell().info("\nEnvironment Check:")

    Enum.each(required_vars, fn {var, name, required} ->
      status =
        case System.get_env(var) do
          nil when required -> "[MISSING - REQUIRED]"
          nil -> "[not set]"
          _ -> "[OK]"
        end

      Mix.shell().info("  #{String.pad_trailing(name, 20)} #{status}")
    end)

    Mix.shell().info("")
  end

  defp build_test_args(opts) do
    base = [
      "apps/prismatic_osint_sources/test/",
      "--only",
      "integration",
      "--trace"
    ]

    base
    |> maybe_filter_category(opts)
    |> maybe_filter_adapter(opts)
    |> maybe_set_timeout(opts)
  end

  defp maybe_filter_category(args, opts) do
    case opts[:category] do
      nil -> args
      cat -> args ++ ["--only", "category:#{cat}"]
    end
  end

  defp maybe_filter_adapter(args, opts) do
    case opts[:adapter] do
      nil -> args
      adapter -> args ++ ["--only", "adapter:#{adapter}"]
    end
  end

  defp maybe_set_timeout(args, opts) do
    case opts[:timeout] do
      nil -> args
      timeout -> args ++ ["--timeout", to_string(timeout)]
    end
  end
end
