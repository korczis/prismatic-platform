defmodule Mix.Tasks.Aiad.Gates.Explain do
  @moduledoc """
  AIAD SIX SIGMA Quality Gates Explanation Tool

  Provides detailed explanations for failed quality gates, including:
    - What each gate checks
    - Why the gate failed
    - How to fix the violations
    - Examples of common fixes
    - Links to documentation

  ## Usage

      # Explain all failed gates from last run
      mix aiad.gates.explain

      # Explain specific gate
      mix aiad.gates.explain --gate compile_warnings

      # Show remediation only
      mix aiad.gates.explain --remediation-only

      # Generate markdown explanation
      mix aiad.gates.explain --format markdown

  ## Examples

      # Get help for compilation warnings
      mix aiad.gates.explain --gate compile_warnings

      # Get step-by-step fix for Credo issues
      mix aiad.gates.explain --gate credo --verbose

  ## Integration

  This command is automatically referenced in failure messages from
  `mix aiad.six_sigma` when gates fail.
  """

  use Mix.Task
  require Logger

  alias Prismatic.AIAD.QualityGuards

  @shortdoc "Explain AIAD SIX SIGMA quality gate failures with fix instructions"

  @switches [
    gate: :string,
    format: :string,
    verbose: :boolean,
    remediation_only: :boolean,
    report: :string,
    help: :boolean
  ]

  @aliases [
    g: :gate,
    f: :format,
    v: :verbose,
    r: :remediation_only,
    h: :help
  ]

  def run(args) do
    {opts, [], []} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if opts[:help] do
      show_help()
      System.halt(0)
    end

    format = opts[:format] || "text"
    specific_gate = opts[:gate] && String.to_existing_atom(opts[:gate])
    verbose = opts[:verbose] || false
    remediation_only = opts[:remediation_only] || false
    report_file = opts[:report]

    # Load report if specified
    report_data = load_report(report_file)

    case {specific_gate, report_data} do
      {nil, nil} ->
        # Try to load the most recent report
        recent_report = find_recent_report()
        if recent_report do
          explain_from_report(recent_report, format, verbose, remediation_only)
        else
          Mix.shell().error("No recent SIX SIGMA report found and no specific gate provided.")
          show_usage_hint()
          System.halt(1)
        end

      {nil, report} ->
        # Explain from provided report
        explain_from_report(report, format, verbose, remediation_only)

      {gate, _} ->
        # Explain specific gate
        explain_specific_gate(gate, format, verbose, remediation_only)
    end
  end

  # ===========================================================================
  # Main Explanation Functions
  # ===========================================================================

  defp explain_specific_gate(gate, format, verbose, remediation_only) do
    if gate not in QualityGuards.all_gates() do
      Mix.shell().error("Unknown gate: #{gate}")
      Mix.shell().info("Available gates: #{Enum.join(QualityGuards.all_gates(), ", ")}")
      System.halt(1)
    end

    case format do
      "markdown" ->
        explain_gate_markdown(gate, verbose, remediation_only)
      "json" ->
        explain_gate_json(gate)
      _ ->
        explain_gate_text(gate, verbose, remediation_only)
    end
  end

  defp explain_from_report(%{results: results}, format, verbose, remediation_only) do
    failed_gates =
      results
      |> Enum.filter(fn {_gate, result} -> result.status == :fail end)
      |> Enum.map(fn {gate, _result} -> gate end)

    if Enum.empty?(failed_gates) do
      Mix.shell().info("No failed gates found in the report.")
      System.halt(0)
    end

    case format do
      "markdown" ->
        explain_gates_markdown(failed_gates, verbose, remediation_only)
      "json" ->
        explain_gates_json(failed_gates)
      _ ->
        explain_gates_text(failed_gates, verbose, remediation_only)
    end
  end

  # ===========================================================================
  # Text Format Explanations
  # ===========================================================================

  defp explain_gate_text(gate, verbose, remediation_only) do
    Mix.shell().info("""

    ╔═══════════════════════════════════════════════════════════════════════════════╗
    ║                        AIAD SIX SIGMA GATE EXPLANATION                        ║
    ╠═══════════════════════════════════════════════════════════════════════════════╣
    ║                                                                               ║
    ║   Gate: #{format_gate_name(gate)}                                                          ║
    ║   Category: #{QualityGuards.gate_category(gate)}                                                      ║
    ║                                                                               ║
    ╚═══════════════════════════════════════════════════════════════════════════════╝
    """)

    unless remediation_only do
      Mix.shell().info("📋 WHAT THIS GATE CHECKS\\n")
      Mix.shell().info(gate_description(gate))
      Mix.shell().info("")

      if verbose do
        Mix.shell().info("🔍 DETAILED ANALYSIS\\n")
        Mix.shell().info(gate_detailed_analysis(gate))
        Mix.shell().info("")
      end

      Mix.shell().info("⚠️ COMMON FAILURE REASONS\\n")
      Mix.shell().info(gate_common_failures(gate))
      Mix.shell().info("")
    end

    Mix.shell().info("🔧 HOW TO FIX\\n")
    Mix.shell().info(gate_remediation(gate))
    Mix.shell().info("")

    if verbose do
      Mix.shell().info("📚 EXAMPLES\\n")
      Mix.shell().info(gate_examples(gate))
      Mix.shell().info("")

      Mix.shell().info("📖 REFERENCES\\n")
      Mix.shell().info(gate_references(gate))
      Mix.shell().info("")
    end
  end

  defp explain_gates_text(gates, verbose, remediation_only) do
    Mix.shell().info("""

    ╔═══════════════════════════════════════════════════════════════════════════════╗
    ║                    AIAD SIX SIGMA FAILED GATES EXPLANATION                    ║
    ╠═══════════════════════════════════════════════════════════════════════════════╣
    ║                                                                               ║
    ║   Failed Gates: #{length(gates)}                                                               ║
    ║   Priority: Fix critical gates first                                         ║
    ║                                                                               ║
    ╚═══════════════════════════════════════════════════════════════════════════════╝
    """)

    # Sort by priority (critical first)
    sorted_gates = sort_gates_by_priority(gates)

    Enum.each(sorted_gates, fn gate ->
      explain_gate_text(gate, verbose, remediation_only)
    end)

    Mix.shell().info("""
    ╔═══════════════════════════════════════════════════════════════════════════════╗
    ║                              RECOMMENDED WORKFLOW                             ║
    ╚═══════════════════════════════════════════════════════════════════════════════╝

    1. Fix CRITICAL gates first: #{format_gates_by_category(sorted_gates, :critical)}
    2. Run after each fix: mix aiad.six_sigma --mode precommit
    3. Address remaining gates: #{format_gates_by_category(sorted_gates, :quality)}
    4. Final verification: mix aiad.six_sigma

    💡 TIP: Fix one gate at a time and test to avoid introducing new issues.
    """)
  end

  # ===========================================================================
  # Markdown Format Explanations
  # ===========================================================================

  defp explain_gate_markdown(gate, verbose, remediation_only) do
    content = """
    # AIAD SIX SIGMA Gate: #{format_gate_name(gate)}

    **Category**: #{QualityGuards.gate_category(gate)}
    **Priority**: #{gate_priority(gate)}

    #{unless remediation_only do
      """
      ## What This Gate Checks

      #{gate_description(gate)}

      #{if verbose do
        """
        ## Detailed Analysis

        #{gate_detailed_analysis(gate)}
        """
      else
        ""
      end}

      ## Common Failure Reasons

      #{gate_common_failures(gate)}
      """
    else
      ""
    end}

    ## How to Fix

    #{gate_remediation(gate)}

    #{if verbose do
      """
      ## Examples

      #{gate_examples(gate)}

      ## References

      #{gate_references(gate)}
      """
    else
      ""
    end}

    ---
    *Generated by AIAD SIX SIGMA Quality Enforcement System*
    """

    Mix.shell().info(content)
  end

  # ===========================================================================
  # JSON Format Explanations
  # ===========================================================================

  defp explain_gate_json(gate) do
    explanation = %{
      gate: gate,
      name: format_gate_name(gate),
      category: QualityGuards.gate_category(gate),
      priority: gate_priority(gate),
      description: gate_description(gate),
      common_failures: gate_common_failures_list(gate),
      remediation: gate_remediation_steps(gate),
      examples: gate_examples_list(gate),
      references: gate_references_list(gate)
    }

    case Jason.encode(explanation, pretty: true) do
      {:ok, json} -> Mix.shell().info(json)
      {:error, reason} ->
        Mix.shell().error("Failed to encode JSON: #{inspect(reason)}")
        System.halt(1)
    end
  end

  # ===========================================================================
  # Gate-Specific Content
  # ===========================================================================

  defp gate_description(:compile_warnings) do
    """
    Enforces zero compilation warnings across all Elixir code using `--warnings-as-errors`.

    Compilation warnings often indicate:
    - Unused variables or imports
    - Deprecated function usage
    - Pattern matching issues
    - Type mismatches
    - Unreachable code

    This gate ensures code quality and prevents future issues.
    """
  end

  defp gate_description(:format) do
    """
    Enforces consistent code formatting using `mix format --check-formatted`.

    Code formatting ensures:
    - Consistent style across the codebase
    - Easier code reviews
    - Reduced merge conflicts
    - Professional appearance

    Uses the project's `.formatter.exs` configuration.
    """
  end

  defp gate_description(:credo) do
    """
    Runs Credo static analysis with `--strict` mode to catch code quality issues.

    Credo checks for:
    - Code readability issues
    - Design anti-patterns
    - Potential bugs
    - Consistency violations
    - Complexity problems

    Helps maintain high-quality, maintainable code.
    """
  end

  defp gate_description(:tests) do
    """
    Executes the complete test suite using `mix test`.

    Test execution verifies:
    - All unit tests pass
    - Integration tests work correctly
    - No regressions introduced
    - Code behaves as expected

    Essential for maintaining code reliability.
    """
  end

  defp gate_description(:coverage) do
    """
    Measures code coverage and enforces minimum thresholds.

    Coverage analysis ensures:
    - Critical code paths are tested
    - New code includes tests
    - Regression protection
    - Quality metrics tracking

    Helps identify untested code areas.
    """
  end

  defp gate_description(:deps) do
    """
    Audits dependencies for known security vulnerabilities.

    Dependency audit checks:
    - Known CVEs in dependencies
    - Outdated packages
    - Security advisories
    - License compliance

    Essential for application security.
    """
  end

  defp gate_description(:security) do
    """
    Scans code for common security vulnerabilities and patterns.

    Security scan detects:
    - Hardcoded secrets
    - Unsafe atom creation
    - SQL injection risks
    - Insecure configurations

    Prevents security vulnerabilities.
    """
  end

  defp gate_description(:deterministic) do
    """
    Verifies that builds are deterministic and reproducible.

    Deterministic builds ensure:
    - Consistent compilation output
    - Reproducible deployments
    - Reliable CI/CD pipelines
    - Debugging consistency

    Critical for production reliability.
    """
  end

  defp gate_common_failures(:compile_warnings) do
    """
    • Unused variables (prefix with _ to indicate intentional)
    • Deprecated function calls (update to newer APIs)
    • Unreachable code after returns
    • Pattern matching that never matches
    • Missing @impl true annotations
    """
  end

  defp gate_common_failures(:format) do
    """
    • Files not formatted according to .formatter.exs rules
    • Mixed indentation (spaces vs tabs)
    • Long lines exceeding configured limit
    • Inconsistent spacing around operators
    • Missing or extra trailing commas
    """
  end

  defp gate_common_failures(:credo) do
    """
    • Functions too long or complex
    • Modules with too many functions
    • Inconsistent naming conventions
    • Missing @moduledoc or @doc
    • Nested conditions too deep
    """
  end

  defp gate_common_failures(:tests) do
    """
    • Test setup/teardown issues
    • Database state conflicts
    • Timing-dependent test failures
    • Missing test data or fixtures
    • Environment configuration problems
    """
  end

  defp gate_common_failures(:coverage) do
    """
    • New code lacking test coverage
    • Complex branches not tested
    • Edge cases not covered
    • Integration paths missing tests
    • Test coverage below threshold
    """
  end

  defp gate_common_failures(:deps) do
    """
    • Dependencies with known CVEs
    • Outdated packages with security fixes
    • Transitive dependency vulnerabilities
    • Missing security patches
    • License compatibility issues
    """
  end

  defp gate_common_failures(:security) do
    """
    • Hardcoded API keys or passwords
    • String.to_atom/1 with user input
    • Raw SQL with string interpolation
    • Insecure random number generation
    • Missing input validation
    """
  end

  defp gate_common_failures(:deterministic) do
    """
    • Non-deterministic compilation order
    • Timestamp-dependent code generation
    • Random seed dependencies
    • Environment-specific build steps
    • File system ordering dependencies
    """
  end

  defp gate_remediation(:compile_warnings) do
    """
    1. Run `mix compile --warnings-as-errors` to see all warnings
    2. Fix each warning:
       - Unused variables: prefix with _
       - Deprecated calls: update to new API
       - Unreachable code: remove or fix logic
    3. For false positives: add @dialyzer annotations
    4. Verify with `mix compile --force`

    Example fixes:
    ```elixir
    # Before: unused variable
    def process({data, metadata}) do
      data |> transform()
    end

    # After: indicate intentional
    def process({data, _metadata}) do
      data |> transform()
    end
    ```
    """
  end

  defp gate_remediation(:format) do
    """
    1. Run `mix format` to auto-fix formatting
    2. Verify changes: `git diff`
    3. Check project settings in `.formatter.exs`
    4. Configure editor for format-on-save
    5. Run `mix format --check-formatted` to verify

    Pro tip: Set up pre-commit formatting:
    ```bash
    # Add to .git/hooks/pre-commit
    mix format --check-formatted || {
      echo "Files need formatting, run: mix format"
      exit 1
    }
    ```
    """
  end

  defp gate_remediation(:credo) do
    """
    1. Run `mix credo --strict` to see all issues
    2. Use `mix credo explain ISSUE` for detailed help
    3. Fix issues by priority (high → low)
    4. For intentional exceptions: add inline disables
       `# credo:disable-for-next-line ModuleName.RuleName`
    5. Review .credo.exs for project-specific config

    Common fixes:
    - Break long functions into smaller ones
    - Add @moduledoc and @doc annotations
    - Reduce cyclomatic complexity
    - Use consistent naming
    """
  end

  defp gate_remediation(:tests) do
    """
    1. Run `mix test` to see failing tests
    2. Run specific test: `mix test path/to/test.exs:line`
    3. Debug failures:
       - Check test setup/teardown
       - Verify test data and fixtures
       - Review async: true issues
    4. For flaky tests: use `mix test --repeat-until-failure`
    5. Update test dependencies if needed

    Test debugging tips:
    - Use `IO.inspect` for debugging test data
    - Check `test/support/` for helper modules
    - Verify database is in correct state
    """
  end

  defp gate_remediation(:coverage) do
    """
    1. Run `mix test --cover` to see coverage report
    2. Identify uncovered lines in coverage output
    3. Add tests for uncovered code:
       - Critical business logic first
       - Error handling paths
       - Edge cases and boundary conditions
    4. Aim for 80%+ coverage on important modules
    5. Use `mix test --cover --export-coverage default` for detailed analysis

    Coverage strategies:
    - Test both success and failure cases
    - Cover all public function branches
    - Include integration tests for workflows
    """
  end

  defp gate_remediation(:deps) do
    """
    1. Run `mix deps.audit` to see vulnerabilities
    2. Update vulnerable dependencies:
       `mix deps.update PACKAGE_NAME`
    3. Review security advisories for impact
    4. Test after updates to ensure compatibility
    5. For unmaintained deps: consider alternatives

    Dependency management:
    - Pin exact versions for security-critical deps
    - Regularly run `mix hex.outdated`
    - Monitor security mailing lists
    - Use `mix deps.tree` to understand transitive deps
    """
  end

  defp gate_remediation(:security) do
    """
    1. Review flagged files for security issues
    2. Fix hardcoded secrets:
       - Move to environment variables
       - Use secret management systems
    3. Replace unsafe patterns:
       - `String.to_atom/1` → `String.to_existing_atom/1`
       - Raw SQL → parameterized queries
    4. Add input validation and sanitization
    5. Run security tools: `mix sobelow` if available

    Security best practices:
    - Never commit secrets to git
    - Validate all user input
    - Use prepared statements for SQL
    - Follow OWASP guidelines
    """
  end

  defp gate_remediation(:deterministic) do
    """
    1. Clear build artifacts: `mix clean`
    2. Rebuild from scratch: `mix compile --force`
    3. Check for non-deterministic patterns:
       - Map iteration order
       - Timestamp-based generation
       - Random number usage
    4. Ensure consistent environment
    5. Test with multiple clean builds

    Deterministic build tips:
    - Sort collections before processing
    - Use fixed seeds for any randomness
    - Avoid file system ordering dependencies
    - Pin all dependency versions
    """
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp show_help do
    Mix.shell().info("""
    #{@moduledoc}

    ## Available Gates

    #{format_available_gates()}

    ## Output Formats

    - text: Human-readable explanations (default)
    - markdown: Markdown formatted documentation
    - json: Machine-readable structured data

    ## Examples

        # Explain all failed gates from last run
        mix aiad.gates.explain

        # Get help for specific gate
        mix aiad.gates.explain --gate compile_warnings

        # Verbose explanation with examples
        mix aiad.gates.explain --gate credo --verbose

        # Generate markdown documentation
        mix aiad.gates.explain --format markdown --gate tests

        # Only show how to fix (skip descriptions)
        mix aiad.gates.explain --remediation-only
    """)
  end

  defp show_usage_hint do
    Mix.shell().info("""
    Usage examples:
      mix aiad.gates.explain --gate compile_warnings
      mix aiad.gates.explain --report .aiad/six_sigma_report.json
      mix aiad.gates.explain --verbose
    """)
  end

  defp format_available_gates do
    QualityGuards.all_gates()
    |> Enum.map(fn gate ->
      category = QualityGuards.gate_category(gate)
      priority = gate_priority(gate)
      "  - #{gate} (#{category}, #{priority} priority)"
    end)
    |> Enum.join("\\n")
  end

  defp gate_priority(:compile_warnings), do: "critical"
  defp gate_priority(:tests), do: "critical"
  defp gate_priority(:security), do: "high"
  defp gate_priority(:deps), do: "high"
  defp gate_priority(:format), do: "medium"
  defp gate_priority(:credo), do: "medium"
  defp gate_priority(:coverage), do: "medium"
  defp gate_priority(:deterministic), do: "low"

  defp sort_gates_by_priority(gates) do
    priority_order = %{"critical" => 0, "high" => 1, "medium" => 2, "low" => 3}

    Enum.sort_by(gates, fn gate ->
      priority_order[gate_priority(gate)]
    end)
  end

  defp format_gates_by_category(gates, category) do
    gates
    |> Enum.filter(&(QualityGuards.gate_category(&1) == category))
    |> Enum.map(&to_string/1)
    |> case do
      [] -> "none"
      list -> Enum.join(list, ", ")
    end
  end

  defp format_gate_name(gate) do
    gate
    |> to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp load_report(nil), do: nil

  defp load_report(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        case Jason.decode(content, keys: :atoms) do
          {:ok, data} -> data
          {:error, reason} ->
            Mix.shell().error("Failed to parse report JSON: #{inspect(reason)}")
            System.halt(1)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to read report file: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp find_recent_report do
    report_paths = [
      ".aiad/six_sigma_report.json",
      ".aiad/reports/six-sigma/six-sigma.json",
      ".aiad/reports/six-sigma/pre-push-report.json"
    ]

    Enum.find_value(report_paths, fn path ->
      if File.exists?(path) do
        load_report(path)
      end
    end)
  end

  defp gate_detailed_analysis(gate), do: gate_description(gate)
  defp gate_examples(gate), do: gate_remediation(gate)
  defp gate_references(gate), do: "See AIAD SIX SIGMA documentation for #{gate}"

  defp gate_common_failures_list(gate) do
    gate_common_failures(gate)
    |> String.split("\\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp gate_remediation_steps(gate) do
    gate_remediation(gate)
    |> String.split("\\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp gate_examples_list(gate), do: [gate_examples(gate)]
  defp gate_references_list(gate), do: [gate_references(gate)]
end
