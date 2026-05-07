defmodule Mix.Tasks.Fllm.ValidateTest do
  use ExUnit.Case
  import ExUnit.CaptureIO
  alias Mix.Tasks.Fllm.Validate

  @moduledoc """
  Tests for FLLM (Flowbite LLM) Universal Compliance Validation

  Authority: ARCHER SUPREME (COSMIC CLEARANCE)
  Doctrine: 3NL+NMND+NWB+FLLM
  """

  setup do
    # Create test fixture files
    test_dir = "/tmp/fllm_test_#{System.unique_integer()}"
    File.mkdir_p!(test_dir)

    on_exit(fn ->
      File.rm_rf!(test_dir)
    end)

    %{test_dir: test_dir}
  end

  describe "FLLM compliance validation" do
    test "validates successfully with compliant files" do
      # Create compliant markdown file
      compliant_content = """
      # Test Document

      <div class="flex p-4 mb-4 text-sm text-red-300 rounded-lg bg-red-900/50 border border-red-700" role="alert">
          <span class="font-medium text-red-200">🚨 CRITICAL</span>
          <div class="mt-1 text-red-300">This is a proper Flowbite alert component.</div>
      </div>

      Status: <span class="bg-green-600 text-white text-xs font-medium px-2.5 py-0.5 rounded">COMPLIANT</span>
      """

      File.write!("test_compliant.md", compliant_content)

      output = capture_io(fn ->
        assert :ok == Validate.run([])
      end)

      assert String.contains?(output, "✅ FLLM COMPLIANCE: PERFECT")
      assert String.contains?(output, "🏆 ARCHER SUPREME COSMIC CLEARANCE APPROVAL")

      File.rm!("test_compliant.md")
    end

    test "detects markdown blockquote alert violations" do
      # Create non-compliant markdown file
      non_compliant_content = """
      # Test Document

      > **⚠️ Warning Message**
      > This is a blockquote-style alert that violates FLLM compliance
      """

      File.write!("test_violation.md", non_compliant_content)

      output = capture_io(fn ->
        assert :ok == Validate.run([])
      end)

      assert String.contains?(output, "⚠️  FLLM COMPLIANCE")
      assert String.contains?(output, "blockquote for alert")

      File.rm!("test_violation.md")
    end

    test "validates core documentation for FLLM doctrine" do
      # Test CLAUDE.md validation
      claude_without_fllm = """
      # CLAUDE.md
      Platform documentation without FLLM doctrine.
      """

      claude_with_fllm = """
      # CLAUDE.md
      Platform documentation with FLLM (Flowbite LLM) doctrine integration.
      """

      # Test missing FLLM doctrine
      File.write!("CLAUDE.md", claude_without_fllm)

      output = capture_io(fn ->
        Validate.run([])
      end)

      assert String.contains?(output, "Missing FLLM doctrine integration")

      # Test with FLLM doctrine
      File.write!("CLAUDE.md", claude_with_fllm)

      output = capture_io(fn ->
        Validate.run([])
      end)

      refute String.contains?(output, "Missing FLLM doctrine integration")

      File.rm!("CLAUDE.md")
    end

    test "validates color system compliance" do
      # Test hardcoded color detection
      css_with_hardcoded_colors = """
      .custom-class {
        background-color: #ff0000;
        color: rgb(255, 255, 255);
      }
      """

      File.write!("test_styles.css", css_with_hardcoded_colors)

      output = capture_io(fn ->
        Validate.run([])
      end)

      assert String.contains?(output, "hardcoded color values")

      File.rm!("test_styles.css")
    end

    test "validates responsive design compliance in promo site" do
      # Create promo site test directory
      File.mkdir_p!("sites/promo/templates")

      # Test wrong breakpoint usage
      template_with_wrong_breakpoint = """
      <div class="grid gap-8 md:grid-cols-4">
        <div class="md:col-span-3">Main content</div>
        <div class="hidden md:block">Sidebar</div>
      </div>
      """

      File.write!("sites/promo/templates/test.html", template_with_wrong_breakpoint)

      output = capture_io(fn ->
        Validate.run([])
      end)

      assert String.contains?(output, "md:grid-cols")

      File.rm_rf!("sites/promo")
    end

    test "supports strict mode" do
      # Create violation file
      violation_content = """
      > **⚠️ This violates FLLM**
      """

      File.write!("test_violation.md", violation_content)

      # Test strict mode (should exit with code 1)
      assert catch_exit(Validate.run(["--strict"])) == {:shutdown, 1}

      File.rm!("test_violation.md")
    end

    test "supports component-only validation" do
      output = capture_io(fn ->
        assert :ok == Validate.run(["--component-only"])
      end)

      assert String.contains?(output, "Component Compliance")
      refute String.contains?(output, "Documentation Compliance")
    end

    test "supports docs-only validation" do
      output = capture_io(fn ->
        assert :ok == Validate.run(["--docs-only"])
      end)

      assert String.contains?(output, "Documentation Compliance")
      refute String.contains?(output, "Component Compliance")
    end

    test "supports JSON output" do
      output = capture_io(fn ->
        assert :ok == Validate.run(["--json"])
      end)

      {:ok, json} = Jason.decode(output)
      assert Map.has_key?(json, "timestamp")
      assert Map.has_key?(json, "summary")
      assert Map.has_key?(json, "authority")
      assert json["authority"] == "ARCHER_SUPREME_COSMIC_CLEARANCE"
      assert json["doctrine"] == "3NL+NMND+NWB+FLLM"
    end

    test "saves validation results to file" do
      capture_io(fn ->
        assert :ok == Validate.run(["--save-results"])
      end)

      # Check that results directory was created
      assert File.exists?(".fllm-validation")

      # Check that a results file was created
      results_files = Path.wildcard(".fllm-validation/*.json")
      assert not Enum.empty?(results_files)

      # Validate results file content
      [results_file | _] = results_files
      {:ok, content} = File.read(results_file)
      {:ok, json} = Jason.decode(content)

      assert Map.has_key?(json, "summary")
      assert Map.has_key?(json, "results")
      assert json["authority"] == "ARCHER_SUPREME_COSMIC_CLEARANCE"

      # Clean up
      File.rm_rf!(".fllm-validation")
    end
  end

  describe "component validation specifics" do
    test "detects non-Flowbite alert patterns" do
      # Test various non-compliant alert patterns
      non_compliant_alerts = [
        "> **⚠️ Warning**",
        "> **💡 Info**",
        "> **🚨 Critical**",
        "> **❌ Error**"
      ]

      Enum.each(non_compliant_alerts, fn alert_pattern ->
        File.write!("test_alert.md", alert_pattern)

        output = capture_io(fn ->
          Validate.run([])
        end)

        assert String.contains?(output, "blockquote for alert")

        File.rm!("test_alert.md")
      end)
    end

    test "validates Flowbite badge usage" do
      # Test document with status terms but no proper badges
      content_needing_badges = """
      # Platform Status

      Current status: MANDATORY
      Authority level: COSMIC CLEARANCE
      Compliance: ARCHER SUPREME

      This should use proper Flowbite badge components.
      """

      File.write!("test_badges.md", content_needing_badges)

      output = capture_io(fn ->
        Validate.run([])
      end)

      # Should pass basic validation but could recommend badges
      assert String.contains?(output, "Component Compliance")

      File.rm!("test_badges.md")
    end
  end

  describe "promo site specific validation" do
    test "validates promo site files for dark: prefix usage" do
      # Create promo site structure
      File.mkdir_p!("sites/promo/templates")

      # Content with forbidden dark: prefixes
      template_with_dark_prefixes = """
      <div class="bg-gray-900 dark:bg-gray-800 text-white dark:text-gray-100">
        Content that incorrectly uses dark: prefixes
      </div>
      """

      File.write!("sites/promo/templates/test.html", template_with_dark_prefixes)

      output = capture_io(fn ->
        Validate.run([])
      end)

      assert String.contains?(output, "dark:")

      File.rm_rf!("sites/promo")
    end

    test "validates grid breakpoint usage" do
      File.mkdir_p!("sites/promo/templates")

      # Correct usage (lg: breakpoint)
      correct_template = """
      <div class="grid gap-8 lg:grid-cols-4">
        <div class="lg:col-span-3">Main content</div>
        <div class="hidden lg:block">Sidebar</div>
      </div>
      """

      # Incorrect usage (md: breakpoint)
      incorrect_template = """
      <div class="grid gap-8 md:grid-cols-4">
        <div class="md:col-span-3">Main content</div>
        <div class="hidden md:block">Sidebar</div>
      </div>
      """

      # Test correct usage
      File.write!("sites/promo/templates/correct.html", correct_template)

      output = capture_io(fn ->
        Validate.run([])
      end)

      refute String.contains?(output, "md:grid-cols")

      # Test incorrect usage
      File.write!("sites/promo/templates/incorrect.html", incorrect_template)

      output = capture_io(fn ->
        Validate.run([])
      end)

      assert String.contains?(output, "md:grid-cols")

      File.rm_rf!("sites/promo")
    end
  end

  describe "integration tests" do
    test "validates complete FLLM compliance across file types" do
      # Create a comprehensive test scenario with multiple file types

      # Compliant markdown
      File.write!("compliant.md", """
      # Compliant Document

      <div class="flex p-4 mb-4 text-sm text-green-300 rounded-lg bg-green-900/50 border border-green-700" role="alert">
          <span class="font-medium text-green-200">✅ COMPLIANT</span>
          <div class="mt-1 text-green-300">This uses proper Flowbite alert components.</div>
      </div>
      """)

      # Compliant CSS
      File.write!("compliant.css", """
      .flowbite-component {
        @apply bg-gray-900 text-white border-gray-700;
      }
      """)

      # Create promo structure with compliant template
      File.mkdir_p!("sites/promo/templates")
      File.write!("sites/promo/templates/compliant.html", """
      <div class="grid gap-8 lg:grid-cols-4">
        <div class="lg:col-span-3 bg-gray-900 text-white">
          Main content with direct dark classes
        </div>
        <div class="hidden lg:block space-y-6">
          Sidebar with proper responsive classes
        </div>
      </div>
      """)

      # Mock core documentation
      File.write!("CLAUDE.md", "Platform docs with FLLM (Flowbite LLM) doctrine.")
      File.write!("AGENTS.md", "Agent docs with FLLM compliance.")

      output = capture_io(fn ->
        assert :ok == Validate.run([])
      end)

      assert String.contains?(output, "✅ FLLM COMPLIANCE: PERFECT")
      assert String.contains?(output, "🏆 ARCHER SUPREME COSMIC CLEARANCE APPROVAL")

      # Clean up
      ["compliant.md", "compliant.css", "CLAUDE.md", "AGENTS.md"]
      |> Enum.each(&File.rm!/1)
      File.rm_rf!("sites/promo")
    end
  end
end
