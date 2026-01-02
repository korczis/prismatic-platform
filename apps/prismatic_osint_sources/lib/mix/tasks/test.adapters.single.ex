defmodule Mix.Tasks.Test.Adapters.Single do
  @shortdoc "Run tests for a single OSINT adapter"
  @moduledoc """
  Run tests for a specific OSINT adapter.

  ## Usage

      mix test.adapters.single ares
      mix test.adapters.single hibp
      mix test.adapters.single shodan --integration

  ## Options

      --integration    Run integration tests (live API)
      --verbose        Verbose output
      --timeout MS     Test timeout in milliseconds

  ## Examples

      # Run ARES unit tests
      mix test.adapters.single ares

      # Run Shodan with live API
      mix test.adapters.single shodan --integration

      # Run VirusTotal with extended timeout
      mix test.adapters.single virustotal --timeout 120000

  ## Available Adapters

  ### Czech (28)
  ares, cedr, cnb, commercial_register, court_cases, ctu, cuzk,
  datove_schranky, dph, eru, executors, hlidac_statu, isir, isvs,
  justice, ml_intelligence, nespolehlivy_platce, or_registry,
  registr_smluv, rejstrik_firem, res, rzp, smart_router, sukl,
  szif, uohs, verejne_zakazky, commercial_register_fallback

  ### Global (84)
  hibp, shodan, virustotal, censys, hunter, dehashed, clearbit,
  crunchbase, and 76 more...

  ### EU (1)
  ebr

  ### UK (1)
  companies_house

  ### US (1)
  sec_edgar

  ### Sanctions (3)
  eu_sanctions, un_sanctions, ofac

  ### Universal (2)
  email_intelligence, email_intelligence_rate_limited
  """

  use Mix.Task

  @adapter_paths %{
    # Czech adapters
    "ares" => "apps/prismatic_osint_sources/test/adapters/czech/ares_test.exs",
    "cedr" => "apps/prismatic_osint_sources/test/adapters/czech/cedr_test.exs",
    "cnb" => "apps/prismatic_osint_sources/test/adapters/czech/cnb_test.exs",
    "commercial_register" =>
      "apps/prismatic_osint_sources/test/adapters/czech/commercial_register_test.exs",
    "court_cases" => "apps/prismatic_osint_sources/test/adapters/czech/court_cases_test.exs",
    "ctu" => "apps/prismatic_osint_sources/test/adapters/czech/ctu_test.exs",
    "executors" => "apps/prismatic_osint_sources/test/adapters/czech/executors_test.exs",
    "isir" => "apps/prismatic_osint_sources/test/adapters/czech/isir_test.exs",
    "justice" => "apps/prismatic_osint_sources/test/adapters/czech/justice_test.exs",
    "ml_intelligence" =>
      "apps/prismatic_osint_sources/test/adapters/czech/ml_intelligence_test.exs",
    "registr_smluv" => "apps/prismatic_osint_sources/test/adapters/czech/registr_smluv_test.exs",
    "sukl" => "apps/prismatic_osint_sources/test/adapters/czech/sukl_test.exs",
    "uohs" => "apps/prismatic_osint_sources/test/adapters/czech/uohs_test.exs",
    "eru" => "apps/prismatic_osint_sources/test/adapters/czech/eru_test.exs",
    # Global adapters
    "hibp" => "apps/prismatic_osint_sources/test/adapters/global/hibp_test.exs",
    "shodan" => "apps/prismatic_osint_sources/test/adapters/global/shodan_test.exs",
    "virustotal" => "apps/prismatic_osint_sources/test/adapters/global/virustotal_test.exs",
    "censys" => "apps/prismatic_osint_sources/test/adapters/global/censys_test.exs",
    # EU adapters
    "ebr" => "apps/prismatic_osint_sources/test/adapters/eu/ebr_test.exs",
    # UK adapters
    "companies_house" => "apps/prismatic_osint_sources/test/adapters/uk/companies_house_test.exs",
    # Universal adapters
    "email_intelligence" =>
      "apps/prismatic_osint_sources/test/adapters/universal/email_intelligence_test.exs"
  }

  @impl Mix.Task
  @spec run(term()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Test.Adapters.Single.run(arg_1)
    result

    iex> Mix.Tasks.Test.Adapters.Single.run(arg_2)
    result

    iex> Mix.Tasks.Test.Adapters.Single.run(arg_3)
    result
  """
  def run([]) do
    Mix.shell().error("""

    Error: Adapter name required

    Usage: mix test.adapters.single <adapter_name>

    Example: mix test.adapters.single ares

    """)
  end

  def run([adapter_name | rest]) do
    adapter = String.downcase(adapter_name)

    # Try to find the test file
    test_path = find_test_path(adapter)

    unless test_path do
      Mix.shell().error("""

      Error: Test file not found for adapter '#{adapter}'

      Try running: mix test.adapters --list
      to see available adapters.

      """)

      System.halt(1)
    end

    Mix.shell().info("""

    ========================================================
    OSINT ADAPTER TEST: #{String.upcase(adapter)}
    ========================================================
    Test File: #{test_path}
    ========================================================

    """)

    args =
      [test_path, "--trace"]
      |> maybe_add_options(rest)

    Mix.Task.run("test", args)
  end

  defp find_test_path(adapter) do
    # First check explicit mapping
    case Map.get(@adapter_paths, adapter) do
      nil ->
        # Try to find by pattern
        find_test_by_pattern(adapter)

      path ->
        if File.exists?(path), do: path, else: nil
    end
  end

  defp find_test_by_pattern(adapter) do
    patterns = [
      "apps/prismatic_osint_sources/test/adapters/**/#{adapter}_test.exs",
      "apps/prismatic_osint_sources/test/**/#{adapter}_test.exs"
    ]

    patterns
    |> Enum.flat_map(&Path.wildcard/1)
    |> List.first()
  end

  defp maybe_add_options(args, rest) do
    args
    |> maybe_add_integration(rest)
    |> maybe_add_verbose(rest)
    |> maybe_add_timeout(rest)
  end

  defp maybe_add_integration(args, rest) do
    if "--integration" in rest do
      args ++ ["--only", "integration"]
    else
      args
    end
  end

  defp maybe_add_verbose(args, rest) do
    if "--verbose" in rest do
      args ++ ["--trace"]
    else
      args
    end
  end

  defp maybe_add_timeout(args, rest) do
    case Enum.find_index(rest, &(&1 == "--timeout")) do
      nil ->
        args

      idx ->
        timeout = Enum.at(rest, idx + 1)
        args ++ ["--timeout", timeout]
    end
  end
end
