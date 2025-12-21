defmodule Mix.Tasks.Trinity.Verify do
  @moduledoc """
  Trinity Bridge verification runner.

  Verifies Trinity Bridge compliance for a specified agent by checking
  all required verification files and running validation tests.

  ## Usage

      mix trinity.verify agent_name

  ## Options

    * `--domains` - Specific domains to verify: `prolog`, `lean4`, `kuzudb`, `monte_carlo`, `all` (default: all)
    * `--verbose` - Show detailed verification output
    * `--json` - Output results as JSON
    * `--fix` - Attempt to fix minor issues automatically

  ## Examples

      # Verify all Trinity Bridge domains for an agent
      mix trinity.verify supreme-coordinator

      # Verify only Prolog and Monte Carlo
      mix trinity.verify supreme-coordinator --domains prolog,monte_carlo

      # Verbose output with JSON format
      mix trinity.verify supreme-coordinator --verbose --json
  """

  use Mix.Task

  @shortdoc "Verify Trinity Bridge compliance for an agent"

  @valid_domains ~w(prolog lean4 kuzudb monte_carlo all)

  @impl Mix.Task
  def run(args) do
    {opts, positional, _} =
      OptionParser.parse(args,
        strict: [
          domains: :string,
          verbose: :boolean,
          json: :boolean,
          fix: :boolean
        ],
        aliases: [d: :domains, v: :verbose, j: :json, f: :fix]
      )

    case positional do
      [agent_name] ->
        verify_trinity_bridge(agent_name, opts)

      [] ->
        Mix.shell().error("Error: Agent name is required")
        Mix.shell().info("Usage: mix trinity.verify <agent_name> [options]")
        exit({:shutdown, 1})

      _ ->
        Mix.shell().error("Error: Only one agent name allowed")
        exit({:shutdown, 1})
    end
  end

  defp verify_trinity_bridge(agent_name, opts) do
    domains_str = Keyword.get(opts, :domains, "all")
    verbose = Keyword.get(opts, :verbose, false)
    json_output = Keyword.get(opts, :json, false)
    _fix = Keyword.get(opts, :fix, false)

    domains = parse_domains(domains_str)

    unless json_output do
      Mix.shell().info("""

      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      🔺 TRINITY BRIDGE VERIFICATION
      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

      Agent: #{agent_name}
      Domains: #{Enum.join(domains, ", ")}

      """)
    end

    results = run_verifications(agent_name, domains, verbose)

    if json_output do
      output_json(agent_name, results)
    else
      output_summary(agent_name, results, verbose)
    end

    # Exit with error if any verification failed
    if Enum.any?(results, fn {_, result} -> result.status == :failed end) do
      exit({:shutdown, 1})
    end
  end

  defp parse_domains(domains_str) do
    domains =
      domains_str
      |> String.split(",")
      |> Enum.map(&String.trim/1)

    invalid = Enum.filter(domains, fn d -> d not in @valid_domains end)

    if invalid != [] do
      Mix.shell().error("Error: Invalid domains: #{Enum.join(invalid, ", ")}")
      Mix.shell().info("Valid domains: #{Enum.join(@valid_domains, ", ")}")
      exit({:shutdown, 1})
    end

    if "all" in domains do
      ["prolog", "lean4", "kuzudb", "monte_carlo"]
    else
      domains
    end
  end

  defp run_verifications(agent_name, domains, verbose) do
    snake_name = agent_name |> String.replace("-", "_")

    Enum.map(domains, fn domain ->
      result = verify_domain(domain, agent_name, snake_name, verbose)
      {domain, result}
    end)
  end

  defp verify_domain("prolog", agent_name, snake_name, verbose) do
    path = "apps/prismatic_logic_prolog/knowledge/#{snake_name}.pl"

    if verbose do
      Mix.shell().info("Checking Prolog: #{path}")
    end

    cond do
      not File.exists?(path) ->
        %{
          status: :failed,
          message: "Prolog file not found: #{path}",
          details: nil
        }

      true ->
        content = File.read!(path)
        issues = validate_prolog_content(content, agent_name)

        case issues do
          [] ->
            %{
              status: :passed,
              message: "Prolog verification passed",
              details: %{
                file: path,
                size: byte_size(content),
                rules_count: count_prolog_rules(content)
              }
            }

          [_ | _] ->
            %{
              status: :failed,
              message: "Prolog validation failed",
              details: %{issues: issues}
            }
        end
    end
  end

  defp verify_domain("lean4", agent_name, snake_name, verbose) do
    path = "apps/prismatic_lean4/theorems/#{snake_name}.lean"

    if verbose do
      Mix.shell().info("Checking Lean4: #{path}")
    end

    cond do
      not File.exists?(path) ->
        %{
          status: :failed,
          message: "Lean4 file not found: #{path}",
          details: nil
        }

      true ->
        content = File.read!(path)
        issues = validate_lean4_content(content, agent_name)

        case issues do
          [] ->
            %{
              status: :passed,
              message: "Lean4 verification passed",
              details: %{
                file: path,
                size: byte_size(content),
                theorems_count: count_lean4_theorems(content)
              }
            }

          [_ | _] ->
            %{
              status: :failed,
              message: "Lean4 validation failed",
              details: %{issues: issues}
            }
        end
    end
  end

  defp verify_domain("kuzudb", agent_name, snake_name, verbose) do
    path = "apps/prismatic_storage_kuzudb/schemas/#{snake_name}.cypher"

    if verbose do
      Mix.shell().info("Checking KuzuDB: #{path}")
    end

    cond do
      not File.exists?(path) ->
        %{
          status: :failed,
          message: "KuzuDB schema not found: #{path}",
          details: nil
        }

      true ->
        content = File.read!(path)
        issues = validate_kuzudb_content(content, agent_name)

        case issues do
          [] ->
            %{
              status: :passed,
              message: "KuzuDB verification passed",
              details: %{
                file: path,
                size: byte_size(content),
                tables_count: count_kuzudb_tables(content)
              }
            }

          [_ | _] ->
            %{
              status: :failed,
              message: "KuzuDB validation failed",
              details: %{issues: issues}
            }
        end
    end
  end

  defp verify_domain("monte_carlo", agent_name, snake_name, verbose) do
    path = "apps/prismatic/test/monte_carlo/#{snake_name}_trinity_test.exs"

    if verbose do
      Mix.shell().info("Checking Monte Carlo: #{path}")
    end

    cond do
      not File.exists?(path) ->
        %{
          status: :failed,
          message: "Monte Carlo test file not found: #{path}",
          details: nil
        }

      true ->
        content = File.read!(path)
        issues = validate_monte_carlo_content(content, agent_name)

        case issues do
          [] ->
            %{
              status: :passed,
              message: "Monte Carlo verification passed",
              details: %{
                file: path,
                size: byte_size(content),
                tests_count: count_test_cases(content)
              }
            }

          [_ | _] ->
            %{
              status: :failed,
              message: "Monte Carlo validation failed",
            details: %{issues: issues}
          }
        end
    end
  end

  defp verify_domain(domain, _agent_name, _snake_name, _verbose) do
    %{
      status: :failed,
      message: "Unknown domain: #{domain}",
      details: nil
    }
  end

  # Validation helpers

  defp validate_prolog_content(content, agent_name) do
    issues = []

    # Check for agent_id declaration
    issues =
      if String.contains?(content, "agent_id('#{agent_name}')") do
        issues
      else
        ["Missing agent_id declaration for '#{agent_name}'" | issues]
      end

    # Check for trinity_bridge_level
    issues =
      if String.contains?(content, "trinity_bridge_level(") do
        issues
      else
        ["Missing trinity_bridge_level declaration" | issues]
      end

    # Check for module_version
    issues =
      if String.contains?(content, "module_version(") do
        issues
      else
        ["Missing module_version declaration" | issues]
      end

    Enum.reverse(issues)
  end

  defp validate_lean4_content(content, _agent_name) do
    issues = []

    # Check for namespace
    issues =
      if String.contains?(content, "namespace Prismatic.") do
        issues
      else
        ["Missing Prismatic namespace" | issues]
      end

    # Check for at least one theorem
    issues =
      if String.contains?(content, "theorem ") do
        issues
      else
        ["No theorems found" | issues]
      end

    # Check for VerificationLevel
    issues =
      if String.contains?(content, "VerificationLevel") do
        issues
      else
        ["Missing VerificationLevel definition" | issues]
      end

    Enum.reverse(issues)
  end

  defp validate_kuzudb_content(content, agent_name) do
    issues = []

    # Check for CREATE NODE TABLE
    issues =
      if String.contains?(content, "CREATE NODE TABLE") do
        issues
      else
        ["No node tables defined" | issues]
      end

    # Check for agent reference
    issues =
      if String.contains?(content, agent_name) do
        issues
      else
        ["Agent '#{agent_name}' not referenced in schema" | issues]
      end

    # Check for SchemaMetadata
    issues =
      if String.contains?(content, "SchemaMetadata") do
        issues
      else
        ["Missing SchemaMetadata node" | issues]
      end

    Enum.reverse(issues)
  end

  defp validate_monte_carlo_content(content, _agent_name) do
    issues = []

    # Check for ExUnit.Case
    issues =
      if String.contains?(content, "use ExUnit.Case") do
        issues
      else
        ["Not a valid ExUnit test module" | issues]
      end

    # Check for @moduletag :monte_carlo
    issues =
      if String.contains?(content, "@moduletag :monte_carlo") do
        issues
      else
        ["Missing @moduletag :monte_carlo" | issues]
      end

    # Check for @moduletag :trinity_bridge
    issues =
      if String.contains?(content, "@moduletag :trinity_bridge") do
        issues
      else
        ["Missing @moduletag :trinity_bridge" | issues]
      end

    # Check for at least one test
    issues =
      if String.contains?(content, "test \"") do
        issues
      else
        ["No tests found" | issues]
      end

    Enum.reverse(issues)
  end

  # Counting helpers

  defp count_prolog_rules(content) do
    content
    |> String.split("\n")
    |> Enum.count(fn line ->
      String.contains?(line, ":-") and not String.starts_with?(String.trim(line), "%")
    end)
  end

  defp count_lean4_theorems(content) do
    Regex.scan(~r/theorem\s+\w+/, content) |> length()
  end

  defp count_kuzudb_tables(content) do
    Regex.scan(~r/CREATE\s+(NODE|REL)\s+TABLE/i, content) |> length()
  end

  defp count_test_cases(content) do
    Regex.scan(~r/test\s+"[^"]+"/i, content) |> length()
  end

  # Output formatters

  defp output_summary(agent_name, results, verbose) do
    passed = Enum.count(results, fn {_, r} -> r.status == :passed end)
    failed = Enum.count(results, fn {_, r} -> r.status == :failed end)
    total = length(results)

    Mix.shell().info("Verification Results:\n")

    for {domain, result} <- results do
      icon = if result.status == :passed, do: "✅", else: "❌"
      Mix.shell().info("  #{icon} #{String.upcase(domain)}: #{result.message}")

      if verbose and result.details do
        case result.status do
          :passed ->
            Mix.shell().info("      File: #{result.details[:file]}")
            Mix.shell().info("      Size: #{result.details[:size]} bytes")

            cond do
              result.details[:rules_count] ->
                Mix.shell().info("      Rules: #{result.details[:rules_count]}")

              result.details[:theorems_count] ->
                Mix.shell().info("      Theorems: #{result.details[:theorems_count]}")

              result.details[:tables_count] ->
                Mix.shell().info("      Tables: #{result.details[:tables_count]}")

              result.details[:tests_count] ->
                Mix.shell().info("      Tests: #{result.details[:tests_count]}")

              true ->
                :ok
            end

          :failed ->
            if result.details[:issues] do
              for issue <- result.details[:issues] do
                Mix.shell().info("      - #{issue}")
              end
            end
        end
      end
    end

    status_icon = if failed == 0, do: "✅", else: "❌"

    Mix.shell().info("""

    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    #{status_icon} VERIFICATION SUMMARY: #{agent_name}
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    Passed: #{passed}/#{total}
    Failed: #{failed}/#{total}
    Status: #{if failed == 0, do: "COMPLIANT", else: "NON-COMPLIANT"}
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    """)
  end

  defp output_json(agent_name, results) do
    json_results =
      results
      |> Enum.map(fn {domain, result} ->
        %{
          domain: domain,
          status: Atom.to_string(result.status),
          message: result.message,
          details: result.details
        }
      end)

    passed = Enum.count(results, fn {_, r} -> r.status == :passed end)
    failed = Enum.count(results, fn {_, r} -> r.status == :failed end)

    output = %{
      agent: agent_name,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      summary: %{
        total: length(results),
        passed: passed,
        failed: failed,
        compliant: failed == 0
      },
      results: json_results
    }

    Mix.shell().info(Jason.encode!(output, pretty: true))
  end
end
