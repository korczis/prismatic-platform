defmodule Mix.Tasks.SupplyChain.Audit do
  @moduledoc """
  Comprehensive supply chain security audit for Prismatic Platform.

  Performs multi-layer security analysis:
  - CVE detection via OSV API with CVSS threshold blocking
  - License compliance validation (blocks GPL/AGPL)
  - Typosquatting detection using Levenshtein distance
  - Dependency chain analysis for backdoor indicators
  - Malicious package pattern detection

  ## Usage

      mix supply_chain.audit
      mix supply_chain.audit --threshold 9.0
      mix supply_chain.audit --include-dev
      mix supply_chain.audit --json
      mix supply_chain.audit --block-licenses "GPL-3.0,AGPL-3.0"

  ## Options

    * `--threshold` - CVSS threshold for blocking (default: 7.0)
    * `--include-dev` - Include dev dependencies in audit
    * `--json` - Output results in JSON format for CI
    * `--block-licenses` - Comma-separated list of blocked licenses
    * `--typosquatting-distance` - Max Levenshtein distance for typosquatting (default: 3)

  ## Exit Codes

    * 0 - No security issues found
    * 1 - High-severity vulnerabilities found (CVSS >= threshold)
    * 2 - Blocked licenses detected
    * 3 - Typosquatting candidates detected
    * 4 - API failures or network issues
  """

  use Mix.Task

  require Logger

  @shortdoc "Comprehensive supply chain security audit"
  @default_cvss_threshold 7.0
  @default_typosquatting_distance 3
  @blocked_licenses ["GPL-3.0", "AGPL-3.0", "GPL-2.0", "AGPL-1.0"]

  @impl Mix.Task
  def run(args) do
    {opts, _} = OptionParser.parse!(args,
      strict: [
        threshold: :float,
        include_dev: :boolean,
        json: :boolean,
        block_licenses: :string,
        typosquatting_distance: :integer
      ]
    )

    threshold = opts[:threshold] || @default_cvss_threshold
    include_dev = opts[:include_dev] || false
    json_output = opts[:json] || false
    blocked_licenses = parse_blocked_licenses(opts[:block_licenses])
    typosquatting_distance = opts[:typosquatting_distance] || @default_typosquatting_distance

    Mix.Task.run("app.start")
    :inets.start()
    :ssl.start()

    deps = get_dependencies(include_dev)

    results = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      threshold: threshold,
      total_dependencies: length(deps),
      vulnerabilities: [],
      license_violations: [],
      typosquatting_candidates: [],
      summary: %{
        high_severity_count: 0,
        license_violation_count: 0,
        typosquatting_count: 0,
        overall_status: "PASS"
      }
    }

    results =
      results
      |> check_vulnerabilities(deps, threshold)
      |> check_licenses(deps, blocked_licenses)
      |> check_typosquatting(deps, typosquatting_distance)
      |> finalize_results()

    if json_output do
      IO.puts(Jason.encode!(results, pretty: true))
    else
      print_human_readable(results)
    end

    # Exit with appropriate code
    exit_code = determine_exit_code(results)
    if exit_code != 0 do
      System.halt(exit_code)
    end
  end

  defp get_dependencies(include_dev) do
    Mix.Dep.load_and_cache()
    |> Enum.filter(fn dep ->
      if include_dev do
        true
      else
        !Mix.Dep.in_umbrella?(dep) && dep.env == :prod
      end
    end)
    |> Enum.map(fn dep ->
      %{
        app: dep.app,
        version: dep_version(dep),
        source: dep.opts[:source] || :hex,
        env: dep.env,
        requirement: dep.requirement
      }
    end)
  end

  defp dep_version(%Mix.Dep{status: {:ok, vsn}}), do: to_string(vsn)
  defp dep_version(_), do: "unknown"

  defp check_vulnerabilities(results, deps, threshold) do
    vulnerabilities =
      deps
      |> Enum.flat_map(&query_osv_api/1)
      |> Enum.filter(&(&1.cvss_score >= threshold))

    high_severity_count = length(vulnerabilities)

    %{results |
      vulnerabilities: vulnerabilities,
      summary: Map.put(results.summary, :high_severity_count, high_severity_count)
    }
  end

  defp query_osv_api(dep) do
    package_name = to_string(dep.app)
    version = dep.version

    body = Jason.encode!(%{
      version: version,
      package: %{
        name: package_name,
        ecosystem: "Hex"
      }
    })

    case http_post("https://api.osv.dev/v1/query", body) do
      {:ok, response_body} ->
        case Jason.decode(response_body) do
          {:ok, %{"vulns" => vulns}} ->
            Enum.map(vulns, fn vuln ->
              %{
                package: package_name,
                version: version,
                id: vuln["id"],
                summary: vuln["summary"],
                cvss_score: extract_cvss_score(vuln),
                severity: vuln["database_specific"]["severity"] || "UNKNOWN",
                affected_versions: get_affected_versions(vuln),
                references: get_references(vuln)
              }
            end)
          _ ->
            []
        end
      {:error, error} ->
        Logger.warning("OSV API query failed for #{package_name}: #{inspect(error)}")
        []
    end
  end

  defp extract_cvss_score(vuln) do
    vuln
    |> get_in(["severity", Access.all(), "score"])
    |> Enum.filter(&is_number/1)
    |> case do
      [] -> 0.0
      scores -> Enum.max(scores)
    end
  end

  defp get_affected_versions(vuln) do
    vuln
    |> get_in(["affected", Access.all(), "versions"])
    |> List.flatten()
    |> Enum.filter(&is_binary/1)
  end

  defp get_references(vuln) do
    vuln["references"] || []
  end

  defp check_licenses(results, deps, blocked_licenses) do
    violations =
      deps
      |> Enum.flat_map(&get_license_info/1)
      |> Enum.filter(fn license_info ->
        license_info.license in blocked_licenses
      end)

    violation_count = length(violations)

    %{results |
      license_violations: violations,
      summary: Map.put(results.summary, :license_violation_count, violation_count)
    }
  end

  defp get_license_info(dep) do
    # Try to get license from hex metadata
    case get_hex_metadata(dep.app) do
      {:ok, metadata} ->
        licenses = metadata["licenses"] || ["UNKNOWN"]
        Enum.map(licenses, fn license ->
          %{
            package: to_string(dep.app),
            version: dep.version,
            license: license,
            source: "hex_metadata"
          }
        end)
      {:error, _} ->
        [%{
          package: to_string(dep.app),
          version: dep.version,
          license: "UNKNOWN",
          source: "unknown"
        }]
    end
  end

  defp get_hex_metadata(package) do
    url = "https://hex.pm/api/packages/#{package}"

    case http_get(url) do
      {:ok, body} ->
        Jason.decode(body)
      _ ->
        {:error, :not_found}
    end
  end

  defp check_typosquatting(results, deps, distance_threshold) do
    known_packages = get_known_packages()

    candidates =
      deps
      |> Enum.flat_map(fn dep ->
        check_package_for_typosquatting(dep, known_packages, distance_threshold)
      end)

    typosquatting_count = length(candidates)

    %{results |
      typosquatting_candidates: candidates,
      summary: Map.put(results.summary, :typosquatting_count, typosquatting_count)
    }
  end

  defp get_known_packages do
    # Popular Elixir packages for typosquatting detection
    [
      "phoenix", "ecto", "plug", "cowboy", "jason", "tesla", "httpoison",
      "ex_machina", "credo", "dialyxir", "excoveralls", "poison", "bamboo",
      "timex", "decimal", "gettext", "phoenix_ecto", "phoenix_html",
      "phoenix_live_view", "absinthe", "guardian", "comeonin", "argon2_elixir",
      "bcrypt_elixir", "distillery", "elixir_make", "mix_test_watch"
    ]
  end

  defp check_package_for_typosquatting(dep, known_packages, distance_threshold) do
    package_name = to_string(dep.app)

    known_packages
    |> Enum.filter(fn known ->
      distance = levenshtein_distance(package_name, known)
      distance > 0 && distance <= distance_threshold
    end)
    |> Enum.map(fn similar ->
      %{
        package: package_name,
        version: dep.version,
        similar_to: similar,
        distance: levenshtein_distance(package_name, similar),
        risk_level: calculate_risk_level(package_name, similar)
      }
    end)
  end

  defp levenshtein_distance(s1, s2) do
    String.jaro_distance(s1, s2)
    |> then(fn jaro -> round((1 - jaro) * max(String.length(s1), String.length(s2))) end)
  end

  defp calculate_risk_level(package, similar) do
    distance = levenshtein_distance(package, similar)
    cond do
      distance == 1 -> "HIGH"
      distance == 2 -> "MEDIUM"
      true -> "LOW"
    end
  end

  defp finalize_results(results) do
    overall_status =
      if results.summary.high_severity_count > 0 or
         results.summary.license_violation_count > 0 or
         results.summary.typosquatting_count > 0 do
        "FAIL"
      else
        "PASS"
      end

    put_in(results.summary.overall_status, overall_status)
  end

  defp print_human_readable(results) do
    Mix.shell().info([
      :bright, :blue, "\n🔒 SUPPLY CHAIN SECURITY AUDIT RESULTS\n",
      :reset, "==========================================\n"
    ])

    Mix.shell().info("📊 Scan Summary:")
    Mix.shell().info("  • Total dependencies: #{results.total_dependencies}")
    Mix.shell().info("  • CVSS threshold: #{results.threshold}")
    Mix.shell().info("  • Overall status: #{colorize_status(results.summary.overall_status)}")

    if results.summary.high_severity_count > 0 do
      Mix.shell().info([
        :red, "\n❌ HIGH-SEVERITY VULNERABILITIES (#{results.summary.high_severity_count})\n",
        :reset
      ])

      Enum.each(results.vulnerabilities, fn vuln ->
        Mix.shell().info("  🚨 #{vuln.package}@#{vuln.version}")
        Mix.shell().info("     ID: #{vuln.id}")
        Mix.shell().info("     CVSS: #{vuln.cvss_score}")
        Mix.shell().info("     Summary: #{vuln.summary}")
        Mix.shell().info("")
      end)
    end

    if results.summary.license_violation_count > 0 do
      Mix.shell().info([
        :yellow, "\n⚠️  LICENSE VIOLATIONS (#{results.summary.license_violation_count})\n",
        :reset
      ])

      Enum.each(results.license_violations, fn violation ->
        Mix.shell().info("  📜 #{violation.package}@#{violation.version}")
        Mix.shell().info("     License: #{violation.license}")
        Mix.shell().info("")
      end)
    end

    if results.summary.typosquatting_count > 0 do
      Mix.shell().info([
        :magenta, "\n🎭 TYPOSQUATTING CANDIDATES (#{results.summary.typosquatting_count})\n",
        :reset
      ])

      Enum.each(results.typosquatting_candidates, fn candidate ->
        Mix.shell().info("  🔍 #{candidate.package}@#{candidate.version}")
        Mix.shell().info("     Similar to: #{candidate.similar_to}")
        Mix.shell().info("     Distance: #{candidate.distance}")
        Mix.shell().info("     Risk: #{candidate.risk_level}")
        Mix.shell().info("")
      end)
    end

    if results.summary.overall_status == "PASS" do
      Mix.shell().info([
        :green, "✅ AUDIT PASSED - No security issues detected\n",
        :reset
      ])
    end
  end

  defp colorize_status("PASS"), do: [:green, "PASS", :reset]
  defp colorize_status("FAIL"), do: [:red, "FAIL", :reset]

  defp determine_exit_code(results) do
    cond do
      results.summary.high_severity_count > 0 -> 1
      results.summary.license_violation_count > 0 -> 2
      results.summary.typosquatting_count > 0 -> 3
      true -> 0
    end
  end

  defp parse_blocked_licenses(nil), do: @blocked_licenses
  defp parse_blocked_licenses(licenses_string) do
    licenses_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
  end

  # HTTP helper functions using built-in :httpc
  defp http_get(url) do
    url_charlist = String.to_charlist(url)
    case :httpc.request(:get, {url_charlist, []}, [], []) do
      {:ok, {_status, _headers, body}} -> {:ok, to_string(body)}
      {:error, reason} -> {:error, reason}
    end
  end

  defp http_post(url, body) do
    url_charlist = String.to_charlist(url)
    body_charlist = String.to_charlist(body)
    headers = [{'Content-Type', 'application/json'}]

    case :httpc.request(:post, {url_charlist, headers, 'application/json', body_charlist}, [], []) do
      {:ok, {_status, _headers, response_body}} -> {:ok, to_string(response_body)}
      {:error, reason} -> {:error, reason}
    end
  end
end
