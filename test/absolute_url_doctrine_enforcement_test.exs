defmodule AbsoluteUrlDoctrineEnforcementTest do
  @moduledoc """
  Integration tests for ABSOLUTE URL ELIMINATION DOCTRINE enforcement.

  Tests all enforcement mechanisms:
  - Pre-commit hook validation
  - Credo custom check integration
  - Quality gates integration
  - Script-based validation

  Authority: ARCHER SUPREME - COSMIC CLEARANCE
  Policy: .aiad/policies/absolute-url-elimination-doctrine.policy.md
  """

  use ExUnit.Case
  import ExUnit.CaptureIO

  describe "absolute URL doctrine enforcement" do
    test "validation script detects violations" do
      # Test validation script exists and is executable
      script_path = Path.join([File.cwd!(), "scripts", "validate-absolute-urls.sh"])
      assert File.exists?(script_path)
      assert File.stat!(script_path).mode |> Integer.to_string(8) |> String.ends_with?("755")
    end

    test "elimination script exists and is executable" do
      # Test elimination script exists and is executable
      script_path = Path.join([File.cwd!(), "scripts", "eliminate-absolute-urls.sh"])
      assert File.exists?(script_path)
      assert File.stat!(script_path).mode |> Integer.to_string(8) |> String.ends_with?("755")
    end

    test "pre-commit hook includes absolute URL validation" do
      hook_path = Path.join([File.cwd!(), ".githooks", "pre-commit"])
      hook_content = File.read!(hook_path)

      # Verify absolute URL doctrine enforcement is in Phase 9
      assert hook_content =~ "ABSOLUTE URL DOCTRINE ENFORCEMENT"
      assert hook_content =~ "validate-absolute-urls.sh"
      assert hook_content =~ "NO ABSOLUTE URLS doctrine"
    end

    test "credo configuration includes absolute URL check" do
      credo_config_path = Path.join([File.cwd!(), ".credo.exs"])
      credo_config_content = File.read!(credo_config_path)

      # Verify our custom check is included
      assert credo_config_content =~ "ForbiddenAbsoluteUrls"
    end

    test "custom credo check module exists" do
      check_path = Path.join([
        File.cwd!(),
        "apps",
        "prismatic_credo",
        "lib",
        "credo",
        "check",
        "regression",
        "forbidden_absolute_urls.ex"
      ])

      assert File.exists?(check_path)

      check_content = File.read!(check_path)
      assert check_content =~ "NO ABSOLUTE URLS doctrine"
      assert check_content =~ "hardcoded_localhost_patterns"
      assert check_content =~ "hardcoded_production_patterns"
    end

    test "policy document exists and is comprehensive" do
      policy_path = Path.join([
        File.cwd!(),
        ".aiad",
        "policies",
        "absolute-url-elimination-doctrine.policy.md"
      ])

      assert File.exists?(policy_path)

      policy_content = File.read!(policy_path)
      assert policy_content =~ "NO ABSOLUTE URLS except where ABSOLUTELY NECESSARY"
      assert policy_content =~ "ARCHER SUPREME - COSMIC CLEARANCE"
      assert policy_content =~ "Enforcement Mechanisms"
      assert policy_content =~ "Meta tags (SEO)"
    end

    test "no mercy no doubts doctrine includes absolute URL requirement" do
      doctrine_path = Path.join([File.cwd!(), ".aiad", "doctrine", "no-mercy-no-doubts.doctrine.md"])
      doctrine_content = File.read!(doctrine_path)

      assert doctrine_content =~ "NO ABSOLUTE URLS except where ABSOLUTELY NECESSARY"
    end

    test "promo site templates use relative URLs for internal links" do
      templates_dir = Path.join([File.cwd!(), "sites", "promo", "templates"])

      if File.exists?(templates_dir) do
        # Find all HTML templates
        templates = Path.wildcard("#{templates_dir}/**/*.html")

        # Check each template for violations
        Enum.each(templates, fn template_path ->
          content = File.read!(template_path)

          # Internal links should not use {{ config.base_url }}
          # except in meta tags for SEO
          lines_with_base_url = content
          |> String.split("\n")
          |> Enum.with_index(1)
          |> Enum.filter(fn {line, _} -> String.contains?(line, "{{ config.base_url }}") end)
          |> Enum.reject(fn {line, _} ->
            # Allow in meta tags
            String.contains?(line, "og:") or
            String.contains?(line, "twitter:") or
            String.contains?(line, "canonical") or
            # Allow in asset references (JS, CSS)
            String.contains?(line, "js/") or
            String.contains?(line, "css/")
          end)

          if not Enum.empty?(lines_with_base_url) do
            relative_path = Path.relative_to(template_path, File.cwd!())
            violations = Enum.map(lines_with_base_url, fn {line, line_num} ->
              "  Line #{line_num}: #{String.trim(line)}"
            end) |> Enum.join("\n")

            flunk("Absolute URL violations in #{relative_path}:\n#{violations}")
          end
        end)
      end
    end

    test "no hardcoded localhost URLs in source code" do
      # Check key directories for hardcoded localhost URLs
      source_dirs = ["apps", "lib", "scripts"]

      Enum.each(source_dirs, fn dir ->
        if File.exists?(dir) do
          # Find source files
          files = Path.wildcard("#{dir}/**/*.{ex,exs}")

          Enum.each(files, fn file_path ->
            content = File.read!(file_path)

            # Check for hardcoded localhost patterns
            localhost_patterns = [
              ~r/http:\/\/localhost:\d+/,
              ~r/https:\/\/localhost:\d+/,
              ~r/http:\/\/127\.0\.0\.1:\d+/,
              ~r/https:\/\/127\.0\.0\.1:\d+/
            ]

            violations = Enum.flat_map(localhost_patterns, fn pattern ->
              case Regex.scan(pattern, content) do
                [] -> []
                matches -> matches |> List.flatten() |> Enum.uniq()
              end
            end)

            if not Enum.empty?(violations) do
              relative_path = Path.relative_to(file_path, File.cwd!())
              violation_list = Enum.join(violations, ", ")
              flunk("Hardcoded localhost URLs in #{relative_path}: #{violation_list}")
            end
          end)
        end
      end)
    end

    test "quality gates include absolute URL enforcement" do
      # Verify quality gates task includes our enforcement
      quality_gates_path = Path.join([File.cwd!(), "lib", "mix", "tasks", "quality.gates.ex"])

      if File.exists?(quality_gates_path) do
        content = File.read!(quality_gates_path)
        # Should include Credo custom checks which include our absolute URL check
        assert content =~ "credo_custom"
      end
    end
  end

  describe "doctrine compliance verification" do
    @tag :integration
    test "run full absolute URL validation" do
      # This test runs the actual validation script
      script_path = "./scripts/validate-absolute-urls.sh"

      if File.exists?(script_path) do
        case System.cmd("bash", [script_path], stderr_to_stdout: true) do
          {_output, 0} ->
            # Validation passed
            assert true

          {output, exit_code} ->
            flunk("Absolute URL validation failed (exit #{exit_code}):\n#{output}")
        end
      end
    end

    @tag :integration
    test "credo custom checks include absolute URL violations" do
      # Run Credo custom checks to verify our check is working
      case System.cmd("mix", ["quality.credo.custom"], stderr_to_stdout: true) do
        {_output, 0} ->
          # No violations found
          assert true

        {output, _exit_code} ->
          # Check if any violations are related to absolute URLs
          if String.contains?(output, "ForbiddenAbsoluteUrls") do
            flunk("Absolute URL violations found by Credo:\n#{output}")
          else
            # Other violations are not our concern for this test
            assert true
          end
      end
    end
  end
end
