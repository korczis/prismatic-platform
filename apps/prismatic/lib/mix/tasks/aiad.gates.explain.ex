defmodule Mix.Tasks.Aiad.Gates.Explain do
  @moduledoc """
  AIAD Quality Gate Explanation - Detailed failure analysis and remediation guidance.

  Provides comprehensive explanations for quality gate failures, including:
  - Root cause analysis
  - Step-by-step remediation instructions
  - Code examples
  - Related documentation links

  ## Usage

      # Explain all failed gates from last run
      mix aiad.gates.explain

      # Explain specific gate
      mix aiad.gates.explain --gate compile_warnings

      # Explain from JSON report file
      mix aiad.gates.explain --report six_sigma_report.json

      # Output to file
      mix aiad.gates.explain --output remediation.md

      # Verbose mode with code examples
      mix aiad.gates.explain --verbose

  ## Available Gates

  - `compile_warnings` - Compilation warning details
  - `format` - Code formatting issues
  - `credo` - Static analysis findings
  - `tests` - Test failure analysis
  - `coverage` - Coverage gap identification
  - `deps` - Dependency vulnerability details
  - `security` - Security issue explanations
  - `deterministic` - Build reproducibility issues
  """

  use Mix.Task

  alias Prismatic.AIAD.QualityGuards

  @shortdoc "Explain quality gate failures with remediation guidance"

  @impl Mix.Task
  def run(args) do
    {opts, _rest, _invalid} =
      OptionParser.parse(args,
        strict: [
          gate: :string,
          report: :string,
          output: :string,
          verbose: :boolean
        ],
        aliases: [
          g: :gate,
          r: :report,
          o: :output,
          v: :verbose
        ]
      )

    specific_gate = Keyword.get(opts, :gate)
    report_file = Keyword.get(opts, :report)
    output_file = Keyword.get(opts, :output)
    verbose = Keyword.get(opts, :verbose, false)

    # Get results either from file or by running gates
    results = get_results(report_file, specific_gate)

    case results do
      {:ok, gate_results} ->
        explanation = generate_explanation(gate_results, specific_gate, verbose)
        display_or_write_explanation(explanation, output_file)

      {:error, reason} ->
        Mix.shell().error("Failed to get gate results: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  # ===========================================================================
  # Result Fetching
  # ===========================================================================

  defp get_results(nil, nil) do
    # Run all gates and get results
    case QualityGuards.run_all_gates(:ci, parallel: true) do
      {:ok, %{results: results}} -> {:ok, results}
      error -> error
    end
  end

  defp get_results(nil, gate_string) do
    # Run specific gate
    gate = String.to_existing_atom(gate_string)

    case QualityGuards.run_gate(gate) do
      {:ok, result} -> {:ok, %{gate => result}}
      error -> error
    end
  rescue
    ArgumentError ->
      {:error, "Invalid gate name: #{gate_string}"}
  end

  defp get_results(report_file, _gate) do
    # Load from JSON report
    case File.read(report_file) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, %{"gates" => gates}} ->
            results =
              gates
              |> Enum.map(fn gate_data ->
                gate_name = String.to_existing_atom(gate_data["name"])

                result = %{
                  gate: gate_name,
                  status: String.to_existing_atom(gate_data["status"]),
                  message: gate_data["message"],
                  duration_ms: gate_data["duration_ms"],
                  violations: gate_data["violations"] || [],
                  metadata: gate_data["metadata"] || %{}
                }

                {gate_name, result}
              end)
              |> Map.new()

            {:ok, results}

          _ ->
            {:error, "Invalid report format"}
        end

      {:error, reason} ->
        {:error, "Failed to read report file: #{inspect(reason)}"}
    end
  end

  # ===========================================================================
  # Explanation Generation
  # ===========================================================================

  defp generate_explanation(results, specific_gate, verbose) do
    failed_results =
      results
      |> Enum.filter(fn {gate, result} ->
        result.status in [:fail, :error] &&
          (is_nil(specific_gate) || to_string(gate) == specific_gate)
      end)

    if Enum.empty?(failed_results) do
      """
      # Quality Gate Status: ALL PASSED

      No quality gate failures detected. All gates are passing.

      ## Available Gates

      #{list_available_gates()}
      """
    else
      """
      # AIAD Quality Gate Failure Explanation

      **Generated**: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}
      **Failed Gates**: #{length(failed_results)}

      ---

      #{generate_gate_explanations(failed_results, verbose)}
      """
    end
  end

  defp generate_gate_explanations(failed_results, verbose) do
    failed_results
    |> Enum.map(fn {gate, result} ->
      generate_single_gate_explanation(gate, result, verbose)
    end)
    |> Enum.join("\n---\n\n")
  end

  defp generate_single_gate_explanation(gate, result, verbose) do
    """
    ## #{format_gate_name(gate)}

    **Status**: #{String.upcase(to_string(result.status))}
    **Message**: #{result.message}
    **Category**: #{QualityGuards.gate_category(gate)}

    ### What This Gate Checks

    #{gate_description(gate)}

    ### Current Violations (#{length(result.violations)})

    #{format_violations(result.violations, verbose)}

    ### Root Cause Analysis

    #{root_cause_analysis(gate, result)}

    ### Remediation Steps

    #{remediation_steps(gate, result, verbose)}

    ### Prevention

    #{prevention_tips(gate)}

    ### Related Documentation

    #{related_docs(gate)}
    """
  end

  defp format_gate_name(gate) do
    gate
    |> to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp format_violations([], _verbose), do: "_No specific violations recorded_"

  defp format_violations(violations, verbose) do
    limit = if verbose, do: 20, else: 5

    formatted =
      violations
      |> Enum.take(limit)
      |> Enum.with_index(1)
      |> Enum.map(fn {v, idx} ->
        case v do
          %{file: file, line: line, message: msg} ->
            "#{idx}. `#{file}:#{line}`\n   #{msg}"

          %{file: file, message: msg} ->
            "#{idx}. `#{file}`\n   #{msg}"

          %{file: file} ->
            "#{idx}. `#{file}`"

          %{message: msg} ->
            "#{idx}. #{msg}"

          %{type: type} = v ->
            "#{idx}. [#{type}] #{Map.get(v, :message, inspect(v))}"

          _ ->
            "#{idx}. #{inspect(v)}"
        end
      end)
      |> Enum.join("\n\n")

    remaining = length(violations) - limit

    if remaining > 0 do
      formatted <> "\n\n_... and #{remaining} more violations_"
    else
      formatted
    end
  end

  # ===========================================================================
  # Gate-Specific Content
  # ===========================================================================

  defp gate_description(:compile_warnings) do
    """
    The Compile Warnings gate ensures zero compilation warnings across all environments.
    Warnings often indicate:
    - Unused variables or imports
    - Deprecated function calls
    - Type mismatches detectable at compile time
    - Module attribute issues
    """
  end

  defp gate_description(:format) do
    """
    The Format gate ensures consistent code formatting across the codebase.
    This includes:
    - Proper indentation
    - Line length limits
    - Consistent spacing
    - Import organization
    """
  end

  defp gate_description(:credo) do
    """
    The Credo gate performs static analysis to detect:
    - Code complexity issues
    - Readability problems
    - Consistency violations
    - Potential bugs and anti-patterns
    - Design issues
    """
  end

  defp gate_description(:tests) do
    """
    The Tests gate verifies that all tests pass:
    - Unit tests
    - Integration tests
    - Property-based tests
    - Doctests
    """
  end

  defp gate_description(:coverage) do
    """
    The Coverage gate ensures adequate test coverage:
    - Measures line coverage percentage
    - Identifies untested code paths
    - Enforces minimum coverage thresholds
    """
  end

  defp gate_description(:deps) do
    """
    The Deps gate audits dependencies for:
    - Known security vulnerabilities
    - Outdated packages with security patches
    - Unmaintained dependencies
    """
  end

  defp gate_description(:security) do
    """
    The Security gate scans for common vulnerabilities:
    - Hardcoded secrets and credentials
    - Unsafe atom creation (memory exhaustion)
    - SQL injection patterns
    - XSS vulnerabilities
    """
  end

  defp gate_description(:deterministic) do
    """
    The Deterministic gate verifies reproducible builds:
    - Consistent compilation output
    - No non-deterministic code generation
    - Stable artifact checksums
    """
  end

  defp root_cause_analysis(:compile_warnings, result) do
    warnings = Map.get(result.metadata, :warning_count, 0)

    """
    **Warning Count**: #{warnings}

    Common causes:
    1. **Unused Variables**: Variables defined but never used
    2. **Deprecated Functions**: Using deprecated API calls
    3. **Pattern Match Warnings**: Unreachable clauses or redundant matches
    4. **Module Warnings**: Missing callbacks, undefined functions
    5. **Type Warnings**: Obvious type mismatches

    Review the warnings output for specific file locations and messages.
    """
  end

  defp root_cause_analysis(:format, result) do
    count = Map.get(result.metadata, :unformatted_count, 0)

    """
    **Unformatted Files**: #{count}

    Common causes:
    1. **New Files**: Newly created files not yet formatted
    2. **Manual Edits**: Manual editing without format-on-save
    3. **Merge Conflicts**: Resolved conflicts not re-formatted
    4. **External Code**: Copied code from external sources

    All listed files need to be run through `mix format`.
    """
  end

  defp root_cause_analysis(:credo, result) do
    count = Map.get(result.metadata, :issue_count, 0)

    """
    **Issue Count**: #{count}

    Credo issues fall into categories:
    1. **Consistency**: Code style inconsistencies
    2. **Readability**: Hard-to-read code patterns
    3. **Refactoring**: Opportunities for improvement
    4. **Warning**: Potential bugs or issues
    5. **Design**: Architectural concerns

    Run `mix credo explain [check_name]` for detailed explanations.
    """
  end

  defp root_cause_analysis(:tests, result) do
    stats = result.metadata

    """
    **Test Stats**: #{Map.get(stats, :total, 0)} total, #{Map.get(stats, :failures, 0)} failures

    Common causes:
    1. **Assertion Failures**: Expected vs actual value mismatches
    2. **Timeout Errors**: Tests taking too long
    3. **Setup Failures**: Database or mock setup issues
    4. **Race Conditions**: Async test timing issues
    5. **Missing Fixtures**: Required test data not available

    Run `mix test --failed` to re-run only failed tests.
    """
  end

  defp root_cause_analysis(:coverage, result) do
    pct = Map.get(result.metadata, :coverage_pct, 0)
    threshold = Map.get(result.metadata, :threshold, 80)

    """
    **Current Coverage**: #{pct}%
    **Required Threshold**: #{threshold}%
    **Gap**: #{threshold - pct}%

    Low coverage typically indicates:
    1. **New Code**: Recently added code without tests
    2. **Error Paths**: Exception handlers not tested
    3. **Edge Cases**: Boundary conditions not covered
    4. **Dead Code**: Unreachable code paths
    """
  end

  defp root_cause_analysis(:deps, result) do
    count = Map.get(result.metadata, :vulnerability_count, 0)

    """
    **Vulnerabilities Found**: #{count}

    Dependency vulnerabilities may include:
    1. **Known CVEs**: Publicly disclosed security issues
    2. **Outdated Versions**: Old versions with known fixes
    3. **Transitive Dependencies**: Vulnerabilities in nested deps
    """
  end

  defp root_cause_analysis(:security, result) do
    count = Map.get(result.metadata, :issue_count, 0)

    """
    **Security Issues Found**: #{count}

    Common security issues:
    1. **Hardcoded Secrets**: API keys, passwords in source
    2. **Unsafe Atoms**: `String.to_atom/1` allowing memory exhaustion
    3. **SQL Injection**: String interpolation in SQL queries
    4. **Path Traversal**: User input in file paths
    """
  end

  defp root_cause_analysis(:deterministic, _result) do
    """
    Non-deterministic builds may be caused by:
    1. **Timestamps**: Compilation timestamps in output
    2. **Random Values**: Random generation at compile time
    3. **Environment Variables**: Env-dependent compilation
    4. **File Ordering**: Non-deterministic file processing order
    """
  end

  defp remediation_steps(:compile_warnings, _result, verbose) do
    base = """
    1. Run `mix compile --warnings-as-errors --force` to see all warnings
    2. Address each warning in order of severity
    3. For unused variables, prefix with underscore: `_unused`
    4. For deprecated functions, update to recommended alternatives
    5. For type warnings, add proper typespecs or fix the types
    """

    if verbose do
      base <>
        """

        ### Code Examples

        **Fixing unused variable:**
        ```elixir
        # Before (warning)
        def example(value) do
          result = compute(value)
          :ok
        end

        # After (no warning)
        def example(value) do
          _result = compute(value)
          :ok
        end
        ```
        """
    else
      base
    end
  end

  defp remediation_steps(:format, _result, _verbose) do
    """
    1. Run `mix format` to auto-fix all formatting issues
    2. Configure editor for format-on-save:
       - VS Code: `"editor.formatOnSave": true`
       - Vim: Use `mix_format.vim` plugin
    3. Add pre-commit hook to auto-format
    4. Review `.formatter.exs` for project settings
    """
  end

  defp remediation_steps(:credo, _result, verbose) do
    base = """
    1. Run `mix credo --strict` to see all issues
    2. Run `mix credo explain [CheckName]` for specific guidance
    3. Fix issues in priority order (design > warning > refactoring)
    4. For intentional exceptions, add inline comments:
       `# credo:disable-for-next-line Credo.Check.Name`
    """

    if verbose do
      base <>
        """

        ### Common Fixes

        **Complexity (ABC size):**
        - Extract helper functions
        - Use pattern matching instead of conditionals
        - Apply single responsibility principle

        **Readability:**
        - Use descriptive variable names
        - Add documentation
        - Simplify nested structures
        """
    else
      base
    end
  end

  defp remediation_steps(:tests, _result, verbose) do
    base = """
    1. Run `mix test --failed` to focus on failures
    2. Check test output for assertion details
    3. Verify test fixtures and mocks are current
    4. For async issues, use `async: false` temporarily
    5. For timeouts, increase timeout or optimize code
    """

    if verbose do
      base <>
        """

        ### Debugging Tips

        - Use `IO.inspect/2` with labels for debugging
        - Run single test: `mix test test/path/file_test.exs:42`
        - Use `--trace` for detailed output
        - Check `test/support/` for shared setup
        """
    else
      base
    end
  end

  defp remediation_steps(:coverage, _result, _verbose) do
    """
    1. Run `mix test --cover` to generate coverage report
    2. Focus on critical business logic first
    3. Add tests for error paths and edge cases
    4. Consider removing dead code instead of testing it
    5. Use property-based testing for better coverage
    """
  end

  defp remediation_steps(:deps, _result, _verbose) do
    """
    1. Run `mix deps.audit` to see vulnerability details
    2. Update vulnerable dependencies: `mix deps.update [dep_name]`
    3. Check for security advisories on Hex.pm
    4. For unmaintained deps, consider alternatives
    5. Lock versions with `~>` to allow patch updates
    """
  end

  defp remediation_steps(:security, _result, verbose) do
    base = """
    1. **Hardcoded Secrets**: Move to environment variables
    2. **Unsafe Atoms**: Use `String.to_existing_atom/1` with whitelist
    3. **SQL Injection**: Use parameterized queries
    4. Review each flagged file and apply appropriate fix
    """

    if verbose do
      base <>
        """

        ### Code Examples

        **Safe Atom Conversion:**
        ```elixir
        # UNSAFE (doc example only — never invoked; # ZERO:TO_ATOM_OK)
        String.to_atom(user_input)

        # SAFE
        @allowed_atoms ~w(option_a option_b option_c)a
        if user_input in @allowed_atoms, do: String.to_existing_atom(user_input)
        ```

        **Parameterized SQL:**
        ```elixir
        # UNSAFE
        Repo.query("SELECT * FROM users WHERE id = \#{id}")

        # SAFE
        Repo.query("SELECT * FROM users WHERE id = $1", [id])
        ```
        """
    else
      base
    end
  end

  defp remediation_steps(:deterministic, _result, _verbose) do
    """
    1. Run `mix clean` to clear build artifacts
    2. Rebuild with `mix compile --force`
    3. Check for `NaiveDateTime.utc_now()` or `:rand` at compile time
    4. Ensure file processing is sorted
    5. Avoid environment-dependent compilation
    """
  end

  defp prevention_tips(:compile_warnings) do
    """
    - Enable warnings-as-errors in CI
    - Use strict compiler options
    - Address warnings immediately, don't accumulate
    - Configure editor to show warnings inline
    """
  end

  defp prevention_tips(:format) do
    """
    - Enable format-on-save in editor
    - Add pre-commit hook for formatting
    - Include `mix format --check-formatted` in CI
    - Review `.formatter.exs` for team conventions
    """
  end

  defp prevention_tips(:credo) do
    """
    - Run Credo locally before pushing
    - Configure `.credo.exs` for project needs
    - Address issues during code review
    - Use Credo's explain feature for learning
    """
  end

  defp prevention_tips(:tests) do
    """
    - Write tests before or with code (TDD)
    - Run tests before committing
    - Use CI to catch test failures early
    - Maintain test fixtures and factories
    """
  end

  defp prevention_tips(:coverage) do
    """
    - Set coverage thresholds in CI
    - Review coverage reports regularly
    - Focus on critical path coverage
    - Use mutation testing for quality assessment
    """
  end

  defp prevention_tips(:deps) do
    """
    - Run `mix deps.audit` regularly
    - Enable Dependabot or similar tools
    - Subscribe to security advisories
    - Keep dependencies up to date
    """
  end

  defp prevention_tips(:security) do
    """
    - Use security linters (Sobelow)
    - Code review for security patterns
    - Never commit secrets to version control
    - Use environment variables for configuration
    """
  end

  defp prevention_tips(:deterministic) do
    """
    - Avoid compile-time randomness
    - Sort file processing explicitly
    - Use reproducible build practices
    - Test builds in clean environments
    """
  end

  defp related_docs(:compile_warnings) do
    """
    - [Elixir Compiler Warnings](https://hexdocs.pm/elixir/Code.html#module-compiler-options)
    - [Dialyzer Integration](https://hexdocs.pm/dialyxir)
    """
  end

  defp related_docs(:format) do
    """
    - [Mix Format](https://hexdocs.pm/mix/Mix.Tasks.Format.html)
    - [Formatter Configuration](https://hexdocs.pm/elixir/Code.html#format_string!/2)
    """
  end

  defp related_docs(:credo) do
    """
    - [Credo Documentation](https://hexdocs.pm/credo)
    - [Credo Checks Reference](https://hexdocs.pm/credo/Credo.Check.html)
    """
  end

  defp related_docs(:tests) do
    """
    - [ExUnit Documentation](https://hexdocs.pm/ex_unit)
    - [Testing Guide](https://elixir-lang.org/getting-started/mix-otp/docs-tests-and-with.html)
    """
  end

  defp related_docs(:coverage) do
    """
    - [Mix Test Coverage](https://hexdocs.pm/mix/Mix.Tasks.Test.html#module-coverage)
    - [ExCoveralls](https://hexdocs.pm/excoveralls)
    """
  end

  defp related_docs(:deps) do
    """
    - [Mix Deps](https://hexdocs.pm/mix/Mix.Tasks.Deps.html)
    - [Hex Security](https://hex.pm/docs/security)
    """
  end

  defp related_docs(:security) do
    """
    - [Sobelow Security Scanner](https://hexdocs.pm/sobelow)
    - [OWASP Elixir Guidelines](https://cheatsheetseries.owasp.org/cheatsheets/Elixir_Security_Cheat_Sheet.html)
    """
  end

  defp related_docs(:deterministic) do
    """
    - [Reproducible Builds](https://reproducible-builds.org/)
    - [Elixir Release Documentation](https://hexdocs.pm/mix/Mix.Tasks.Release.html)
    """
  end

  defp list_available_gates do
    QualityGuards.all_gates()
    |> Enum.map(fn gate ->
      "- `#{gate}` - #{gate_description(gate) |> String.split("\n") |> List.first()}"
    end)
    |> Enum.join("\n")
  end

  # ===========================================================================
  # Output
  # ===========================================================================

  defp display_or_write_explanation(explanation, nil) do
    Mix.shell().info(explanation)
  end

  defp display_or_write_explanation(explanation, output_file) do
    File.write!(output_file, explanation)
    Mix.shell().info("Explanation written to: #{output_file}")
  end
end
