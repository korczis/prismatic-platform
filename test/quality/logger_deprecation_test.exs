defmodule Test.Quality.LoggerDeprecationTest do
  @moduledoc """
  NMND Logger Deprecation Fix Testing

  Comprehensive tests to ensure all deprecated Logger.warn() calls
  have been replaced with Logger.warning() and no regressions occur.

  ## Fixed Deprecated API Usage

  ### Logger.warn() → Logger.warning()
  - ✅ apps/prismatic_algorithms/lib/prismatic_algorithms/preprocessing/normalize.ex:424
  - ✅ apps/prismatic_algorithms/lib/prismatic_algorithms/sensitivity.ex:1370
  - ✅ apps/prismatic_algorithms/lib/prismatic_algorithms/core/validate.ex:669
  - ✅ apps/prismatic_algorithms/lib/prismatic_algorithms/reduction/svd.ex:487
  - ✅ apps/prismatic_algorithms/lib/prismatic_algorithms/calibration/platt.ex:270
  - ✅ apps/prismatic_algorithms/lib/prismatic_algorithms/calibration/platt.ex:466
  - ✅ apps/prismatic_algorithms/lib/prismatic_algorithms/calibration/metrics.ex:228

  ## NMND Compliance
  - Zero tolerance for deprecated API usage
  - All fixes must be permanent and complete
  - 100% test coverage for Logger API compliance
  """

  use ExUnit.Case, async: true

  @test_apps [
    "prismatic_algorithms",
    "prismatic_academy",
    "prismatic_web",
    "prismatic_api",
    "prismatic_dd",
    "prismatic_ai_evolution"
  ]

  describe "LOGGER API COMPLIANCE TESTS" do
    test "NO deprecated Logger.warn() calls in core apps" do
      for app <- @test_apps do
        app_path = "apps/#{app}"

        if File.exists?(app_path) do
          elixir_files = Path.wildcard("#{app_path}/lib/**/*.ex")

          for file_path <- elixir_files do
            content = File.read!(file_path)

            # Check for deprecated Logger.warn( calls
            refute String.contains?(content, "Logger.warn("),
              "REGRESSION: Found deprecated Logger.warn() in #{file_path}"

            # If file contains Logger.warning, ensure it's properly required
            if String.contains?(content, "Logger.warning(") do
              assert String.contains?(content, "require Logger") or
                     String.contains?(content, "import Logger"),
                "Missing Logger requirement in #{file_path} - needed for Logger.warning()"
            end
          end
        end
      end
    end

    test "Logger.warning() calls are syntactically correct" do
      # Test specific fixed files to ensure correct Logger.warning() usage
      fixed_files = [
        "apps/prismatic_algorithms/lib/prismatic_algorithms/preprocessing/normalize.ex",
        "apps/prismatic_algorithms/lib/prismatic_algorithms/sensitivity.ex",
        "apps/prismatic_algorithms/lib/prismatic_algorithms/core/validate.ex",
        "apps/prismatic_algorithms/lib/prismatic_algorithms/reduction/svd.ex",
        "apps/prismatic_algorithms/lib/prismatic_algorithms/calibration/platt.ex",
        "apps/prismatic_algorithms/lib/prismatic_algorithms/calibration/metrics.ex"
      ]

      for file_path <- fixed_files do
        if File.exists?(file_path) do
          content = File.read!(file_path)

          # Should not have any Logger.warn calls
          refute String.contains?(content, "Logger.warn("),
            "REGRESSION: #{file_path} still contains Logger.warn()"

          # If it has Logger.warning calls, they should be properly formatted
          if String.contains?(content, "Logger.warning(") do
            # Check for common syntax errors
            refute String.contains?(content, "Logger.warning()"),
              "SYNTAX ERROR: Empty Logger.warning() call in #{file_path}"

            # Ensure Logger module is available
            assert String.contains?(content, "require Logger") or
                   String.contains?(content, "import Logger") or
                   content =~ ~r/alias.*Logger/,
              "MISSING REQUIREMENT: Logger not properly imported in #{file_path}"
          end
        end
      end
    end
  end

  describe "SPECIFIC REGRESSION TESTS FOR FIXED FILES" do
    test "prismatic_algorithms/preprocessing/normalize.ex - statistical drift warning" do
      file_path = "apps/prismatic_algorithms/lib/prismatic_algorithms/preprocessing/normalize.ex"

      if File.exists?(file_path) do
        content = File.read!(file_path)

        # Should use Logger.warning for statistical drift
        if String.contains?(content, "Statistical drift detected") do
          assert String.contains?(content, "Logger.warning(\"Statistical drift"),
            "REGRESSION: Statistical drift should use Logger.warning()"

          refute String.contains?(content, "Logger.warn(\"Statistical drift"),
            "REGRESSION: Found old Logger.warn() for statistical drift"
        end
      end
    end

    test "prismatic_algorithms/sensitivity.ex - computation failure warning" do
      file_path = "apps/prismatic_algorithms/lib/prismatic_algorithms/sensitivity.ex"

      if File.exists?(file_path) do
        content = File.read!(file_path)

        # Should use Logger.warning for sensitivity computation failures
        if String.contains?(content, "Sensitivity computation failed") do
          assert String.contains?(content, "Logger.warning(\"Sensitivity computation failed"),
            "REGRESSION: Sensitivity failure should use Logger.warning()"

          refute String.contains?(content, "Logger.warn(\"Sensitivity computation failed"),
            "REGRESSION: Found old Logger.warn() for sensitivity failure"
        end
      end
    end

    test "prismatic_algorithms/calibration/platt.ex - convergence warnings" do
      file_path = "apps/prismatic_algorithms/lib/prismatic_algorithms/calibration/platt.ex"

      if File.exists?(file_path) do
        content = File.read!(file_path)

        # Check for convergence failure warnings
        convergence_messages = [
          "Failed to converge within iteration limit",
          "Failed to converge - consider higher max_iterations"
        ]

        for message <- convergence_messages do
          if String.contains?(content, message) do
            assert content =~ ~r/Logger\.warning\(.+#{Regex.escape(message)}/,
              "REGRESSION: '#{message}' should use Logger.warning()"

            refute content =~ ~r/Logger\.warn\(.+#{Regex.escape(message)}/,
              "REGRESSION: Found old Logger.warn() for: #{message}"
          end
        end
      end
    end

    test "prismatic_algorithms/calibration/metrics.ex - calibration degradation warning" do
      file_path = "apps/prismatic_algorithms/lib/prismatic_algorithms/calibration/metrics.ex"

      if File.exists?(file_path) do
        content = File.read!(file_path)

        # Should use Logger.warning for calibration degradation
        if String.contains?(content, "Calibration degradation detected") do
          assert String.contains?(content, "Logger.warning(\"Calibration degradation"),
            "REGRESSION: Calibration degradation should use Logger.warning()"

          refute String.contains?(content, "Logger.warn(\"Calibration degradation"),
            "REGRESSION: Found old Logger.warn() for calibration degradation"
        end
      end
    end
  end

  describe "LOGGER MODULE INTEGRATION TESTS" do
    test "Logger.warning() works correctly at runtime" do
      # Test that Logger.warning() calls work properly in test environment

      # Capture log output
      ExUnit.CaptureLog.capture_log(fn ->
        Logger.warning("NMND Test: Logger.warning() functionality test")
      end)

      # If this doesn't crash, Logger.warning() is working
      assert true
    end

    test "Logger module is properly configured" do
      # Ensure Logger is available and configured
      assert Code.ensure_loaded?(Logger)

      # Test that warning level is enabled
      assert Logger.enabled_for_level?(:warning)
    end
  end

  describe "PLATFORM-WIDE LOGGER AUDIT" do
    test "no mixed Logger.warn/Logger.warning usage in same file" do
      # Ensure no file mixes deprecated and new Logger calls
      for app <- @test_apps do
        app_path = "apps/#{app}"

        if File.exists?(app_path) do
          elixir_files = Path.wildcard("#{app_path}/lib/**/*.ex")

          for file_path <- elixir_files do
            content = File.read!(file_path)

            has_old_warn = String.contains?(content, "Logger.warn(")
            has_new_warning = String.contains?(content, "Logger.warning(")

            # If file has any Logger calls, it should be consistent
            if has_old_warn or has_new_warning do
              refute has_old_warn and has_new_warning,
                "INCONSISTENT: #{file_path} mixes Logger.warn() and Logger.warning()"

              if has_old_warn do
                flunk("REGRESSION: #{file_path} still uses deprecated Logger.warn()")
              end
            end
          end
        end
      end
    end

    test "Logger usage follows NMND quality standards" do
      # Test that Logger calls are properly structured
      for app <- @test_apps do
        app_path = "apps/#{app}"

        if File.exists?(app_path) do
          elixir_files = Path.wildcard("#{app_path}/lib/**/*.ex")

          for file_path <- elixir_files do
            content = File.read!(file_path)

            # Check for proper Logger.warning() usage patterns
            if String.contains?(content, "Logger.warning(") do
              # Warning messages should be informative
              warnings = extract_logger_warnings(content)

              for warning <- warnings do
                # Should not be empty
                refute String.trim(warning) == "",
                  "QUALITY: Empty warning message in #{file_path}"

                # Should contain useful context
                assert String.length(warning) > 10,
                  "QUALITY: Warning message too short in #{file_path}: '#{warning}'"
              end
            end
          end
        end
      end
    end
  end

  # Helper Functions

  defp extract_logger_warnings(content) do
    # Extract warning messages from Logger.warning() calls
    content
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "Logger.warning("))
    |> Enum.map(&extract_message_from_line/1)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_message_from_line(line) do
    # Simple extraction of quoted strings in Logger.warning calls
    case Regex.run(~r/Logger\.warning\(\s*"([^"]*)"/, line) do
      [_, message] -> message
      _ -> nil
    end
  end
end
