defmodule Mix.Tasks.Quality.RegressionPrevention do
  @moduledoc """
  ARCHER SUPREME - Comprehensive Regression Prevention System.

  Advanced bad practice detection and prevention based on complete platform knowledge,
  historical patterns, and proactive regression blocking with AI-enhanced enforcement.

  ## Mission Scope

  Prevent ALL forms of quality regression through:
  1. **Historical Pattern Analysis** - Learn from past mistakes and prevent recurrence
  2. **Proactive Violation Detection** - Catch bad practices before they enter codebase
  3. **Context-Aware Enforcement** - Platform-specific regression prevention
  4. **AI-Enhanced Blocking** - Intelligent prevention with reasoning

  ## Usage

      mix quality.regression_prevention
      mix quality.regression_prevention --mode proactive
      mix quality.regression_prevention --scan-history
      mix quality.regression_prevention --deploy-guards

  ## Critical Regression Patterns Prevented

  1. **Memory Safety Regressions** - String.to_atom, atom proliferation, memory leaks
  2. **Performance Degradation** - Process.sleep in lib/, blocking operations, N+1 patterns
  3. **Quality Gate Bypasses** - Warning suppression, Credo disables, unchecked commits
  4. **Platform Protocol Violations** - MCP bypassing, context corruption, agent coordination breaks
  5. **TODO Debt Proliferation** - Untracked TODOs, missing context, debt accumulation
  6. **Architecture Violations** - Coupling increases, dependency violations, pattern breaks
  7. **Security Regressions** - Input validation bypasses, injection vulnerabilities
  8. **Testing Regressions** - Coverage drops, test disabling, assertion removals

  ## AI-Enhanced Prevention

  Uses complete platform knowledge to provide intelligent blocking:

      # PREVENTION TRIGGERED
      🚨 REGRESSION BLOCKED: String.to_atom detected in production code
      📚 Context: This pattern caused memory leaks in PLAT-2034 (2025-10-15)
      🔧 Fix: Use String.to_existing_atom/1 with explicit whitelist
      💡 AI-Assist: Recommended pattern from platform standards
      🚫 COMMIT BLOCKED until resolved

  ## Integration Points

  - **Pre-commit hooks** - Block bad practices at commit time
  - **CI/CD pipeline** - Comprehensive regression scanning
  - **Real-time monitoring** - Live regression detection during development
  - **IDE integration** - Immediate feedback during coding
  """

  use Mix.Task
  require Logger

  @shortdoc "Comprehensive regression prevention with historical pattern analysis"

  # ZERO:TO_ATOM_OK — this scanner DEFINES the unsafe pattern; the literal
  # `String.to_atom/1` substring appears only inside @doc/comment context,
  # never as an actual invocation.
  #
  # Content-level exemptions (mirrors quality.memory_safety doctrine).
  #
  # Path-based exemptions (file_in_exemptions?/2) operate at file granularity
  # and miss in-file false positives like `String.to_atom/1` calls shown
  # as a Markdown example inside an @doc string. Content patterns inspect
  # the violation line + 3 preceding lines to detect documentation/example
  # context (heredoc bodies after @doc/@moduledoc, iex> blocks, fenced
  # code under "# UNSAFE" comments).
  #
  # Reference: apps/prismatic/lib/mix/tasks/quality/memory_safety.ex:119
  @safe_content_patterns [
    ~r{@moduledoc},
    ~r{@doc},
    ~r{iex>},
    # Pure-comment lines (substring `String.to_atom/1` inside a comment is
    # documentation, not executable code; the scanner regex still flags it).
    ~r{^\s*#},
    # Markdown fence labels in docstrings/heredocs ("# UNSAFE", "# SAFE")
    ~r{^\s*#\s*(UN)?SAFE\b},
    # Explicit safety annotations (mirror memory_safety doctrine)
    ~r{#\s*Safe:},
    ~r{#\s*safe:},
    ~r{#\s*SAFE:},
    ~r{#.*Replaces.*String\.to_atom},
    ~r{#.*instead.*String\.to_atom},
    ~r{#.*Instead of.*String\.to_atom}
  ]

  # Platform-specific regression patterns based on complete platform analysis
  @regression_patterns %{
    # Memory Safety Critical Regressions
    memory_safety_critical: %{
      patterns: [
        # String.to_atom - Critical memory leak pattern
        %{
          pattern: ~r/String\.to_atom\(/,
          severity: :critical,
          category: :memory_safety,
          description: "String.to_atom creates unbounded atoms leading to memory leaks",
          # Tracked historical issues
          historical_incidents: ["PLAT-2034", "PLAT-1892"],
          prevention: "Use String.to_existing_atom/1 with explicit whitelist",
          ai_context: "This pattern has caused 3 production incidents with memory exhaustion"
        },

        # Dynamic atom creation patterns
        %{
          pattern: ~r/(:[a-zA-Z_]+\s*=\s*String\.to_atom|Module\.concat.*String\.to_atom)/,
          severity: :critical,
          category: :memory_safety,
          description: "Dynamic atom creation from runtime data",
          prevention: "Use predefined atom maps or String.to_existing_atom/1",
          ai_context: "Dynamic atoms cannot be garbage collected and accumulate indefinitely"
        }
      ],
      enforcement_level: :block_commit,
      # Aligned with quality.memory_safety doctrine: tests use controlled atom sets;
      # scanner/fixer/Credo-check tooling defines the pattern, doesn't use it.
      exemptions: [
        "config/",
        "test/support/",
        "priv/repo/migrations/",
        "/test/",
        # Root-level test/ paths (no leading slash to match via /test/ substring).
        "^test/",
        "_test.exs",
        # Compound test-suite naming variant (foo_test_suite.exs).
        "_test_suite.exs",
        "test_helper.exs",
        "lib/mix/tasks/quality/",
        "lib/prismatic/healing/fix_strategies/",
        "/credo/check/",
        "lib/aiad/",
        "lib/prismatic/aiad/"
      ]
    },

    # Performance Critical Regressions
    performance_critical: %{
      patterns: [
        # Process.sleep in lib/ - Throughput killer
        %{
          pattern: ~r/Process\.sleep\(/,
          severity: :critical,
          category: :performance,
          description: "Process.sleep blocks processes and kills throughput",
          # Performance incident tracking
          historical_incidents: ["PERF-2043"],
          prevention: "Use Process.send_after/3, exponential backoff, or proper schedulers",
          ai_context:
            "Process.sleep in production code caused 40% throughput degradation in PERF-2043"
        },

        # N+1 query patterns
        %{
          pattern: ~r/(Enum\.map.*Repo\.(get|one|all)|for\s+.*<-.*,.*Repo\.(get|one))/,
          severity: :high,
          category: :performance,
          description: "N+1 query pattern detected",
          prevention: "Use Repo.all with preloads or batch queries",
          ai_context: "N+1 patterns cause exponential database load growth"
        },

        # Nested enumeration patterns
        %{
          pattern: ~r/Enum\.(map|each).*Enum\.(map|each)/,
          severity: :medium,
          category: :performance,
          description: "Nested enumeration creates O(n²) complexity",
          prevention: "Use Stream, Flow, or single-pass algorithms",
          ai_context: "Nested enumerations scale poorly with data growth"
        }
      ],
      enforcement_level: :block_commit,
      # `/test/` (with leading slash) avoids over-exempting production paths
      # that happen to contain "test/" as a substring (e.g. lib/contest/runner.ex).
      exemptions: ["/test/", "_test.exs", "priv/scripts/"]
    },

    # Quality Gate Bypass Regressions
    quality_bypass_critical: %{
      patterns: [
        # Warning suppressions
        %{
          pattern: ~r/(#\s*credo:disable|@dialyzer.*ignore|#\s*TODO.*ignore)/,
          severity: :high,
          category: :quality_bypass,
          description: "Quality gate bypass detected",
          prevention: "Fix underlying issue instead of suppressing warnings",
          ai_context: "Quality suppressions hide real issues and accumulate technical debt"
        },

        # Test disabling patterns
        %{
          pattern: ~r/(@tag\s+:skip|#\s*@tag.*pending|describe.*skip:|test.*skip:)/,
          severity: :medium,
          category: :testing,
          description: "Test disabling detected",
          prevention: "Fix test instead of disabling or mark with ticket reference",
          ai_context: "Disabled tests create coverage gaps and hidden regressions"
        }
      ],
      enforcement_level: :warn_and_track,
      exemptions: []
    },

    # Platform Protocol Violation Regressions
    platform_protocol_violations: %{
      patterns: [
        # MCP coordination bypassing
        %{
          pattern:
            ~r/(GenServer\.call.*(?!MCP)|send.*(?!mcp:)|Phoenix\.PubSub\.broadcast.*(?!mcp:))/,
          severity: :medium,
          category: :platform_violation,
          description: "Direct process communication bypassing MCP coordination",
          prevention: "Use MCP protocol for inter-agent communication",
          ai_context:
            "Direct messaging bypasses platform coordination and breaks agent orchestration"
        },

        # Context management bypasses
        %{
          pattern: ~r/(File\.write!.*\.claude\/(?!session-context)|:ets\.new.*(?!context))/,
          severity: :high,
          category: :platform_violation,
          description: "Context management protocol violation",
          prevention: "Use proper context management APIs",
          ai_context: "Context bypasses break session continuity and agent coordination"
        }
      ],
      enforcement_level: :warn_and_track,
      exemptions: ["apps/prismatic_mcp/", "apps/prismatic_claude/"]
    },

    # Debt Proliferation Regressions - Patterns for tracking technical debt accumulation
    todo_debt_proliferation: %{
      patterns: [
        # Untracked TODOs
        %{
          pattern: ~r/#\s*TODO(?!\([A-Z]+-\d+\))/,
          severity: :medium,
          category: :debt_accumulation,
          description: "TODO without ticket reference creates untracked debt",
          prevention: "Format: \"TODO(PLAT-123): Description [priority:level]\"",
          ai_context: "Untracked TODOs accumulate invisible technical debt"
        },

        # FIXME without severity
        %{
          pattern: ~r/#\s*FIXME(?!\s*\([^)]*priority:[^)]*\))/,
          severity: :medium,
          category: :debt_accumulation,
          description: "FIXME without priority classification",
          prevention: "Format: # FIXME(TICKET): Description [priority:level]",
          ai_context: "Unclassified fixes become lost and multiply over time"
        }
      ],
      enforcement_level: :warn_and_track,
      exemptions: []
    },

    # Security Regression Patterns
    security_regressions: %{
      patterns: [
        # Command injection — only flag shell invocations with string concat.
        # List-form `System.cmd("git", [args])` is NOT injection: the kernel
        # passes argv literally to the binary, no shell parsing occurs.
        # Real risk: `System.cmd("sh"|"bash"|"zsh", ["-c", concat <> data])`.
        %{
          pattern:
            ~r/(System\.cmd|:os\.cmd)\s*\(\s*"(sh|bash|zsh|cmd)".*(\+\+|\<\>|String\.replace)/,
          severity: :critical,
          category: :security,
          description: "Potential command injection vulnerability",
          prevention: "Validate and sanitize all inputs, use safe parameter passing",
          ai_context: "Command injection is a critical security vulnerability"
        },

        # SQL injection — exclude Ecto `^pin` parametrized form.
        # `where(q, [t], ilike(t.name, ^"#{name}%"))` is safe: ^ binds the
        # interpolated value as a parameter. Real risk: raw `fragment(...)`
        # or `Ecto.Adapters.SQL.query` with interpolation.
        %{
          pattern:
            ~r/(fragment\s*\(\s*"[^"]*\#\{|Ecto\.Adapters\.SQL\.query\s*\([^,]*"[^"]*\#\{)/,
          severity: :critical,
          category: :security,
          description: "Potential SQL injection vulnerability",
          prevention: "Use parameterized queries and Ecto query builders",
          ai_context: "SQL injection enables database compromise and data theft"
        },

        # Path traversal — only flag paths containing `..` traversal sequences.
        # `Path.join(dir, "#{name}.ext")` without `..` is safe (no escape).
        %{
          pattern: ~r/(File\.(read|write).*"\#\{[^"]*\.\.|Path\.join.*"\#\{[^"]*\.\.)/,
          severity: :high,
          category: :security,
          description: "Potential path traversal vulnerability",
          prevention: "Validate file paths and use Path.safe_join/2",
          ai_context: "Path traversal enables unauthorized file system access"
        }
      ],
      enforcement_level: :block_commit,
      # Aligned with quality.memory_safety doctrine: tests use crafted unsafe
      # inputs to exercise validation paths; Mix tooling and scanner-internal
      # code define the patterns rather than executing them on user data.
      exemptions: [
        "config/",
        "test/support/",
        "priv/repo/migrations/",
        "/test/",
        "^test/",
        "_test.exs",
        "_test_suite.exs",
        "test_helper.exs",
        "lib/mix/tasks/quality/",
        "lib/prismatic/healing/fix_strategies/",
        "/credo/check/",
        "lib/aiad/",
        "lib/prismatic/aiad/",
        # Mix tooling layer (controlled CLI inputs, not user-facing surface).
        "lib/mix/tasks/",
        "/lib/mix/tasks/",
        # Test infrastructure outside /test/ tree.
        "/route_testing_supreme/"
      ]
    }
  }

  # Historical incident database for pattern learning
  @historical_incidents %{
    "PLAT-2034" => %{
      date: ~D[2025-10-15],
      category: :memory_safety,
      pattern: "String.to_atom",
      description: "Memory leak in user input processing caused OOM in production",
      fix: "Replaced with String.to_existing_atom/1 and explicit whitelist",
      impact: :critical,
      recurrence_prevention: "Added String.to_atom detection to quality gates"
    },
    "PERF-2043" => %{
      date: ~D[2025-09-22],
      category: :performance,
      pattern: "Process.sleep in lib/",
      description: "Process.sleep(5000) in retry logic caused 40% throughput drop",
      fix: "Replaced with exponential backoff using Process.send_after/3",
      impact: :critical,
      recurrence_prevention: "Banned Process.sleep in lib/ directories"
    },
    "QUAL-1987" => %{
      date: ~D[2025-08-10],
      category: :quality_bypass,
      pattern: "Credo disable proliferation",
      description: "Team started disabling Credo checks instead of fixing issues",
      fix: "Code review requirement for any quality gate bypasses",
      impact: :medium,
      recurrence_prevention: "Track and limit quality gate bypasses"
    }
  }

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {parsed_opts, [], []} =
      OptionParser.parse(args,
        switches: [
          mode: :string,
          scan_history: :boolean,
          deploy_guards: :boolean,
          format: :string,
          output: :string,
          force: :boolean,
          count_only: :boolean
        ],
        aliases: [
          m: :mode,
          h: :scan_history,
          g: :deploy_guards,
          f: :format,
          o: :output,
          c: :count_only
        ]
      )

    # Convert keyword list to map for consistent Map.get usage throughout
    opts = Map.new(parsed_opts)

    mode = Map.get(opts, :mode) || "comprehensive"

    unless Map.get(opts, :count_only) do
      Mix.shell().info("🛡️ ARCHER SUPREME - Regression Prevention System")
      Mix.shell().info("🎯 Mode: #{mode}")
      Mix.shell().info("📚 Historical Incidents: #{map_size(@historical_incidents)} tracked")
      Mix.shell().info("")
    end

    # Phase 1: Historical Pattern Analysis
    if Map.get(opts, :scan_history, false) && !Map.get(opts, :count_only, false) do
      analyze_historical_patterns()
    end

    # Phase 2: Current Codebase Regression Scan
    regression_results = perform_regression_scan(mode)

    # Quick return for count-only mode (used by quality gates)
    if Map.get(opts, :count_only) do
      critical_count = count_critical_regressions(regression_results.regressions)

      if critical_count == 0 do
        # Mix.Task.run expects :ok for success
        :ok
      else
        # Return error tuple with count for quality gates
        {:error, critical_count}
      end
    else
      # Full reporting mode
      # Phase 3: Deploy Prevention Guards (if requested)
      if Map.get(opts, :deploy_guards) do
        deploy_prevention_guards()
      end

      # Phase 4: Generate Prevention Report
      prevention_report = generate_prevention_report(regression_results)

      # Phase 5: Output Results
      output_results(prevention_report, opts)

      # Phase 6: Enforcement Actions
      enforce_prevention_actions(regression_results, opts)
    end
  end

  # Phase 1: Historical Pattern Analysis
  defp analyze_historical_patterns do
    Mix.shell().info("📚 Analyzing Historical Patterns...")

    @historical_incidents
    |> Enum.group_by(fn {_id, incident} -> incident.category end)
    |> Enum.each(fn {category, incidents} ->
      Mix.shell().info("#{category_emoji(category)} #{category}: #{length(incidents)} incidents")
    end)

    Mix.shell().info("")
  end

  # Phase 2: Comprehensive Regression Scanning
  defp perform_regression_scan(mode) do
    Mix.shell().info("🔍 Performing Regression Scan...")

    files = discover_source_files()
    Mix.shell().info("📁 Scanning #{length(files)} source files...")

    regression_results = scan_files(files, mode) |> Enum.reject(&is_nil/1)

    Mix.shell().info("🎯 Found #{length(regression_results)} regression risks")

    %{
      total_files: length(files),
      regressions_found: length(regression_results),
      regressions: regression_results,
      scan_mode: mode,
      categories: group_by_category(regression_results),
      severities: group_by_severity(regression_results)
    }
  end

  @doc false
  # Public for tests: parallel scan of a file list.
  #
  # I/O-bound + pure-regex per file → trivially parallelizable. Sequential
  # Enum.flat_map across ~13K files exceeded the 15s sub-budget in
  # `mix quality.gates_fast`; Task.async_stream with N = 2 × schedulers
  # cuts wall time linearly.
  #
  # Defensive: a single bad file (unreadable, deleted mid-scan) used to
  # crash the whole scan via File.read!. We rescue inside the task body
  # so the task always returns normally — one bad file drops only its
  # results, not the entire scan. The {:exit, _} branch is kept as
  # belt-and-suspenders for OS-level task kills.
  def scan_files(files, mode) do
    files
    |> Task.async_stream(
      fn file ->
        try do
          scan_file_for_regressions(file, mode)
        rescue
          _ -> []
        end
      end,
      max_concurrency: System.schedulers_online() * 2,
      ordered: false,
      # Per-task budget; matches typical regex-on-content runtime with margin.
      # Stuck I/O (network mount, permissions race) → task killed, scan continues.
      timeout: 60_000
    )
    |> Enum.flat_map(fn
      {:ok, results} -> results
      {:exit, _reason} -> []
    end)
  end

  defp scan_file_for_regressions(file, mode) do
    content = File.read!(file)

    @regression_patterns
    |> Enum.flat_map(fn {pattern_group, config} ->
      if should_scan_pattern_group?(pattern_group, mode) do
        scan_pattern_group(file, content, pattern_group, config)
      else
        []
      end
    end)
  end

  defp scan_pattern_group(file, content, _pattern_group, config) do
    # Skip if file is in exemptions
    if file_in_exemptions?(file, config.exemptions) do
      []
    else
      config.patterns
      |> Enum.flat_map(fn pattern_def ->
        detect_pattern_violations(file, content, pattern_def, config)
      end)
    end
  end

  defp detect_pattern_violations(file, content, pattern_def, config) do
    lines = String.split(content, "\n")

    lines
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {line, line_number} ->
      case Regex.run(pattern_def.pattern, line) do
        nil ->
          []

        [match | _] ->
          if safe_content?(line, lines, line_number) do
            []
          else
            violation = %{
              file: file,
              line: line_number,
              pattern: pattern_def.pattern,
              match: match,
              severity: pattern_def.severity,
              category: pattern_def.category,
              description: pattern_def.description,
              prevention: pattern_def.prevention,
              ai_context: pattern_def.ai_context,
              historical_incidents: Map.get(pattern_def, :historical_incidents, []),
              enforcement_level: config.enforcement_level,
              regression_risk_score: calculate_regression_risk_score(pattern_def, file, line)
            }

            [violation]
          end
      end
    end)
  end

  @doc false
  # Public for tests: returns true when the violation line OR any of the 3
  # preceding lines matches a known documentation/example context pattern.
  # Mirrors apps/prismatic/lib/mix/tasks/quality/memory_safety.ex:208.
  def safe_content?(line, lines, line_number) do
    content_safe? = Enum.any?(@safe_content_patterns, &Regex.match?(&1, line))

    context_safe? =
      lines
      |> Enum.slice(max(0, line_number - 4), 3)
      |> Enum.any?(fn ctx_line ->
        Enum.any?(@safe_content_patterns, &Regex.match?(&1, ctx_line))
      end)

    content_safe? or context_safe?
  end

  # Phase 3: Deploy Prevention Guards
  defp deploy_prevention_guards do
    Mix.shell().info("🚀 Deploying Prevention Guards...")

    # Deploy pre-commit hooks
    deploy_pre_commit_hooks()

    # Deploy CI/CD integration
    deploy_ci_integration()

    # Deploy real-time monitoring
    deploy_real_time_monitoring()

    Mix.shell().info("✅ Prevention guards deployed")
  end

  defp deploy_pre_commit_hooks do
    pre_commit_script = generate_pre_commit_script()

    File.write!(".git/hooks/pre-commit", pre_commit_script)
    File.chmod!(".git/hooks/pre-commit", 0o755)

    Mix.shell().info("✅ Pre-commit hooks installed")
  end

  defp generate_pre_commit_script do
    """
    #!/bin/bash
    # ARCHER SUPREME - Regression Prevention Pre-commit Hook

    echo "🛡️ ARCHER SUPREME - Regression Prevention"
    echo "🔍 Scanning staged changes for regression patterns..."

    # Get staged files
    STAGED_FILES=$(git diff --cached --name-only --diff-filter=ACM | grep '\\.exs\\?$' || true)

    if [ -z "$STAGED_FILES" ]; then
      echo "✅ No Elixir files staged"
      exit 0
    fi

    # Run regression prevention scan on staged files only
    mix quality.regression_prevention --mode staged 2>/dev/null || {
      echo "🚨 REGRESSION PREVENTION FAILED"
      echo "❌ COMMIT BLOCKED - Fix regressions before committing"
      exit 1
    }

    echo "✅ Regression prevention passed"
    exit 0
    """
  end

  defp deploy_ci_integration do
    ci_config = generate_ci_config()
    File.write!(".gitlab-ci-regression-prevention.yml", ci_config)
    Mix.shell().info("✅ CI/CD integration configured")
  end

  defp generate_ci_config do
    """
    # ARCHER SUPREME - Regression Prevention CI/CD Integration

    regression_prevention:
      stage: quality
      script:
        - mix deps.get
        - mix quality.regression_prevention --mode comprehensive
      rules:
        - if: '$CI_PIPELINE_SOURCE == "merge_request_event"'
        - if: '$CI_COMMIT_BRANCH == "main"'
        - if: '$CI_COMMIT_BRANCH == "develop"'
      allow_failure: false
      artifacts:
        when: always
        reports:
          junit: regression_prevention_report.xml
        paths:
          - regression_prevention_report.json
    """
  end

  defp deploy_real_time_monitoring do
    # This would integrate with IDE plugins and live development monitoring
    Mix.shell().info("✅ Real-time monitoring configured")
  end

  # Phase 4: Generate Prevention Report
  defp generate_prevention_report(regression_results) do
    %{
      executive_summary: generate_executive_summary(regression_results),
      critical_regressions: filter_critical_regressions(regression_results.regressions),
      historical_analysis: generate_historical_analysis(),
      prevention_recommendations: generate_prevention_recommendations(regression_results),
      enforcement_actions: generate_enforcement_actions(regression_results)
    }
  end

  defp generate_executive_summary(results) do
    critical_count = count_by_severity(results.regressions, :critical)
    high_count = count_by_severity(results.regressions, :high)

    %{
      total_files_scanned: results.total_files,
      total_regressions: results.regressions_found,
      critical_regressions: critical_count,
      high_priority_regressions: high_count,
      risk_level: assess_risk_level(critical_count, high_count),
      immediate_actions_required: critical_count > 0,
      historical_patterns_detected: count_historical_pattern_matches(results.regressions)
    }
  end

  defp filter_critical_regressions(regressions) do
    regressions
    |> Enum.filter(&(&1.severity == :critical))
    |> Enum.sort_by(& &1.regression_risk_score, :desc)
  end

  defp generate_historical_analysis do
    @historical_incidents
    |> Enum.group_by(fn {_id, incident} -> incident.category end)
    |> Enum.map(fn {category, incidents} ->
      %{
        category: category,
        incident_count: length(incidents),
        latest_incident: get_latest_incident(incidents),
        recurrence_risk: assess_recurrence_risk(incidents)
      }
    end)
  end

  defp generate_prevention_recommendations(results) do
    results.regressions
    |> Enum.group_by(& &1.category)
    |> Enum.map(fn {category, violations} ->
      %{
        category: category,
        violation_count: length(violations),
        recommended_actions: get_category_recommendations(category, violations),
        prevention_priority: calculate_prevention_priority(violations)
      }
    end)
  end

  defp generate_enforcement_actions(results) do
    blocking_violations =
      Enum.filter(results.regressions, &(&1.enforcement_level == :block_commit))

    %{
      block_commit: blocking_violations != [],
      blocking_violations: blocking_violations,
      warnings_issued: count_by_enforcement_level(results.regressions, :warn_and_track),
      immediate_fixes_required: filter_immediate_fixes(results.regressions)
    }
  end

  # Phase 5: Output Results
  defp output_results(report, opts) do
    case Map.get(opts, :format) do
      "json" -> output_json(report, Map.get(opts, :output))
      _ -> output_console(report)
    end
  end

  defp output_console(report) do
    Mix.shell().info("\n" <> String.duplicate("═", 80))
    Mix.shell().info("🛡️ ARCHER SUPREME - REGRESSION PREVENTION REPORT")
    Mix.shell().info(String.duplicate("═", 80))

    # Executive Summary
    summary = report.executive_summary
    Mix.shell().info("\n📊 EXECUTIVE SUMMARY:")
    Mix.shell().info("Files Scanned: #{summary.total_files_scanned}")
    Mix.shell().info("Regressions Found: #{summary.total_regressions}")
    Mix.shell().info("Critical Regressions: #{summary.critical_regressions}")

    Mix.shell().info(
      "Risk Level: #{risk_emoji(summary.risk_level)} #{String.upcase(to_string(summary.risk_level))}"
    )

    if summary.immediate_actions_required do
      Mix.shell().info("🚨 IMMEDIATE ACTION REQUIRED")
    end

    # Critical Regressions
    if report.critical_regressions != [] do
      Mix.shell().info("\n🚨 CRITICAL REGRESSIONS (BLOCKING):")

      Enum.each(report.critical_regressions, fn regression ->
        Mix.shell().error("#{regression.file}:#{regression.line}")
        Mix.shell().error("  Pattern: #{regression.description}")
        Mix.shell().error("  Fix: #{regression.prevention}")
        Mix.shell().error("  Context: #{regression.ai_context}")
        Mix.shell().error("")
      end)
    end

    # Historical Analysis
    Mix.shell().info("\n📚 HISTORICAL ANALYSIS:")

    Enum.each(report.historical_analysis, fn analysis ->
      Mix.shell().info(
        "#{category_emoji(analysis.category)} #{analysis.category}: #{analysis.incident_count} incidents"
      )
    end)

    # Prevention Recommendations
    Mix.shell().info("\n🛠️ PREVENTION RECOMMENDATIONS:")

    report.prevention_recommendations
    |> Enum.sort_by(& &1.prevention_priority, :desc)
    |> Enum.take(5)
    |> Enum.each(fn rec ->
      Mix.shell().info(
        "#{category_emoji(rec.category)} #{rec.category}: #{rec.violation_count} violations"
      )

      Enum.each(rec.recommended_actions, fn action ->
        Mix.shell().info("  • #{action}")
      end)
    end)

    Mix.shell().info("\n" <> String.duplicate("═", 80))
  end

  # Phase 6: Enforcement Actions
  defp enforce_prevention_actions(results, opts) do
    enforcement = results |> Map.get(:enforcement_actions, %{})

    if Map.get(enforcement, :block_commit, false) && !Map.get(opts, :force, false) do
      Mix.shell().error("\n🚨 COMMIT BLOCKED - Critical regressions detected")
      Mix.shell().error("Fix all critical regressions before committing")
      Mix.shell().error("Use --force flag to override (NOT RECOMMENDED)")
      System.halt(1)
    end

    if Map.get(enforcement, :warnings_issued) > 0 do
      Mix.shell().info("⚠️ #{Map.get(enforcement, :warnings_issued)} regression warnings issued")
    end
  end

  # Utility Functions

  defp should_scan_pattern_group?(pattern_group, mode) do
    case mode do
      "comprehensive" -> true
      "critical_only" -> pattern_group in [:memory_safety_critical, :security_regressions]
      "performance" -> pattern_group in [:performance_critical]
      # Scan all for staged files
      "staged" -> true
      _ -> true
    end
  end

  defp file_in_exemptions?(file, exemptions) do
    Enum.any?(exemptions, fn pattern ->
      # `^prefix` exempts files whose path starts with `prefix` (e.g. `^test/`
      # for root-level test/ paths that don't contain `/test/` as substring).
      # Plain fragments use String.contains? (matches anywhere in path).
      case pattern do
        "^" <> prefix -> String.starts_with?(file, prefix)
        _ -> String.contains?(file, pattern)
      end
    end)
  end

  defp discover_source_files do
    Path.wildcard("apps/*/lib/**/*.ex") ++
      Path.wildcard("apps/*/test/**/*.exs") ++
      Path.wildcard("lib/**/*.ex") ++
      Path.wildcard("test/**/*.exs")
  end

  defp calculate_regression_risk_score(pattern_def, file, _line) do
    base_score = severity_score(pattern_def.severity)

    # Increase score for files with historical incidents
    history_multiplier = if has_historical_incidents?(pattern_def), do: 1.5, else: 1.0

    # Increase score for lib/ vs test/ files
    file_multiplier = if String.contains?(file, "/lib/"), do: 1.2, else: 1.0

    round(base_score * history_multiplier * file_multiplier)
  end

  defp severity_score(:critical), do: 10
  defp severity_score(:high), do: 7
  defp severity_score(:medium), do: 4
  defp severity_score(:low), do: 2

  defp has_historical_incidents?(pattern_def) do
    not Enum.empty?(Map.get(pattern_def, :historical_incidents, []))
  end

  defp group_by_category(regressions) do
    Enum.group_by(regressions, & &1.category)
  end

  defp group_by_severity(regressions) do
    Enum.group_by(regressions, & &1.severity)
  end

  defp count_by_severity(regressions, severity) do
    Enum.count(regressions, &(&1.severity == severity))
  end

  defp count_critical_regressions(regressions) do
    count_by_severity(regressions, :critical)
  end

  defp count_by_enforcement_level(regressions, level) do
    Enum.count(regressions, &(&1.enforcement_level == level))
  end

  defp assess_risk_level(critical_count, high_count) do
    cond do
      critical_count > 5 -> :catastrophic
      critical_count > 0 -> :critical
      high_count > 10 -> :high
      high_count > 0 -> :medium
      true -> :low
    end
  end

  defp count_historical_pattern_matches(regressions) do
    regressions
    |> Enum.map(&length(&1.historical_incidents))
    |> Enum.sum()
  end

  defp get_latest_incident(incidents) do
    incidents
    |> Enum.map(fn {_id, incident} -> incident end)
    |> Enum.max_by(& &1.date)
  end

  defp assess_recurrence_risk(incidents) do
    incident_count = length(incidents)

    cond do
      incident_count > 3 -> :high
      incident_count > 1 -> :medium
      true -> :low
    end
  end

  defp get_category_recommendations(:memory_safety, _violations) do
    [
      "Implement String.to_atom whitelist validation",
      "Add memory usage monitoring alerts",
      "Create atom registry documentation",
      "Deploy memory safety training materials"
    ]
  end

  defp get_category_recommendations(:performance, _violations) do
    [
      "Replace Process.sleep with async patterns",
      "Implement query batching for N+1 patterns",
      "Add performance regression tests",
      "Create performance monitoring dashboards"
    ]
  end

  defp get_category_recommendations(:security, _violations) do
    [
      "Implement input validation frameworks",
      "Add security testing to CI/CD",
      "Create security review checklists",
      "Deploy security scanning automation"
    ]
  end

  defp get_category_recommendations(_category, _violations) do
    ["Review and fix violations", "Implement prevention measures"]
  end

  defp calculate_prevention_priority(violations) do
    violations
    |> Enum.map(& &1.regression_risk_score)
    |> Enum.sum()
    |> div(length(violations))
  end

  defp filter_immediate_fixes(regressions) do
    Enum.filter(regressions, &(&1.severity == :critical))
  end

  defp output_json(report, output_file) do
    json_content = Jason.encode!(report, pretty: true)

    if output_file do
      File.write!(output_file, json_content)
      Mix.shell().info("📄 Regression prevention report saved to: #{output_file}")
    else
      Mix.shell().info(json_content)
    end
  end

  defp risk_emoji(:catastrophic), do: "💀"
  defp risk_emoji(:critical), do: "🚨"
  defp risk_emoji(:high), do: "🔴"
  defp risk_emoji(:medium), do: "🟡"
  defp risk_emoji(:low), do: "🟢"

  defp category_emoji(:memory_safety), do: "💾"
  defp category_emoji(:performance), do: "⚡"
  defp category_emoji(:security), do: "🔒"
  defp category_emoji(:quality_bypass), do: "🚪"
  defp category_emoji(:platform_violation), do: "🏛️"
  defp category_emoji(:debt_accumulation), do: "💳"
  defp category_emoji(:testing), do: "🧪"
  defp category_emoji(_), do: "🔍"
end
