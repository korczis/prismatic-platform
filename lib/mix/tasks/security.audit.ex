defmodule Mix.Tasks.Security.Audit do
  @moduledoc """
  Comprehensive security audit combining multiple security tools.

  This task runs a full security audit including:
  - Sobelow static analysis
  - Mix audit (dependency vulnerabilities)
  - Hex audit (package security)
  - Configuration secrets scan

  ## Usage

      # Run full security audit
      mix security.audit

      # Run with JSON report
      mix security.audit --format json

      # Save comprehensive report
      mix security.audit --output .aiad/reports/security-audit.json

      # Run in CI mode (strict enforcement)
      mix security.audit --ci

  ## Exit Codes

  - 0: All security checks passed
  - 1: Low/medium severity findings
  - 2: High severity findings
  - 3: Critical severity findings
  """

  use Mix.Task

  @shortdoc "Run comprehensive security audit (Sobelow + dependencies)"

  @requirements ["app.config"]

  @impl Mix.Task
  @spec run(list()) :: :ok | no_return()
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          format: :string,
          output: :string,
          ci: :boolean,
          verbose: :boolean,
          json: :boolean,
          skip_deps: :boolean,
          skip_sobelow: :boolean
        ],
        aliases: [
          f: :format,
          o: :output,
          v: :verbose,
          j: :json
        ]
      )

    opts =
      if Keyword.get(opts, :json, false),
        do: Keyword.put(opts, :format, "json"),
        else: opts

    Mix.shell().info("")
    Mix.shell().info("=" |> String.duplicate(70))
    Mix.shell().info("ARCHER SUPREME SECURITY AUDIT")
    Mix.shell().info("=" |> String.duplicate(70))
    Mix.shell().info("Comprehensive security analysis")
    Mix.shell().info("Doctrine: NO MERCY, NO DOUBTS")
    Mix.shell().info("=" |> String.duplicate(70))
    Mix.shell().info("")

    start_time = System.monotonic_time(:millisecond)

    results = %{
      sobelow: unless(opts[:skip_sobelow], do: run_sobelow_audit(opts), else: :skipped),
      mix_audit: unless(opts[:skip_deps], do: run_mix_audit(opts), else: :skipped),
      hex_audit: unless(opts[:skip_deps], do: run_hex_audit(opts), else: :skipped),
      secrets_scan: run_secrets_scan(opts),
      rate_limiting: run_rate_limiting_validation(opts)
    }

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    # Aggregate results
    aggregate = aggregate_results(results)

    # Display summary
    display_summary(results, aggregate, duration, opts)

    # Save report if requested
    if opts[:output] do
      save_audit_report(results, aggregate, duration, opts)
    end

    # Determine exit code
    exit_code = determine_exit_code(aggregate, opts)

    if exit_code != 0 do
      Mix.shell().error("")
      Mix.shell().error("SECURITY AUDIT FAILED (exit code: #{exit_code})")
      exit({:shutdown, exit_code})
    else
      Mix.shell().info("")
      Mix.shell().info("SECURITY AUDIT PASSED")
    end

    :ok
  end

  # ---------------------------------------------------------------------------
  # Sobelow Audit
  # ---------------------------------------------------------------------------

  @spec run_sobelow_audit(keyword()) :: map()
  defp run_sobelow_audit(_opts) do
    Mix.shell().info("Running Sobelow static analysis...")

    {output, exit_code} = System.cmd("mix", ["sobelow", "--config", "--format", "json"],
      stderr_to_stdout: true
    )

    findings = parse_sobelow_output(output)

    %{
      tool: "sobelow",
      exit_code: exit_code,
      findings: findings,
      count: length(findings),
      passed: exit_code == 0
    }
  end

  @spec parse_sobelow_output(String.t()) :: list()
  defp parse_sobelow_output(output) do
    case Jason.decode(output) do
      {:ok, %{"findings" => findings}} -> findings
      {:ok, findings} when is_list(findings) -> findings
      _ -> []
    end
  end

  # ---------------------------------------------------------------------------
  # Mix Audit
  # ---------------------------------------------------------------------------

  @spec run_mix_audit(keyword()) :: map()
  defp run_mix_audit(_opts) do
    Mix.shell().info("Running Mix dependency audit...")

    {output, exit_code} = System.cmd("mix", ["deps.audit"],
      stderr_to_stdout: true
    )

    vulnerabilities = parse_mix_audit_output(output)

    %{
      tool: "mix_audit",
      exit_code: exit_code,
      vulnerabilities: vulnerabilities,
      count: length(vulnerabilities),
      passed: exit_code == 0
    }
  end

  @spec parse_mix_audit_output(String.t()) :: list()
  defp parse_mix_audit_output(output) do
    # Parse mix_audit output format
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "Vulnerability"))
    |> Enum.map(&String.trim/1)
  end

  # ---------------------------------------------------------------------------
  # Hex Audit
  # ---------------------------------------------------------------------------

  @spec run_hex_audit(keyword()) :: map()
  defp run_hex_audit(_opts) do
    Mix.shell().info("Running Hex package audit...")

    {output, exit_code} = System.cmd("mix", ["hex.audit"],
      stderr_to_stdout: true
    )

    issues = parse_hex_audit_output(output)

    %{
      tool: "hex_audit",
      exit_code: exit_code,
      issues: issues,
      count: length(issues),
      passed: exit_code == 0
    }
  end

  @spec parse_hex_audit_output(String.t()) :: list()
  defp parse_hex_audit_output(output) do
    if String.contains?(output, "All dependencies are up to date") do
      []
    else
      output
      |> String.split("\n")
      |> Enum.filter(&String.contains?(&1, "retired"))
      |> Enum.map(&String.trim/1)
    end
  end

  # ---------------------------------------------------------------------------
  # Secrets Scan
  # ---------------------------------------------------------------------------

  @spec run_secrets_scan(keyword()) :: map()
  defp run_secrets_scan(_opts) do
    Mix.shell().info("Scanning for exposed secrets...")

    # Patterns that indicate potential secrets
    secret_patterns = [
      {~r/api[_-]?key\s*[=:]\s*["'][^"']+["']/i, "API Key"},
      {~r/secret[_-]?key\s*[=:]\s*["'][^"']+["']/i, "Secret Key"},
      {~r/password\s*[=:]\s*["'][^"']+["']/i, "Password"},
      {~r/aws[_-]?access[_-]?key/i, "AWS Access Key"},
      {~r/aws[_-]?secret/i, "AWS Secret"},
      {~r/private[_-]?key/i, "Private Key"},
      {~r/-----BEGIN\s+(RSA\s+)?PRIVATE\s+KEY-----/, "Private Key Block"}
    ]

    # Files to scan (excluding test fixtures and examples)
    files = Path.wildcard("apps/*/lib/**/*.{ex,exs}")
            ++ Path.wildcard("apps/*/config/**/*.{ex,exs}")
            ++ Path.wildcard("config/**/*.{ex,exs}")

    findings = Enum.flat_map(files, fn file ->
      content = File.read!(file)
      Enum.flat_map(secret_patterns, fn {pattern, type} ->
        if Regex.match?(pattern, content) do
          lines = find_matching_lines(content, pattern)
          Enum.map(lines, fn line_num ->
            %{file: file, line: line_num, type: type}
          end)
        else
          []
        end
      end)
    end)

    # Filter out false positives (env vars, config references)
    filtered = Enum.reject(findings, fn finding ->
      file_content = File.read!(finding.file)
      lines = String.split(file_content, "\n")
      line = Enum.at(lines, finding.line - 1, "")

      # Exclude System.get_env patterns
      String.contains?(line, "System.get_env") or
      String.contains?(line, "System.fetch_env") or
      String.contains?(line, "${") or
      String.contains?(line, "ENV[")
    end)

    %{
      tool: "secrets_scan",
      findings: filtered,
      count: length(filtered),
      passed: Enum.empty?(filtered)
    }
  end

  @spec find_matching_lines(String.t(), Regex.t()) :: list(pos_integer())
  defp find_matching_lines(content, pattern) do
    content
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.filter(fn {line, _} -> Regex.match?(pattern, line) end)
    |> Enum.map(fn {_, line_num} -> line_num end)
  end

  # ---------------------------------------------------------------------------
  # Rate Limiting Validation
  # ---------------------------------------------------------------------------

  @spec run_rate_limiting_validation(keyword()) :: map()
  defp run_rate_limiting_validation(_opts) do
    Mix.shell().info("Validating rate limiting configuration...")

    findings = []

    # Check 1: Rate limiter module exists
    findings =
      if Code.ensure_loaded?(PrismaticPerimeter.Security.RateLimiter) or
           Code.ensure_loaded?(PrismaticCore.Auth.RateLimiter) do
        findings
      else
        [%{type: "missing_module", detail: "No rate limiter module found"} | findings]
      end

    # Check 2: Router files have rate limiting plugs for API routes
    router_files = Path.wildcard("apps/*/lib/**/*router*.ex")

    api_routes_without_rate_limit =
      Enum.flat_map(router_files, fn file ->
        content = File.read!(file)

        if String.contains?(content, "pipe_through") and String.contains?(content, ":api") and
             not String.contains?(content, "rate_limit") do
          [%{type: "missing_plug", detail: "API routes in #{file} lack rate limiting plug"}]
        else
          []
        end
      end)

    findings = findings ++ api_routes_without_rate_limit

    # Check 3: Rate limit config exists in endpoint or config
    config_files =
      Path.wildcard("config/*.exs") ++ Path.wildcard("apps/*/config/*.exs")

    has_rate_config =
      Enum.any?(config_files, fn file ->
        content = File.read!(file)
        String.contains?(content, "rate_limit") or String.contains?(content, "throttle")
      end)

    findings =
      if has_rate_config do
        findings
      else
        [%{type: "missing_config", detail: "No rate limiting configuration found"} | findings]
      end

    %{
      tool: "rate_limiting",
      findings: findings,
      count: length(findings),
      passed: Enum.empty?(findings)
    }
  end

  # ---------------------------------------------------------------------------
  # Aggregation
  # ---------------------------------------------------------------------------

  @spec aggregate_results(map()) :: map()
  defp aggregate_results(results) do
    total_findings = Enum.reduce(results, 0, fn
      {_, :skipped}, acc -> acc
      {_, result}, acc -> acc + Map.get(result, :count, 0)
    end)

    all_passed = Enum.all?(results, fn
      {_, :skipped} -> true
      {_, result} -> result.passed
    end)

    critical_count = count_severity(results, :critical)
    high_count = count_severity(results, :high)

    %{
      total_findings: total_findings,
      all_passed: all_passed,
      critical_count: critical_count,
      high_count: high_count
    }
  end

  @spec count_severity(map(), atom()) :: non_neg_integer()
  defp count_severity(results, severity) do
    case results[:sobelow] do
      :skipped -> 0
      %{findings: findings} ->
        Enum.count(findings, fn f ->
          type = Map.get(f, "type", "") || Map.get(f, :type, "")
          case severity do
            :critical -> String.contains?(type, "RCE") or String.contains?(type, "SQL") or String.contains?(type, "Traversal")
            :high -> String.contains?(type, "XSS") or String.contains?(type, "CSRF")
            _ -> false
          end
        end)
      _ -> 0
    end
  end

  # ---------------------------------------------------------------------------
  # Display
  # ---------------------------------------------------------------------------

  @spec display_summary(map(), map(), non_neg_integer(), keyword()) :: :ok
  defp display_summary(results, aggregate, duration, _opts) do
    Mix.shell().info("")
    Mix.shell().info("-" |> String.duplicate(70))
    Mix.shell().info("SECURITY AUDIT SUMMARY")
    Mix.shell().info("-" |> String.duplicate(70))
    Mix.shell().info("")

    # Individual tool results
    Enum.each(results, fn {tool, result} ->
      case result do
        :skipped ->
          Mix.shell().info("  #{tool}: SKIPPED")
        %{passed: true, count: count} ->
          Mix.shell().info("  #{tool}: PASSED (#{count} findings)")
        %{passed: false, count: count} ->
          Mix.shell().error("  #{tool}: FAILED (#{count} findings)")
      end
    end)

    Mix.shell().info("")
    Mix.shell().info("Aggregate:")
    Mix.shell().info("  Total findings: #{aggregate.total_findings}")
    Mix.shell().info("  Critical: #{aggregate.critical_count}")
    Mix.shell().info("  High: #{aggregate.high_count}")
    Mix.shell().info("  Duration: #{duration}ms")
    Mix.shell().info("")

    if aggregate.all_passed do
      Mix.shell().info("Overall: PASSED")
    else
      Mix.shell().error("Overall: FAILED")
    end
  end

  # ---------------------------------------------------------------------------
  # Report
  # ---------------------------------------------------------------------------

  @spec save_audit_report(map(), map(), non_neg_integer(), keyword()) :: :ok
  defp save_audit_report(results, aggregate, duration, opts) do
    output_path = opts[:output]
    output_path |> Path.dirname() |> File.mkdir_p!()

    report = %{
      "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      "duration_ms" => duration,
      "aggregate" => %{
        "total_findings" => aggregate.total_findings,
        "all_passed" => aggregate.all_passed,
        "critical_count" => aggregate.critical_count,
        "high_count" => aggregate.high_count
      },
      "tools" => Enum.into(results, %{}, fn
        {tool, :skipped} -> {tool, %{"status" => "skipped"}}
        {tool, result} -> {tool, Map.drop(result, [:tool])}
      end),
      "platform" => "prismatic",
      "doctrine" => "NO_MERCY_NO_DOUBTS"
    }

    File.write!(output_path, Jason.encode!(report, pretty: true))
    Mix.shell().info("Audit report saved to: #{output_path}")
  end

  # ---------------------------------------------------------------------------
  # Exit Code
  # ---------------------------------------------------------------------------

  @spec determine_exit_code(map(), keyword()) :: 0 | 1 | 2 | 3
  defp determine_exit_code(aggregate, opts) do
    cond do
      aggregate.critical_count > 0 -> 3
      aggregate.high_count > 0 and opts[:ci] -> 2
      not aggregate.all_passed and opts[:ci] -> 1
      not aggregate.all_passed -> 0  # Warn but don't block in normal mode
      true -> 0
    end
  end
end
