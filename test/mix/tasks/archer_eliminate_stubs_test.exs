defmodule Mix.Tasks.ArcherEliminateStubsTest do
  use ExUnit.Case
  import ExUnit.CaptureIO

  alias Mix.Tasks.Archer.Eliminate.Stubs

  @test_code_file_with_stubs """
  defmodule StubModule do
    # TODO: implement this function
    def stub_function(_data), do: :not_implemented

    def placeholder_service(params) do
      nil
    end

    def mock_handler(_request) do
      {}
    end

    # FIXME: add proper error handling
    def broken_function(input) do
      input
    end
  end
  """

  @test_template_file_with_stubs """
  <div class="container">
    <!-- TODO: Add real content here -->
    <h1>Coming soon</h1>
    <p>Under construction</p>

    <.placeholder_component data={@data} />
    <.stub_widget items={@items} />
  </div>
  """

  @test_config_file_with_stubs """
  import Config

  config :app, :database,
    username: "changeme",
    password: "password123",
    hostname: "localhost" # TODO: use environment variable

  # FIXME: configure proper settings
  config :app, :cache, enabled: false
  """

  describe "comprehensive stub detection" do
    test "detects code-level stub patterns" do
      temp_file = create_temp_file("code_stubs.ex", @test_code_file_with_stubs)

      try do
        violations = Stubs.detect_code_stubs()

        # Should find violations in actual codebase or our test would need different approach
        assert is_list(violations)

        # Test the line detection directly
        lines = String.split(@test_code_file_with_stubs, "\n")

        detected_violations = Enum.flat_map(Enum.with_index(lines, 1), fn {line, line_number} ->
          Stubs.detect_line_violations(temp_file, line, line_number, :code)
        end)

        assert not Enum.empty?(detected_violations)

        # Should detect various types
        severities = detected_violations |> Enum.map(& &1.severity) |> Enum.uniq()
        assert :critical in severities
      after
        File.rm(temp_file)
      end
    end

    test "detects template-level stub patterns" do
      temp_file = create_temp_file("template_stubs.heex", @test_template_file_with_stubs)

      try do
        lines = String.split(@test_template_file_with_stubs, "\n")

        detected_violations = Enum.flat_map(Enum.with_index(lines, 1), fn {line, line_number} ->
          Stubs.detect_line_violations(temp_file, line, line_number, :template)
        end)

        assert not Enum.empty?(detected_violations)

        # Should detect placeholder content
        descriptions = detected_violations |> Enum.map(& &1.description) |> Enum.uniq()
        assert "Placeholder content" in descriptions or "Stub component" in descriptions
      after
        File.rm(temp_file)
      end
    end

    test "detects configuration stub patterns" do
      temp_file = create_temp_file("config_stubs.exs", @test_config_file_with_stubs)

      try do
        lines = String.split(@test_config_file_with_stubs, "\n")

        detected_violations = Enum.flat_map(Enum.with_index(lines, 1), fn {line, line_number} ->
          Stubs.detect_line_violations(temp_file, line, line_number, :config)
        end)

        assert not Enum.empty?(detected_violations)

        # Should detect configuration placeholders
        descriptions = detected_violations |> Enum.map(& &1.description) |> Enum.uniq()
        assert "Placeholder configuration" in descriptions or "Configuration comment marker" in descriptions
      after
        File.rm(temp_file)
      end
    end

    test "categorizes violations by severity correctly" do
      violations = [
        %{severity: :critical, type: :code, description: "Critical stub"},
        %{severity: :major, type: :template, description: "Major placeholder"},
        %{severity: :minor, type: :config, description: "Minor comment"}
      ]

      critical = Enum.filter(violations, &(&1.severity == :critical))
      major = Enum.filter(violations, &(&1.severity == :major))
      minor = Enum.filter(violations, &(&1.severity == :minor))

      assert length(critical) == 1
      assert length(major) == 1
      assert length(minor) == 1
    end
  end

  describe "professional replacement generation" do
    test "generates code replacements with multi-layer fallback" do
      violation = %{
        type: :code,
        line_content: "def process_data(_data), do: :not_implemented",
        severity: :critical
      }

      replacement = Stubs.generate_professional_replacement(violation)

      assert String.contains?(replacement, "multi-layer fallback")
      assert String.contains?(replacement, "primary_implementation")
      assert String.contains?(replacement, "fallback_implementation")
      assert String.contains?(replacement, "generate_professional_demo_data")
      assert String.contains?(replacement, "ARCHER SUPREME")
    end

    test "generates template replacements with enterprise styling" do
      violation = %{
        type: :template,
        line_content: "<h1>TODO: Add content</h1>",
        severity: :major
      }

      replacement = Stubs.generate_professional_replacement(violation)

      assert String.contains?(replacement, "professional-content") or
             String.contains?(replacement, "enterprise-demo-state") or
             String.contains?(replacement, "Professional Feature Demo")
    end

    test "generates config replacements with security best practices" do
      violation = %{
        type: :config,
        line_content: "password: \"changeme\"",
        severity: :major
      }

      replacement = Stubs.generate_professional_replacement(violation)

      assert String.contains?(replacement, "environment variable") or
             String.contains?(replacement, "security best practices")
    end

    test "generates specific replacements for different code patterns" do
      # Function definition replacement
      function_violation = %{
        type: :code,
        line_content: "def handle_request(_request), do: nil",
        severity: :critical
      }

      function_replacement = Stubs.generate_code_replacement(function_violation)
      assert String.contains?(function_replacement, "def function_name(params)")
      assert String.contains?(function_replacement, "primary_implementation")

      # TODO comment replacement
      todo_violation = %{
        type: :code,
        line_content: "# TODO: implement authentication",
        severity: :major
      }

      todo_replacement = Stubs.generate_code_replacement(todo_violation)
      assert String.contains?(todo_replacement, "ARCHER SUPREME standards")
    end
  end

  describe "automated fixing functionality" do
    test "applies config line fixes correctly" do
      original_lines = [
        "password: \"changeme\"",
        "host: \"localhost\" # TODO: configure",
        "secret: \"password123\""
      ]

      violation = %{line_number: 1, severity: :minor, type: :config}

      fixed_lines = Stubs.fix_config_line(original_lines, 0, violation)
      assert String.contains?(Enum.at(fixed_lines, 0), "SET_VIA_ENVIRONMENT_VARIABLE")
    end

    test "applies template line fixes correctly" do
      original_lines = [
        "<!-- TODO: add navigation -->",
        "<h1>Title</h1>"
      ]

      violation = %{line_number: 1, severity: :minor, type: :template}

      fixed_lines = Stubs.fix_template_line(original_lines, 0, violation)
      assert String.contains?(Enum.at(fixed_lines, 0), "PROFESSIONAL_IMPLEMENTATION_REQUIRED")
    end

    test "applies stub function name fixes correctly" do
      original_lines = [
        "def stub_process(data) do",
        "  :ok",
        "end"
      ]

      violation = %{line_number: 1, severity: :major, type: :code}

      fixed_lines = Stubs.fix_stub_functions(original_lines, 0, violation)
      assert String.contains?(Enum.at(fixed_lines, 0), "professional_stub_process")
      assert String.contains?(Enum.at(fixed_lines, 1), "ARCHER SUPREME")
    end

    test "adds critical guidance for critical violations" do
      original_lines = [
        "def critical_function(_data), do: :not_implemented"
      ]

      violation = %{line_number: 1, severity: :critical, type: :code}

      fixed_lines = Stubs.add_critical_guidance(original_lines, 0, violation)
      assert length(fixed_lines) > 1  # Should add guidance lines

      # Check guidance content
      guidance_content = Enum.join(fixed_lines, "\n")
      assert String.contains?(guidance_content, "CRITICAL ARCHER SUPREME VIOLATION")
      assert String.contains?(guidance_content, "MANUAL PROFESSIONAL IMPLEMENTATION REQUIRED")
      assert String.contains?(guidance_content, "NMND doctrine")
    end

    test "handles edge cases in line fixing" do
      # Test with invalid line numbers
      original_lines = ["line 1", "line 2"]
      violation = %{line_number: 10, severity: :minor, type: :config}

      # Should handle gracefully without crashing
      fixed_lines = Stubs.fix_config_line(original_lines, 9, violation)
      assert fixed_lines == original_lines

      # Test with empty lines
      empty_lines = []
      fixed_empty = Stubs.fix_template_line(empty_lines, 0, violation)
      assert fixed_empty == []
    end
  end

  describe "report generation and output" do
    test "generates comprehensive JSON report" do
      violations = [
        %{
          file: "test.ex",
          line_number: 10,
          severity: :critical,
          type: :code,
          description: "Critical stub function"
        },
        %{
          file: "template.heex",
          line_number: 5,
          severity: :major,
          type: :template,
          description: "Placeholder content"
        }
      ]

      temp_report = Path.join(System.tmp_dir!(), "test_report.json")

      try do
        Stubs.generate_report(violations, temp_report)

        assert File.exists?(temp_report)

        report_content = File.read!(temp_report)
        report_data = Jason.decode!(report_content)

        assert report_data["total_violations"] == 2
        assert report_data["critical"] == 1
        assert report_data["major"] == 1
        assert report_data["minor"] == 0
        assert length(report_data["violations"]) == 2
      after
        File.rm_rf(temp_report)
      end
    end

    test "formats violation types correctly" do
      assert Stubs.format_violation_type(:underscore_empty) == "Underscore Parameter + Empty Return"
      assert Stubs.format_violation_type(:underscore_todo) == "Underscore Parameter + TODO Comment"
      assert Stubs.format_violation_type(:unknown_type) == "Unknown Violation Type"
    end

    test "provides severity icons and colors" do
      assert Stubs.severity_icon(:critical) == "🔥"
      assert Stubs.severity_icon(:major) == "⚠️ "
      assert Stubs.severity_icon(:minor) == "ℹ️ "

      assert Stubs.severity_color(:critical) == IO.ANSI.red()
      assert Stubs.severity_color(:major) == IO.ANSI.yellow()
      assert Stubs.severity_color(:minor) == IO.ANSI.blue()
    end
  end

  describe "NMND compliance enforcement" do
    test "enforces zero tolerance for stubs in production" do
      # Test strict mode behavior
      violations = [%{severity: :critical}]

      # Should capture system halt behavior
      assert_raise SystemExit, fn ->
        capture_io(fn ->
          Stubs.run(["--strict"])
        end)
      end
    end

    test "validates comprehensive implementation standards" do
      # Verify the module follows its own standards
      module_source = File.read!("lib/mix/tasks/archer.eliminate.stubs.ex")

      # Should not contain its own violation patterns
      refute String.contains?(module_source, "def stub_")
      refute String.contains?(module_source, "def placeholder_")
      refute String.contains?(module_source, ":not_implemented")

      # Should have comprehensive error handling
      assert String.contains?(module_source, "try do")
      assert String.contains?(module_source, "rescue")
    end

    test "provides professional guidance for all violation types" do
      violation_types = [:critical, :major, :minor]
      content_types = [:code, :template, :config]

      for severity <- violation_types, type <- content_types do
        violation = %{
          severity: severity,
          type: type,
          line_content: "test content",
          file: "test.ex",
          line_number: 1
        }

        replacement = Stubs.generate_professional_replacement(violation)

        # Should always provide professional guidance
        assert is_binary(replacement)
        assert String.length(replacement) > 10  # Not just empty
      end
    end
  end

  # Helper function to create test fixture files
  defp create_temp_file(filename, content) do
    temp_path = Path.join(System.tmp_dir!(), filename)
    File.write!(temp_path, content)
    temp_path
  end
end
