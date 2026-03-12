defmodule PrismaticWebWeb.JavascriptCompatibilityTest do
  @moduledoc """
  Regression test for JavaScript syntax compatibility.

  Validates that JavaScript files do not contain optional chaining operators
  that can cause deployment failures in certain environments.

  Bug context: Optional chaining (?.) caused deployment failure with
  "Expected ';' but found ':'" errors.
  """

  use ExUnit.Case

  # Scan all JavaScript files in the project
  @javascript_base_paths [
    "apps/prismatic_web/assets/js",
    "apps/prismatic_web/assets/ts"
  ]

  def get_all_javascript_files do
    Enum.flat_map(@javascript_base_paths, fn path ->
      if File.exists?(path) do
        "#{path}/**/*.{js,ts}"
        |> Path.wildcard()
        |> Enum.reject(&String.contains?(&1, "node_modules"))
        |> Enum.reject(&String.contains?(&1, ".min."))
        |> Enum.reject(&String.contains?(&1, ".test."))
        |> Enum.reject(&String.contains?(&1, ".spec."))
      else
        []
      end
    end)
  end

  test "JavaScript files must not contain optional chaining operators" do
    javascript_files = get_all_javascript_files()

    for js_file <- javascript_files do
      if File.exists?(js_file) do
        content = File.read!(js_file)

        # Check for optional chaining operators (?.)
        optional_chaining_matches = Regex.scan(~r/\?\./m, content)

        assert optional_chaining_matches == [],
               """
               JavaScript file #{js_file} contains optional chaining operators (?.) which can
               cause deployment failures in certain environments.

               Found #{length(optional_chaining_matches)} occurrences of optional chaining.

               Replace with explicit null/undefined checks for broader compatibility.

               Example:
               - AVOID: obj?.prop
               - USE:   obj && obj.prop
               """
      end
    end
  end

  test "hooks.js specific compatibility patterns" do
    hooks_file = "apps/prismatic_web/assets/js/hooks.js"

    if File.exists?(hooks_file) do
      content = File.read!(hooks_file)

      # Verify telemetry error reporting uses explicit checks
      telemetry_pattern = ~r/window\.telemetryHooks\?\./

      telemetry_matches = Regex.scan(telemetry_pattern, content)

      assert telemetry_matches == [],
             """
             hooks.js contains telemetry error reporting with optional chaining.
             This should use explicit checks: window.telemetryHooks && window.telemetryHooks.reportError
             """

      # Verify common DOM patterns use explicit checks
      dom_patterns = [
        ~r/\.dataset\?\./,
        ~r/\.classList\?\./,
        ~r/documentElement\?\./
      ]

      for {pattern, index} <- Enum.with_index(dom_patterns) do
        matches = Regex.scan(pattern, content)

        assert matches == [],
               """
               hooks.js contains DOM optional chaining pattern #{index + 1}.
               Use explicit null checks for broader browser compatibility.
               """
      end
    end
  end

  test "production deployment syntax validation" do
    # This test specifically validates the syntax that was failing in deployment
    hooks_file = "apps/prismatic_web/assets/js/hooks.js"

    if File.exists?(hooks_file) do
      content = File.read!(hooks_file)

      # Check for the specific patterns that caused deployment failure
      failing_patterns = [
        # Pattern that caused: "Expected ';' but found ':'"
        ~r/elementType:\s*this\.el\?\./,
        ~r/elementId:\s*this\.el\?\./,
        ~r/elementClass:\s*this\.el\?\./
      ]

      for {pattern, index} <- Enum.with_index(failing_patterns) do
        matches = Regex.scan(pattern, content)

        assert matches == [],
               """
               hooks.js contains deployment-failing pattern #{index + 1}.
               This specific syntax caused production deployment failures.
               """
      end

      # Verify the corrected patterns are present
      corrected_patterns = [
        "this.el && this.el.tagName",
        "this.el && this.el.id",
        "this.el && this.el.className"
      ]

      for pattern <- corrected_patterns do
        assert String.contains?(content, pattern),
               "hooks.js should contain corrected pattern: #{pattern}"
      end
    end
  end

  describe "Chart.js integration compatibility" do
    test "chart options use explicit property access" do
      hooks_file = "apps/prismatic_web/assets/js/hooks.js"

      if File.exists?(hooks_file) do
        content = File.read!(hooks_file)

        # Chart.js title optional chaining was problematic
        chart_patterns = [
          ~r/chartOptions\.title\?\./,
          ~r/\.options\?\./,
          ~r/\.layout\(\)\?\./
        ]

        for {pattern, index} <- Enum.with_index(chart_patterns) do
          matches = Regex.scan(pattern, content)

          assert matches == [],
                 """
                 Chart.js integration contains optional chaining pattern #{index + 1}.
                 Use explicit checks for chart configuration compatibility.
                 """
        end
      end
    end
  end

  describe "visitor tracking compatibility" do
    test "visitor tracking APIs use explicit function checks" do
      hooks_file = "apps/prismatic_web/assets/js/hooks.js"

      if File.exists?(hooks_file) do
        content = File.read!(hooks_file)

        # Function optional chaining patterns that can fail
        function_patterns = [
          ~r/\.getFingerprint\?\.\(/,
          ~r/\.getSessionId\?\.\(/,
          ~r/\.getVisitorId\?\.\(/
        ]

        for {pattern, index} <- Enum.with_index(function_patterns) do
          matches = Regex.scan(pattern, content)

          assert matches == [],
                 """
                 Visitor tracking contains function optional chaining pattern #{index + 1}.
                 Use typeof checks for function existence validation.
                 """
        end

        # Verify correct function existence checks
        assert String.contains?(content, "typeof window.PrismaticVisitorTracker.getFingerprint === 'function'"),
               "Should use explicit function type checking"
      end
    end
  end
end
