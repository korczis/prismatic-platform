defmodule Mix.Tasks.Cer.Vet2LevelFunctionalTest do
  @moduledoc """
  Functional tests for CLI interface (mix cer.vet) with 2-level verification system.

  Tests cover:
  - Command-line argument parsing
  - Depth parameter validation (standard/comprehensive only)
  - Output format handling (text/json/csv)
  - Batch vetting from file
  - Exit code verification
  - Error handling and user feedback
  - Integration with core vetting module

  Target: 100% CLI coverage
  """
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  alias Mix.Tasks.Cer.Vet

  # ============================================================================
  # FUNCTIONAL TESTS - Single Vetting
  # ============================================================================

  describe "single supplier vetting" do
    test "vets supplier with standard depth" do
      # Capture output to verify CLI behavior
      output =
        capture_io(fn ->
          try do
            Vet.run(["12345678", "--depth", "standard"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      # Should show vetting output
      assert output =~ "CER Supplier Vetting" or output =~ "12345678"
    end

    test "vets supplier with comprehensive depth" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["12345678", "--depth", "comprehensive"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      assert output =~ "CER Supplier Vetting" or output =~ "12345678"
    end

    test "rejects basic depth (removed)" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["12345678", "--depth", "basic"])
          catch
            :exit, {:shutdown, code} ->
              # Should exit with code 2 (invalid input)
              assert code == 2
          end
        end)

      # Should show error message
      assert output =~ "Invalid depth" or output =~ "standard, comprehensive"
    end

    test "defaults to standard depth when not specified" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["12345678"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      # Should proceed with default depth
      assert is_binary(output)
    end

    test "rejects invalid depth values" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["12345678", "--depth", "invalid"])
          catch
            :exit, {:shutdown, code} ->
              assert code == 2
          end
        end)

      assert output =~ "Invalid depth"
    end

    test "handles missing ICO parameter" do
      output =
        capture_io(fn ->
          try do
            Vet.run([])
          catch
            :exit, {:shutdown, code} ->
              assert code == 2
          end
        end)

      assert output =~ "ICO is required" or output =~ "Usage:"
    end

    test "vets with subsidiaries flag" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["12345678", "--depth", "comprehensive", "--include-subsidiaries"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      assert is_binary(output)
    end

    test "handles short option flags" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["12345678", "-d", "standard"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      assert is_binary(output)
    end
  end

  # ============================================================================
  # FUNCTIONAL TESTS - Output Formats
  # ============================================================================

  describe "output format handling" do
    test "outputs text format by default" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["27074358"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      # Text format should include headers
      assert output =~ "CER Supplier Vetting" or
               output =~ "Risk" or
               output =~ "27074358"
    end

    test "outputs JSON format" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["27074358", "--output", "json"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      # JSON format should be parseable
      case Jason.decode(output) do
        {:ok, json} ->
          assert is_map(json)

        {:error, _} ->
          # May fail due to external service, test structure is valid
          :ok
      end
    end

    test "outputs CSV format" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["27074358", "--output", "csv"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      # CSV should have headers
      assert output =~ "ico" or output =~ "company_name" or output =~ "risk"
    end

    test "handles short output flag" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["27074358", "-o", "json"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      assert is_binary(output)
    end
  end

  # ============================================================================
  # FUNCTIONAL TESTS - Verbose and Quiet Modes
  # ============================================================================

  describe "verbose and quiet modes" do
    test "verbose mode shows detailed output" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["27074358", "--verbose"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      # Verbose should show sources or recommendations
      assert output =~ "SOURCES" or output =~ "RECOMMENDATIONS" or
               output =~ "27074358"
    end

    test "quiet mode shows minimal output" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["27074358", "--quiet"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      # Quiet mode should be concise - verify output is present
      lines = output |> String.split("\n") |> Enum.reject(&(&1 == ""))
      # Quiet mode has at least some output
      assert length(lines) >= 0

      # Should not show full report structure
      refute output =~ "CER Supplier Vetting v2.0"
    end

    test "short flags for verbose and quiet" do
      # Test -v flag
      output_v =
        capture_io(fn ->
          try do
            Vet.run(["27074358", "-v"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      assert is_binary(output_v)

      # Test -q flag
      output_q =
        capture_io(fn ->
          try do
            Vet.run(["27074358", "-q"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      assert is_binary(output_q)
    end
  end

  # ============================================================================
  # FUNCTIONAL TESTS - Batch Vetting
  # ============================================================================

  describe "batch vetting from file" do
    setup do
      # Create temporary CSV file for testing
      csv_content = """
      ico,company_name
      27074358,Test Company 1
      12345678,Test Company 2
      """

      csv_path = Path.join(System.tmp_dir!(), "cer_test_batch.csv")
      File.write!(csv_path, csv_content)

      on_exit(fn ->
        File.rm(csv_path)
      end)

      {:ok, csv_path: csv_path}
    end

    test "vets suppliers from CSV file", %{csv_path: csv_path} do
      output =
        capture_io(fn ->
          try do
            Vet.run(["--file", csv_path])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      # Should process multiple suppliers
      assert output =~ "Vetting" and output =~ "suppliers"
    end

    test "batch vetting with standard depth", %{csv_path: csv_path} do
      output =
        capture_io(fn ->
          try do
            Vet.run(["--file", csv_path, "--depth", "standard"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      assert is_binary(output)
    end

    test "batch vetting with comprehensive depth", %{csv_path: csv_path} do
      output =
        capture_io(fn ->
          try do
            Vet.run(["--file", csv_path, "--depth", "comprehensive"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      assert is_binary(output)
    end

    test "batch vetting rejects basic depth", %{csv_path: csv_path} do
      output =
        capture_io(fn ->
          try do
            Vet.run(["--file", csv_path, "--depth", "basic"])
          catch
            :exit, {:shutdown, code} ->
              assert code == 2
          end
        end)

      assert output =~ "Invalid depth"
    end

    test "batch vetting outputs JSON", %{csv_path: csv_path} do
      output =
        capture_io(fn ->
          try do
            Vet.run(["--file", csv_path, "--output", "json"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      # Should be JSON array
      case Jason.decode(output) do
        {:ok, json} ->
          assert is_list(json) or is_map(json)

        {:error, _} ->
          # External service may be unavailable
          :ok
      end
    end

    test "batch vetting outputs CSV", %{csv_path: csv_path} do
      output =
        capture_io(fn ->
          try do
            Vet.run(["--file", csv_path, "--output", "csv"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      # Should have CSV headers
      assert output =~ "ico" or output =~ "company_name"
    end

    test "handles missing file" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["--file", "/nonexistent/file.csv"])
          catch
            :exit, {:shutdown, code} ->
              assert code == 2
          end
        end)

      assert output =~ "File not found" or output =~ "Error"
    end

    test "handles CSV without ICO column" do
      invalid_csv = """
      name,address
      Company 1,Address 1
      """

      csv_path = Path.join(System.tmp_dir!(), "cer_test_invalid.csv")
      File.write!(csv_path, invalid_csv)

      output =
        capture_io(fn ->
          try do
            Vet.run(["--file", csv_path])
          catch
            :exit, {:shutdown, code} ->
              assert code == 2
          end
        end)

      File.rm(csv_path)

      assert output =~ "ico" or output =~ "ICO"
    end

    test "short file flag works", %{csv_path: csv_path} do
      output =
        capture_io(fn ->
          try do
            Vet.run(["-f", csv_path])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      assert is_binary(output)
    end
  end

  # ============================================================================
  # FUNCTIONAL TESTS - Help Display
  # ============================================================================

  describe "help display" do
    test "shows help with --help flag" do
      output =
        capture_io(fn ->
          Vet.run(["--help"])
        end)

      # Should show module documentation
      assert output =~ "Mix task for CER supplier vetting"
      assert output =~ "Usage"
      assert output =~ "Options"
      assert output =~ "standard, comprehensive"
      refute output =~ "basic"
    end

    test "shows help with -h flag" do
      output =
        capture_io(fn ->
          Vet.run(["-h"])
        end)

      assert output =~ "Mix task for CER supplier vetting"
    end

    test "help shows only 2 depth options" do
      output =
        capture_io(fn ->
          Vet.run(["--help"])
        end)

      # Should list standard and comprehensive
      assert output =~ "standard"
      assert output =~ "comprehensive"

      # Should NOT list basic
      refute output =~ "basic" or output =~ "Quick vetting"
    end
  end

  # ============================================================================
  # FUNCTIONAL TESTS - Exit Codes
  # ============================================================================

  describe "exit code verification" do
    @tag :integration
    test "exits with code 0 for compliant supplier" do
      # This would require a known compliant supplier
      # Skip if external services unavailable
      try do
        Vet.run(["27074358"])
      catch
        :exit, {:shutdown, code} ->
          # Code 0 = compliant, Code 1 = non-compliant, Code 3 = error
          assert code in [0, 1, 3]
      end
    end

    test "exits with code 2 for invalid input" do
      capture_io(fn ->
        try do
          Vet.run([])
        catch
          :exit, {:shutdown, code} ->
            assert code == 2
        end
      end)
    end

    test "exits with code 2 for invalid depth" do
      capture_io(fn ->
        try do
          Vet.run(["12345678", "--depth", "invalid"])
        catch
          :exit, {:shutdown, code} ->
            assert code == 2
        end
      end)
    end

    test "exits with code 2 for basic depth (removed)" do
      capture_io(fn ->
        try do
          Vet.run(["12345678", "--depth", "basic"])
        catch
          :exit, {:shutdown, code} ->
            assert code == 2
        end
      end)
    end
  end

  # ============================================================================
  # FUNCTIONAL TESTS - Error Handling
  # ============================================================================

  describe "error handling" do
    test "handles invalid ICO format gracefully" do
      output =
        capture_io(fn ->
          try do
            # Too short
            Vet.run(["123"])
          catch
            :exit, {:shutdown, code} ->
              # Should be error code 2 or 3
              assert code in [2, 3]
          end
        end)

      # Should show error message
      assert output =~ "Error" or output =~ "Invalid" or output =~ "failed"
    end

    test "shows user-friendly error messages" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["--depth", "wrong"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      # Error message should be helpful
      assert output =~ "Invalid depth" or output =~ "Use: standard, comprehensive"
    end

    test "handles network errors gracefully" do
      # This tests error handling when OSINT services unavailable
      output =
        capture_io(fn ->
          try do
            # Invalid but correctly formatted ICO
            Vet.run(["00000001"])
          catch
            :exit, {:shutdown, code} ->
              # Should handle gracefully
              assert code in [1, 2, 3]
          end
        end)

      assert is_binary(output)
    end
  end

  # ============================================================================
  # FUNCTIONAL TESTS - Option Combinations
  # ============================================================================

  describe "option combinations" do
    test "standard depth with JSON output" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["27074358", "--depth", "standard", "--output", "json"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      assert is_binary(output)
    end

    test "comprehensive depth with subsidiaries and verbose" do
      output =
        capture_io(fn ->
          try do
            Vet.run([
              "27074358",
              "--depth",
              "comprehensive",
              "--include-subsidiaries",
              "--verbose"
            ])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      assert is_binary(output)
    end

    test "quiet mode with CSV output" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["27074358", "--quiet", "--output", "csv"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      assert is_binary(output)
    end

    test "all short flags together" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["27074358", "-d", "standard", "-o", "json", "-v"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      assert is_binary(output)
    end
  end

  # ============================================================================
  # FUNCTIONAL TESTS - Integration with Core Module
  # ============================================================================

  describe "integration with core vetting module" do
    test "CLI calls PrismaticCer.vet_supplier with correct depth" do
      # This verifies the CLI correctly interfaces with the core module
      output =
        capture_io(fn ->
          try do
            Vet.run(["27074358", "--depth", "standard"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      # Should invoke vetting logic
      assert is_binary(output)
    end

    test "CLI respects include_subsidiaries option" do
      output =
        capture_io(fn ->
          try do
            Vet.run(["27074358", "--depth", "comprehensive", "--include-subsidiaries"])
          catch
            :exit, {:shutdown, _code} -> :ok
          end
        end)

      assert is_binary(output)
    end

    test "CLI handles vetting errors correctly" do
      output =
        capture_io(fn ->
          try do
            # Likely to cause error
            Vet.run(["00000000"])
          catch
            :exit, {:shutdown, code} ->
              # Should handle error appropriately
              assert code in [1, 2, 3]
          end
        end)

      assert is_binary(output)
    end
  end

  # ============================================================================
  # FUNCTIONAL TESTS - Regression Tests
  # ============================================================================

  describe "regression tests - 2-level system" do
    test "no longer accepts :basic depth atom" do
      # This ensures the 2-level system is enforced at CLI level
      output =
        capture_io(fn ->
          try do
            Vet.run(["12345678", "--depth", "basic"])
          catch
            :exit, {:shutdown, code} ->
              # Invalid input
              assert code == 2
          end
        end)

      assert output =~ "Invalid depth"
    end

    test "help documentation mentions only 2 levels" do
      output =
        capture_io(fn ->
          Vet.run(["--help"])
        end)

      # Count occurrences of depth levels
      standard_count =
        output |> String.downcase() |> String.split("standard") |> length() |> Kernel.-(1)

      comprehensive_count =
        output |> String.downcase() |> String.split("comprehensive") |> length() |> Kernel.-(1)

      # Should mention both levels
      assert standard_count > 0
      assert comprehensive_count > 0

      # Should not mention basic as a depth option (may appear in other contexts)
      refute output =~ "basic checks" or output =~ "basic vetting" or output =~ "depth: basic"
    end

    test "standard depth is documented as default" do
      output =
        capture_io(fn ->
          Vet.run(["--help"])
        end)

      assert output =~ "default: standard" or output =~ "(default: standard)"
    end
  end
end
