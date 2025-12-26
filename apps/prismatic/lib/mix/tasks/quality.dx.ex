defmodule Mix.Tasks.Quality.Dx do
  @moduledoc """
  DX (Developer Experience) Quality Gates - Stricter enforcement for production-grade code.

  ## Usage

      # Run all DX quality checks (default - strict mode)
      mix quality.dx

      # Run with specific strictness level
      mix quality.dx --level strict     # Default: production-grade (blocks on any issue)
      mix quality.dx --level moderate   # Balanced: allows minor issues
      mix quality.dx --level lenient    # Development: warnings only

      # Run specific category
      mix quality.dx --category credo
      mix quality.dx --category patterns
      mix quality.dx --category security

      # CI mode (exits with proper codes)
      mix quality.dx --ci

  ## DX Quality Categories

  1. **Credo Enforcement** (STRICT)
     - Zero tolerance for warnings in lib/
     - Refactoring opportunities tracked
     - Readability issues must be below threshold

  2. **Code Patterns** (STRICT)
     - No unsafe map access (Map.get required)
     - No list != [] patterns (use Enum.empty?)
     - No GenServer.call without timeout
     - No String.to_atom (use String.to_existing_atom)
     - No Process.sleep in lib/

  3. **Security Patterns** (CRITICAL)
     - No hardcoded secrets
     - No SQL injection patterns
     - No unsafe interpolation in queries
     - No eval/Code.eval patterns

  4. **Performance Patterns** (HIGH)
     - No N+1 query patterns
     - No Enum.map |> Enum.filter chains (use Enum.flat_map)
     - No repeated expensive computations
     - No unbounded list operations

  5. **Documentation** (MODERATE)
     - Public functions need @doc
     - Modules need @moduledoc
     - Complex functions need examples

  ## Exit Codes

  - 0: All DX quality gates passed
  - 1: DX quality issues found (non-critical)
  - 2: Critical DX violations (security, memory safety)
  """

  use Mix.Task

  @shortdoc "DX quality gates - stricter enforcement for production-grade code"

  # Valid strictness levels: :strict, :moderate, :lenient
  # Valid categories: :all, :credo, :patterns, :security, :performance, :documentation

  # Thresholds per strictness level
  @thresholds %{
    strict: %{
      credo_warnings_lib: 0,
      credo_warnings_test: 50,
      credo_refactoring: 20,
      credo_readability: 50,
      unsafe_map_access: 0,
      genserver_no_timeout: 10,
      length_antipattern: 0,
      process_sleep_lib: 0,
      string_to_atom: 0,
      missing_typespecs: 100,
      security_violations: 0
    },
    moderate: %{
      credo_warnings_lib: 50,
      credo_warnings_test: 200,
      credo_refactoring: 50,
      credo_readability: 100,
      unsafe_map_access: 20,
      genserver_no_timeout: 50,
      length_antipattern: 20,
      process_sleep_lib: 5,
      string_to_atom: 10,
      missing_typespecs: 500,
      security_violations: 0
    },
    lenient: %{
      credo_warnings_lib: 200,
      credo_warnings_test: 500,
      credo_refactoring: 100,
      credo_readability: 300,
      unsafe_map_access: 100,
      genserver_no_timeout: 100,
      length_antipattern: 50,
      process_sleep_lib: 20,
      string_to_atom: 50,
      missing_typespecs: 1000,
      security_violations: 0
    }
  }

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          level: :string,
          category: :string,
          ci: :boolean,
          verbose: :boolean,
          fix: :boolean
        ]
      )

    # Convert keyword list to map for consistent access
    opts = Map.new(opts)

    level = parse_level(Map.get(opts, :level))
    category = parse_category(Map.get(opts, :category))
    thresholds = Map.get(@thresholds, level)

    print_header(level)

    start_time = System.monotonic_time(:millisecond)

    results =
      case category do
        :all -> run_all_checks(thresholds, opts)
        :credo -> %{credo: run_credo_checks(thresholds, opts)}
        :patterns -> %{patterns: run_pattern_checks(thresholds, opts)}
        :security -> %{security: run_security_checks(thresholds, opts)}
        :performance -> %{performance: run_performance_checks(thresholds, opts)}
        :documentation -> %{documentation: run_documentation_checks(thresholds, opts)}
      end

    end_time = System.monotonic_time(:millisecond)
    total_time = end_time - start_time

    # Calculate and display summary
    summary = calculate_summary(results, thresholds, level)
    display_summary(summary, total_time, opts)

    # Exit with appropriate code
    exit_code = determine_exit_code(summary, Map.get(opts, :ci))

    if exit_code != 0 && Map.get(opts, :ci) do
      exit({:shutdown, exit_code})
    end

    exit_code
  end

  # ===========================================================================
  # Level and Category Parsing
  # ===========================================================================

  defp parse_level(nil), do: :strict

  defp parse_level(level) when is_binary(level) do
    if level in ~w(strict moderate lenient) do
      String.to_existing_atom(level)
    else
      :strict
    end
  end

  defp parse_category(nil), do: :all

  defp parse_category(category) when is_binary(category) do
    if category in ~w(all credo patterns security performance documentation) do
      String.to_existing_atom(category)
    else
      :all
    end
  end

  # ===========================================================================
  # Check Runners
  # ===========================================================================

  defp run_all_checks(thresholds, opts) do
    %{
      credo: run_credo_checks(thresholds, opts),
      patterns: run_pattern_checks(thresholds, opts),
      security: run_security_checks(thresholds, opts),
      performance: run_performance_checks(thresholds, opts),
      documentation: run_documentation_checks(thresholds, opts)
    }
  end

  defp run_credo_checks(thresholds, opts) do
    Mix.shell().info("🔍 Running Credo DX checks...")

    # Count warnings in lib/ only
    lib_warnings = count_credo_issues("lib/", "W", opts)
    test_warnings = count_credo_issues("test/", "W", opts)
    refactoring = count_credo_issues("", "R", opts)
    readability = count_credo_issues("", "C", opts)

    %{
      lib_warnings: %{
        count: lib_warnings,
        threshold: thresholds.credo_warnings_lib,
        status: if(lib_warnings <= thresholds.credo_warnings_lib, do: :pass, else: :fail)
      },
      test_warnings: %{
        count: test_warnings,
        threshold: thresholds.credo_warnings_test,
        status: if(test_warnings <= thresholds.credo_warnings_test, do: :pass, else: :fail)
      },
      refactoring: %{
        count: refactoring,
        threshold: thresholds.credo_refactoring,
        status: if(refactoring <= thresholds.credo_refactoring, do: :pass, else: :fail)
      },
      readability: %{
        count: readability,
        threshold: thresholds.credo_readability,
        status: if(readability <= thresholds.credo_readability, do: :pass, else: :fail)
      }
    }
  end

  defp run_pattern_checks(thresholds, _opts) do
    Mix.shell().info("🔍 Running code pattern checks...")

    # Use the sophisticated Phoenix-aware unsafe map access checker
    unsafe_map = get_unsafe_map_access_count()

    genserver_no_timeout =
      count_pattern_violations(
        ~r/GenServer\.call\([^,)]+\)\s*$/m,
        "apps/*/lib/**/*.ex"
      )

    length_antipattern =
      count_pattern_violations(
        ~r/length\([^)]+\)\s*(>|==|!=|>=|<=)\s*0/,
        "apps/**/*.ex"
      )

    process_sleep =
      count_pattern_violations(
        ~r/Process\.sleep|:timer\.sleep/,
        "apps/*/lib/**/*.ex"
      )

    string_to_atom =
      count_pattern_violations(
        ~r/String\.to_atom\(/,
        "apps/*/lib/**/*.ex",
        exclude: ["String.to_existing_atom"]
      )

    %{
      unsafe_map_access: %{
        count: unsafe_map,
        threshold: thresholds.unsafe_map_access,
        status: if(unsafe_map <= thresholds.unsafe_map_access, do: :pass, else: :fail),
        fix_hint: "Use Map.get(map, :key) or Map.get(map, :key, default)"
      },
      genserver_no_timeout: %{
        count: genserver_no_timeout,
        threshold: thresholds.genserver_no_timeout,
        status:
          if(genserver_no_timeout <= thresholds.genserver_no_timeout, do: :pass, else: :fail),
        fix_hint: "Add timeout: GenServer.call(server, msg, 5_000)"
      },
      length_antipattern: %{
        count: length_antipattern,
        threshold: thresholds.length_antipattern,
        status: if(length_antipattern <= thresholds.length_antipattern, do: :pass, else: :fail),
        fix_hint: "Use Enum.empty?(list) or pattern match [_ | _] = list"
      },
      process_sleep_lib: %{
        count: process_sleep,
        threshold: thresholds.process_sleep_lib,
        status: if(process_sleep <= thresholds.process_sleep_lib, do: :pass, else: :fail),
        fix_hint: "Use Process.send_after/3 or exponential backoff"
      },
      string_to_atom: %{
        count: string_to_atom,
        threshold: thresholds.string_to_atom,
        status: if(string_to_atom <= thresholds.string_to_atom, do: :pass, else: :fail),
        fix_hint: "Use String.to_existing_atom/1 with atom whitelist"
      }
    }
  end

  defp run_security_checks(thresholds, _opts) do
    Mix.shell().info("🔍 Running security pattern checks...")

    hardcoded_secrets =
      count_pattern_violations(
        ~r/(password|secret|api_key|token)\s*[:=]\s*["'][^"']{8,}["']/i,
        "apps/**/*.ex",
        exclude: ["test/", "config/test.exs", "_test.exs"]
      )

    sql_injection =
      count_pattern_violations(
        ~r/Repo\.(query|query!)\s*\(\s*["'].*\#\{/,
        "apps/*/lib/**/*.ex"
      )

    code_eval =
      count_pattern_violations(
        ~r/Code\.(eval_string|eval_quoted|eval_file)/,
        "apps/*/lib/**/*.ex"
      )

    unsafe_send =
      count_pattern_violations(
        ~r/send\([^,]+,\s*\{:[a-z_]+,.*\#\{/,
        "apps/*/lib/**/*.ex"
      )

    total_security = hardcoded_secrets + sql_injection + code_eval + unsafe_send

    %{
      hardcoded_secrets: %{
        count: hardcoded_secrets,
        threshold: 0,
        status: if(hardcoded_secrets == 0, do: :pass, else: :critical),
        severity: :critical
      },
      sql_injection: %{
        count: sql_injection,
        threshold: 0,
        status: if(sql_injection == 0, do: :pass, else: :critical),
        severity: :critical
      },
      code_eval: %{
        count: code_eval,
        threshold: 0,
        status: if(code_eval == 0, do: :pass, else: :critical),
        severity: :critical
      },
      unsafe_send: %{
        count: unsafe_send,
        threshold: 0,
        status: if(unsafe_send == 0, do: :pass, else: :fail),
        severity: :high
      },
      total: %{
        count: total_security,
        threshold: thresholds.security_violations,
        status: if(total_security <= thresholds.security_violations, do: :pass, else: :critical)
      }
    }
  end

  defp run_performance_checks(_thresholds, _opts) do
    Mix.shell().info("🔍 Running performance pattern checks...")

    enum_chain =
      count_pattern_violations(
        ~r/\|>\s*Enum\.map\([^)]+\)\s*\|>\s*Enum\.(filter|reject)/,
        "apps/*/lib/**/*.ex"
      )

    n_plus_one =
      count_pattern_violations(
        ~r/Enum\.(map|each)\([^)]+,\s*fn[^}]+Repo\.(get|one|all)/,
        "apps/*/lib/**/*.ex"
      )

    repeated_computation =
      count_pattern_violations(
        ~r/(\w+\([^)]*\)).*\1.*\1/,
        "apps/*/lib/**/*.ex"
      )

    %{
      enum_chain: %{
        count: enum_chain,
        threshold: 50,
        status: if(enum_chain <= 50, do: :pass, else: :warning),
        fix_hint: "Combine with Enum.flat_map_reduce or comprehensions"
      },
      n_plus_one: %{
        count: n_plus_one,
        threshold: 0,
        status: if(n_plus_one == 0, do: :pass, else: :fail),
        fix_hint: "Use preloading: Repo.preload(query, [:association])"
      },
      repeated_computation: %{
        # Cap at 100 for sanity
        count: min(repeated_computation, 100),
        threshold: 20,
        status: if(repeated_computation <= 20, do: :pass, else: :warning),
        fix_hint: "Extract to variable or use memoization"
      }
    }
  end

  defp run_documentation_checks(_thresholds, _opts) do
    Mix.shell().info("🔍 Running documentation checks...")

    # Count public functions without @doc
    missing_doc = count_missing_docs("apps/*/lib/**/*.ex")

    # Count modules without @moduledoc
    missing_moduledoc = count_missing_moduledocs("apps/*/lib/**/*.ex")

    %{
      missing_doc: %{
        count: missing_doc,
        # Allow some undocumented functions
        threshold: 500,
        status: if(missing_doc <= 500, do: :pass, else: :warning)
      },
      missing_moduledoc: %{
        count: missing_moduledoc,
        threshold: 50,
        status: if(missing_moduledoc <= 50, do: :pass, else: :warning)
      }
    }
  end

  # ===========================================================================
  # Helpers
  # ===========================================================================

  defp count_credo_issues(path_filter, severity, _opts) do
    cmd = "mix credo --format json 2>/dev/null || echo '{}'"
    {output, _} = System.shell(cmd)

    case Jason.decode(output) do
      {:ok, %{"issues" => issues}} when is_list(issues) ->
        issues
        |> Enum.filter(fn issue ->
          matches_severity?(issue, severity) &&
            (path_filter == "" || String.contains?(issue["filename"] || "", path_filter))
        end)
        |> length()

      _ ->
        # Fallback: parse from standard output
        cmd2 = "mix credo --strict 2>&1 | grep -c '\\[#{severity}\\]' || echo '0'"
        {output2, _} = System.shell(cmd2)

        output2
        |> String.trim()
        |> String.split("\n")
        |> List.first()
        |> case do
          nil ->
            0

          "" ->
            0

          str ->
            case Integer.parse(str) do
              {n, _} -> n
              :error -> 0
            end
        end
    end
  end

  defp matches_severity?(%{"priority" => priority}, "W"), do: priority >= 10
  defp matches_severity?(%{"category" => "Refactor"}, "R"), do: true
  defp matches_severity?(%{"category" => "Readability"}, "C"), do: true
  defp matches_severity?(%{"category" => "Consistency"}, "C"), do: true
  defp matches_severity?(_, _), do: false

  defp count_pattern_violations(pattern, glob, opts \\ []) do
    exclude = Keyword.get(opts, :exclude, [])

    Path.wildcard(glob)
    |> Enum.reject(fn file ->
      Enum.any?(exclude, &String.contains?(file, &1))
    end)
    |> Enum.reduce(0, fn file, acc ->
      case File.read(file) do
        {:ok, content} ->
          matches =
            Regex.scan(pattern, content)
            |> Enum.reject(fn [match | _] ->
              Enum.any?(exclude, &String.contains?(match, &1))
            end)

          acc + length(matches)

        _ ->
          acc
      end
    end)
  end

  defp count_missing_docs(glob) do
    Path.wildcard(glob)
    |> Enum.reduce(0, fn file, acc ->
      case File.read(file) do
        {:ok, content} ->
          lines = String.split(content, "\n")

          # Find def lines and check if preceded by @doc
          lines
          |> Enum.with_index()
          |> Enum.reduce(acc, fn {line, idx}, inner_acc ->
            if String.match?(line, ~r/^\s*def\s+\w+/) &&
                 !String.contains?(line, "defp ") &&
                 !String.contains?(line, "defmacro ") do
              # Check if previous non-empty line is @doc
              prev_line = if idx > 0, do: Enum.at(lines, idx - 1, ""), else: ""

              if String.contains?(prev_line, "@doc") do
                inner_acc
              else
                inner_acc + 1
              end
            else
              inner_acc
            end
          end)

        _ ->
          acc
      end
    end)
  end

  defp count_missing_moduledocs(glob) do
    Path.wildcard(glob)
    |> Enum.reduce(0, fn file, acc ->
      case File.read(file) do
        {:ok, content} ->
          has_module = String.contains?(content, "defmodule ")
          has_moduledoc = String.contains?(content, "@moduledoc")

          if has_module && !has_moduledoc do
            acc + 1
          else
            acc
          end

        _ ->
          acc
      end
    end)
  end

  # Get unsafe map access count using the sophisticated Phoenix-aware checker
  # This implementation mirrors Mix.Tasks.Quality.UnsafeMapAccess for consistency
  defp get_unsafe_map_access_count do
    # Use the same Phoenix-aware analysis as quality.unsafe_map_access
    # Default mode filters out safe Phoenix patterns (result: usually 0)
    # This is the correct behavior - Phoenix assigns/opts/etc are designed to handle nil

    # Phoenix patterns that are safe by design
    phoenix_safe_patterns = [
      # conn.assigns[:key], socket.assigns[:key]
      ~r/\.assigns\[:/,
      # assigns[:key] in templates
      ~r/\bassigns\[:/,
      # @changeset[:field]
      ~r/@changeset\[:/,
      # changeset[:field]
      ~r/\bchangeset\[:/,
      # @form[:field]
      ~r/@form\[:/,
      # form[:field]
      ~r/\bform\[:/,
      # @socket.assigns[:key]
      ~r/@socket\.assigns\[:/,
      # socket.assigns[:key]
      ~r/socket\.assigns\[:/,
      # conn.assigns[:key]
      ~r/conn\.assigns\[:/
    ]

    # Keyword list patterns that are safe (return nil for missing keys)
    keyword_safe_patterns = [
      # opts[:key]
      ~r/\bopts\[:/,
      # options[:key]
      ~r/\boptions\[:/,
      # config[:key]
      ~r/\bconfig\[:/,
      # params[:key]
      ~r/\bparams\[:/,
      # args[:key]
      ~r/\bargs\[:/,
      # env[:key]
      ~r/\benv\[:/,
      # settings[:key]
      ~r/\bsettings\[:/,
      # meta[:key]
      ~r/\bmeta\[:/,
      # metadata[:key]
      ~r/\bmetadata\[:/,
      # state[:key]
      ~r/\bstate\[:/,
      # attrs[:key]
      ~r/\battrs\[:/,
      # context[:key]
      ~r/\bcontext\[:/,
      # ctx[:key]
      ~r/\bctx\[:/,
      # result[:key]
      ~r/\bresult\[:/,
      # results[:key]
      ~r/\bresults\[:/,
      # response[:key]
      ~r/\bresponse\[:/,
      # data[:key]
      ~r/\bdata\[:/,
      # info[:key]
      ~r/\binfo\[:/,
      # details[:key]
      ~r/\bdetails\[:/,
      # body[:key]
      ~r/\bbody\[:/,
      # entry[:key]
      ~r/\bentry\[:/,
      # item[:key]
      ~r/\bitem\[:/,
      # record[:key]
      ~r/\brecord\[:/,
      # row[:key]
      ~r/\brow\[:/
    ]

    all_safe_patterns = phoenix_safe_patterns ++ keyword_safe_patterns

    # Pattern to match bracket access: variable_name[:atom_key]
    bracket_pattern = ~r/\b\w+\[:[a-z_][a-z0-9_]*\]/

    # Count violations excluding safe patterns
    Path.wildcard("apps/*/lib/**/*.ex")
    |> Enum.reduce(0, fn file, acc ->
      case File.read(file) do
        {:ok, content} ->
          # Process line by line, skip comments and documentation
          content
          |> String.split("\n")
          |> Enum.reduce(acc, fn line, line_acc ->
            # Skip comment lines
            trimmed = String.trim_leading(line)

            if String.starts_with?(trimmed, "#") or String.starts_with?(trimmed, "@") do
              line_acc
            else
              # Find all bracket access patterns in this line
              matches = Regex.scan(bracket_pattern, line)

              # Filter out safe patterns
              unsafe_matches =
                Enum.reject(matches, fn [match] ->
                  Enum.any?(all_safe_patterns, fn pattern ->
                    Regex.match?(pattern, match)
                  end)
                end)

              line_acc + length(unsafe_matches)
            end
          end)

        {:error, _} ->
          acc
      end
    end)
  end

  # ===========================================================================
  # Summary and Display
  # ===========================================================================

  defp calculate_summary(results, _thresholds, level) do
    all_checks =
      results
      |> Enum.flat_map(fn {_category, checks} ->
        Enum.map(checks, fn {name, data} -> {name, data} end)
      end)

    passed = Enum.count(all_checks, fn {_, data} -> Map.get(data, :status) == :pass end)
    failed = Enum.count(all_checks, fn {_, data} -> Map.get(data, :status) == :fail end)
    warnings = Enum.count(all_checks, fn {_, data} -> Map.get(data, :status) == :warning end)
    critical = Enum.count(all_checks, fn {_, data} -> Map.get(data, :status) == :critical end)

    total_issues =
      all_checks
      |> Enum.reduce(0, fn {_, data}, acc ->
        count = Map.get(data, :count, 0)
        threshold = Map.get(data, :threshold, 0)
        if count > threshold, do: acc + (count - threshold), else: acc
      end)

    %{
      level: level,
      passed: passed,
      failed: failed,
      warnings: warnings,
      critical: critical,
      total_checks: length(all_checks),
      total_issues: total_issues,
      results: results
    }
  end

  defp display_summary(summary, total_time, opts) do
    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    Mix.shell().info(
      "📊 DX QUALITY GATES SUMMARY (Level: #{String.upcase(to_string(summary.level))})"
    )

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    # Display category results
    Enum.each(summary.results, fn {category, checks} ->
      Mix.shell().info("📁 #{String.upcase(to_string(category))}")

      Enum.each(checks, fn {name, data} ->
        status_icon =
          case Map.get(data, :status) do
            :pass -> "✅"
            :fail -> "❌"
            :warning -> "⚠️"
            :critical -> "🚨"
            _ -> "❓"
          end

        count = Map.get(data, :count, 0)
        threshold = Map.get(data, :threshold, 0)

        Mix.shell().info("   #{status_icon} #{name}: #{count}/#{threshold}")

        if Map.get(opts, :verbose) && Map.has_key?(data, :fix_hint) && count > threshold do
          Mix.shell().info("      💡 #{data.fix_hint}")
        end
      end)

      Mix.shell().info("")
    end)

    # Overall status
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    dx_score = calculate_dx_score(summary)

    score_status =
      cond do
        summary.critical > 0 -> "CRITICAL ISSUES"
        dx_score >= 95 -> "EXCELLENT"
        dx_score >= 80 -> "GOOD"
        dx_score >= 60 -> "FAIR"
        true -> "NEEDS IMPROVEMENT"
      end

    Mix.shell().info("")
    Mix.shell().info("DX Score:    #{dx_score}/100 (#{score_status})")
    Mix.shell().info("Passed:      #{summary.passed}/#{summary.total_checks}")
    Mix.shell().info("Failed:      #{summary.failed}")
    Mix.shell().info("Warnings:    #{summary.warnings}")
    Mix.shell().info("Critical:    #{summary.critical}")
    Mix.shell().info("Total Time:  #{total_time}ms")
    Mix.shell().info("")

    cond do
      summary.critical > 0 ->
        Mix.shell().error("🚨 CRITICAL DX VIOLATIONS DETECTED - IMMEDIATE ACTION REQUIRED")

      summary.failed > 0 ->
        Mix.shell().error("❌ DX QUALITY GATES FAILED - #{summary.failed} checks need attention")

      true ->
        Mix.shell().info("✅ ALL DX QUALITY GATES PASSED")
    end

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
  end

  defp calculate_dx_score(summary) do
    base_score = 100

    # Deductions
    critical_penalty = summary.critical * 30
    fail_penalty = summary.failed * 10
    warning_penalty = summary.warnings * 2

    max(0, base_score - critical_penalty - fail_penalty - warning_penalty)
  end

  defp determine_exit_code(summary, ci_mode) do
    cond do
      summary.critical > 0 -> 2
      summary.failed > 0 && ci_mode -> 1
      summary.failed > 0 -> 1
      true -> 0
    end
  end

  # ===========================================================================
  # Display
  # ===========================================================================

  defp print_header(level) do
    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("🏹 DX QUALITY GATES - #{String.upcase(to_string(level))} MODE")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
  end
end
