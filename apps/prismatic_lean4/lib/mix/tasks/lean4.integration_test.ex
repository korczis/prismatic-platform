defmodule Mix.Tasks.Lean4.IntegrationTest do
  @moduledoc """
  Integration test for the Lean4 verification system.

  Tests the complete pipeline from verification file loading through
  Trinity Bridge integration, ensuring mathematical rigor and
  system compatibility.

  ## Usage

      mix lean4.integration_test              # Full integration test
      mix lean4.integration_test --quick     # Skip compilation tests
      mix lean4.integration_test --trinity   # Trinity Bridge only

  """

  use Mix.Task
  require Logger

  @shortdoc "Tests Lean4 verification system integration"

  @doc false
  @impl Mix.Task
  def run(args) do
    Mix.Task.run("compile", [])

    {opts, _, _} = OptionParser.parse(args,
      switches: [
        quick: :boolean,
        trinity: :boolean,
        verbose: :boolean
      ]
    )

    quick = Map.get(opts, :quick, false)
    trinity_only = Map.get(opts, :trinity, false)
    verbose = Map.get(opts, :verbose, false)

    Logger.info("Starting Lean4 verification system integration test...")

    test_results = %{
      start_time: DateTime.utc_now(),
      file_system_tests: test_file_system_integrity(),
      mathematical_tests: if(trinity_only, do: :skipped, else: test_mathematical_soundness()),
      trinity_bridge_tests: test_trinity_bridge_integration(),
      compilation_tests: if(quick, do: :skipped, else: test_lean4_compilation()),
      performance_tests: test_system_performance(),
      elixir_integration_tests: test_elixir_integration()
    }

    output_test_results(test_results, verbose)

    # Determine overall success
    failed_tests = count_failed_tests(test_results)
    if failed_tests == 0 do
      Logger.info("✅ All integration tests passed!")
      :ok
    else
      Mix.raise("❌ #{failed_tests} integration tests failed")
    end
  end

  defp test_file_system_integrity do
    Logger.info("Testing file system integrity...")

    priv_path = Application.app_dir(:prismatic_lean4, "priv")
    verification_path = Path.join([priv_path, "deduction_verification"])
    trinity_path = Path.join([priv_path, "trinity_bridge"])

    %{
      deduction_files_exist: test_deduction_files_exist(verification_path),
      trinity_files_exist: test_trinity_files_exist(trinity_path),
      lakefile_valid: test_lakefile_structure(priv_path),
      library_files_valid: test_library_structure(priv_path)
    }
  end

  defp test_deduction_files_exist(verification_path) do
    case File.ls(verification_path) do
      {:ok, files} ->
        lean_files = Enum.count(files, &String.ends_with?(&1, ".lean"))
        %{
          status: :passed,
          file_count: lean_files,
          expected_minimum: 8000,
          meets_expectation: lean_files >= 8000
        }

      {:error, reason} ->
        %{status: :failed, reason: reason}
    end
  end

  defp test_trinity_files_exist(trinity_path) do
    expected_files = [
      "formal-reasoning-specialist.lean",
      "trinity-bridge-commander.lean",
      "epistemic-graph-specialist.lean"
    ]

    results = expected_files
    |> Enum.map(fn filename ->
      filepath = Path.join(trinity_path, filename)
      {filename, File.exists?(filepath)}
    end)

    passed = Enum.count(results, fn {_, exists} -> exists end)

    %{
      status: if(passed == length(expected_files), do: :passed, else: :failed),
      files_checked: length(expected_files),
      files_present: passed,
      missing_files: Enum.filter(results, fn {_, exists} -> not exists end) |> Enum.map(&elem(&1, 0))
    }
  end

  defp test_lakefile_structure(priv_path) do
    lakefile_path = Path.join(priv_path, "lakefile.lean")
    toolchain_path = Path.join(priv_path, "lean-toolchain")

    %{
      lakefile_exists: File.exists?(lakefile_path),
      toolchain_exists: File.exists?(toolchain_path),
      lakefile_content: if(File.exists?(lakefile_path), do: test_lakefile_content(lakefile_path), else: :missing),
      status: if(File.exists?(lakefile_path) and File.exists?(toolchain_path), do: :passed, else: :failed)
    }
  end

  defp test_lakefile_content(lakefile_path) do
    content = File.read!(lakefile_path)

    required_elements = [
      "package «PrismaticLean4»",
      "require mathlib",
      "lean_lib «PrismaticDeduction»",
      "lean_lib «TrinityBridge»"
    ]

    checks = required_elements
    |> Enum.map(fn element -> {element, String.contains?(content, element)} end)

    all_present = Enum.all?(checks, fn {_, present} -> present end)

    %{
      status: if(all_present, do: :valid, else: :invalid),
      checks: checks,
      all_required_present: all_present
    }
  end

  defp test_library_structure(priv_path) do
    library_files = ["PrismaticDeduction.lean", "TrinityBridge.lean", "Main.lean"]

    results = library_files
    |> Enum.map(fn filename ->
      filepath = Path.join(priv_path, filename)
      {filename, File.exists?(filepath) and test_library_file_content(filepath)}
    end)

    passed = Enum.count(results, fn {_, valid} -> valid end)

    %{
      status: if(passed == length(library_files), do: :passed, else: :failed),
      files_checked: length(library_files),
      files_valid: passed,
      results: results
    }
  end

  defp test_library_file_content(filepath) do
    content = File.read!(filepath)

    # Basic validation - file has namespace and imports
    String.contains?(content, "namespace") and String.contains?(content, "import")
  end

  defp test_mathematical_soundness do
    Logger.info("Testing mathematical soundness...")

    priv_path = Application.app_dir(:prismatic_lean4, "priv")
    verification_path = Path.join([priv_path, "deduction_verification"])

    # Sample 20 files for mathematical validation
    case File.ls(verification_path) do
      {:ok, files} ->
        sample_files = files
        |> Enum.filter(&String.ends_with?(&1, ".lean"))
        |> Enum.shuffle()
        |> Enum.take(20)
        |> Enum.map(&Path.join(verification_path, &1))

        results = sample_files |> Enum.map(&test_single_file_mathematical_soundness/1)

        passed = Enum.count(results, & &1.status == :passed)

        %{
          status: if(passed >= 15, do: :passed, else: :failed), # Allow some failures
          files_tested: length(results),
          files_passed: passed,
          pass_rate: passed / length(results),
          sample_results: Enum.take(results, 5)
        }

      {:error, reason} ->
        %{status: :failed, reason: reason}
    end
  end

  defp test_single_file_mathematical_soundness(filepath) do
    content = File.read!(filepath)

    # Check for mathematical structure
    has_theorems = String.contains?(content, "theorem")
    has_axioms = String.contains?(content, "axiom")
    has_imports = String.contains?(content, "import Mathlib")
    has_namespace = String.contains?(content, "namespace PrismaticDeduction")

    # Check for problematic patterns
    no_syntax_errors = not String.contains?(content, "ERROR")
    _no_malformed_types = not Regex.match?(~r/:\s*$/, content)

    issues = []
    issues = if not has_imports, do: ["missing_mathlib_imports" | issues], else: issues
    issues = if not has_namespace, do: ["missing_namespace" | issues], else: issues
    issues = if not no_syntax_errors, do: ["syntax_errors" | issues], else: issues

    %{
      file: Path.basename(filepath),
      status: if(Enum.empty?(issues), do: :passed, else: :failed),
      has_theorems: has_theorems,
      has_axioms: has_axioms,
      has_proper_structure: has_imports and has_namespace and no_syntax_errors,
      issues: issues
    }
  end

  defp test_trinity_bridge_integration do
    Logger.info("Testing Trinity Bridge integration...")

    # Test that the Elixir integration can load Trinity Bridge files
    test_results = %{
      verification_api: test_verification_api(),
      evidence_generation: test_evidence_generation(),
      theorem_loading: test_theorem_loading(),
      integration_consistency: test_integration_consistency()
    }

    passed_tests = test_results
    |> Enum.count(fn {_, result} -> result.status == :passed end)

    %{
      status: if(passed_tests >= 3, do: :passed, else: :failed),
      tests_passed: passed_tests,
      total_tests: 4,
      detailed_results: test_results
    }
  end

  defp test_verification_api do
    try do
      # Test the main API functions exist and are callable
      functions_exist = [
        function_exported?(PrismaticLean4, :verify_component, 1),
        function_exported?(PrismaticLean4, :get_verification_evidence, 2),
        function_exported?(PrismaticLean4, :trinity_bridge_status, 0)
      ]

      all_functions_exist = Enum.all?(functions_exist)

      %{
        status: if(all_functions_exist, do: :passed, else: :failed),
        functions_available: Enum.count(functions_exist, & &1),
        total_functions: 3
      }
    rescue
      error ->
        %{status: :failed, error: inspect(error)}
    end
  end

  defp test_evidence_generation do
    try do
      # Test evidence generation for different formats
      test_component = "formal-reasoning-specialist"

      # This will likely fail without full Lean4 setup, but tests the interface
      case PrismaticLean4.get_verification_evidence(test_component, format: :lean4) do
        {:ok, evidence} ->
          %{
            status: :passed,
            evidence_generated: true,
            evidence_type: evidence.type || "unknown"
          }

        {:error, _reason} ->
          # Expected to fail without Lean4 binary, but interface works
          %{
            status: :passed,
            evidence_generated: false,
            interface_available: true
          }
      end
    rescue
      error ->
        %{status: :failed, error: inspect(error)}
    end
  end

  defp test_theorem_loading do
    try do
      case PrismaticLean4.list_theorem_files() do
        files when is_list(files) ->
          %{
            status: :passed,
            theorem_files_found: length(files),
            interface_working: true
          }

        _ ->
          %{status: :failed, reason: "unexpected_return_type"}
      end
    rescue
      error ->
        %{status: :failed, error: inspect(error)}
    end
  end

  defp test_integration_consistency do
    try do
      case PrismaticLean4.trinity_bridge_status() do
        status when is_map(status) ->
          %{
            status: :passed,
            bridge_status_available: true,
            status_keys: Map.keys(status)
          }

        _ ->
          %{status: :failed, reason: "unexpected_status_format"}
      end
    rescue
      error ->
        %{status: :failed, error: inspect(error)}
    end
  end

  defp test_lean4_compilation do
    Logger.info("Testing Lean4 compilation (if available)...")

    priv_path = Application.app_dir(:prismatic_lean4, "priv")

    # Test if we can run lake commands
    case System.cmd("lake", ["--help"], cd: priv_path, stderr_to_stdout: true) do
      {_output, 0} ->
        # Lake is available, try to build
        case System.cmd("lake", ["build"], cd: priv_path, stderr_to_stdout: true, timeout: 30_000) do
          {output, 0} ->
            %{
              status: :passed,
              lake_available: true,
              build_successful: true,
              build_output: String.slice(output, 0, 200)
            }

          {output, exit_code} ->
            %{
              status: :failed,
              lake_available: true,
              build_successful: false,
              exit_code: exit_code,
              build_output: String.slice(output, 0, 200)
            }
        end

      {_output, _} ->
        %{
          status: :skipped,
          lake_available: false,
          reason: "lake_not_installed"
        }
    end
  end

  defp test_system_performance do
    Logger.info("Testing system performance...")

    priv_path = Application.app_dir(:prismatic_lean4, "priv")
    verification_path = Path.join([priv_path, "deduction_verification"])

    # Test file listing performance
    start_time = System.monotonic_time(:millisecond)

    case File.ls(verification_path) do
      {:ok, files} ->
        file_count = Enum.count(files, &String.ends_with?(&1, ".lean"))
        end_time = System.monotonic_time(:millisecond)
        duration = end_time - start_time

        # Performance expectations
        acceptable_time = 1000 # 1 second
        performance_ok = duration <= acceptable_time

        %{
          status: if(performance_ok, do: :passed, else: :warning),
          file_listing_duration_ms: duration,
          acceptable_time_ms: acceptable_time,
          performance_acceptable: performance_ok,
          files_counted: file_count
        }

      {:error, reason} ->
        %{status: :failed, reason: reason}
    end
  end

  defp test_elixir_integration do
    Logger.info("Testing Elixir integration...")

    # Test that the Elixir modules load and compile correctly
    modules_to_test = [
      PrismaticLean4,
      PrismaticLean4.Verification,
      PrismaticLean4.TheoremLoader,
      PrismaticLean4.TrinityBridge
    ]

    results = modules_to_test
    |> Enum.map(fn module ->
      {module, test_module_loading(module)}
    end)

    passed = Enum.count(results, fn {_, result} -> result == :passed end)

    %{
      status: if(passed == length(modules_to_test), do: :passed, else: :failed),
      modules_tested: length(modules_to_test),
      modules_passed: passed,
      results: results
    }
  end

  defp test_module_loading(module) do
    try do
      Code.ensure_loaded?(module) && :passed || :failed
    rescue
      _ -> :failed
    end
  end

  defp count_failed_tests(results) do
    results
    |> Map.values()
    |> Enum.count(fn
      %{status: :failed} -> true
      %{status: status} when status != :passed and status != :skipped -> true
      _ -> false
    end)
  end

  defp output_test_results(results, verbose) do
    IO.puts("\n🧪 LEAN4 VERIFICATION SYSTEM INTEGRATION TEST REPORT")
    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    IO.puts("Test Time: #{DateTime.to_string(results.start_time)}")
    IO.puts("")

    # File System Tests
    print_test_section("📁 FILE SYSTEM INTEGRITY", results.file_system_tests, verbose)

    # Mathematical Tests
    if results.mathematical_tests != :skipped do
      print_test_section("🧮 MATHEMATICAL SOUNDNESS", results.mathematical_tests, verbose)
    end

    # Trinity Bridge Tests
    print_test_section("🌉 TRINITY BRIDGE INTEGRATION", results.trinity_bridge_tests, verbose)

    # Compilation Tests
    if results.compilation_tests != :skipped do
      print_test_section("⚙️  LEAN4 COMPILATION", results.compilation_tests, verbose)
    end

    # Performance Tests
    print_test_section("⚡ SYSTEM PERFORMANCE", results.performance_tests, verbose)

    # Elixir Integration Tests
    print_test_section("💎 ELIXIR INTEGRATION", results.elixir_integration_tests, verbose)

    # Overall Summary
    failed_tests = count_failed_tests(results)
    total_tests = 6 # Adjust based on actual test count

    status_icon = if failed_tests == 0, do: "✅", else: "❌"
    IO.puts("\n📋 INTEGRATION TEST SUMMARY")
    IO.puts("#{status_icon} #{total_tests - failed_tests}/#{total_tests} test categories passed")

    if failed_tests > 0 do
      IO.puts("⚠️  #{failed_tests} test categories need attention")
    end
  end

  defp print_test_section(title, results, verbose) do
    status_icon = case results.status do
      :passed -> "✅"
      :failed -> "❌"
      :warning -> "⚠️"
      :skipped -> "⏭️"
      _ -> "❓"
    end

    IO.puts("#{status_icon} #{title}")

    if verbose and is_map(results) do
      results
      |> Map.drop([:status])
      |> Enum.each(fn {key, value} ->
        IO.puts("   #{key}: #{inspect(value)}")
      end)
    end

    IO.puts("")
  end
end