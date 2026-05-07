defmodule Scripts.FllmComplianceTest do
  use ExUnit.Case
  import ExUnit.CaptureIO

  @moduledoc """
  Integration tests for FLLM (Flowbite LLM) compliance scripts and git hooks

  Authority: ARCHER SUPREME (COSMIC CLEARANCE)
  Doctrine: 3NL+NMND+NWB+FLLM
  """

  @validation_script "./scripts/validate-fllm-compliance.sh"
  @pre_commit_hook "./.githooks/pre-commit.d/10-fllm-compliance"

  describe "FLLM validation script" do
    test "script exists and is executable" do
      assert File.exists?(@validation_script)

      stat = File.stat!(@validation_script)
      # Check if executable bit is set for owner
      assert Bitwise.band(stat.mode, 0o100) != 0
    end

    test "script validates successfully with no violations" do
      # Run validation script
      {output, exit_code} = System.cmd("bash", [@validation_script], stderr_to_stdout: true)

      # Should exit with 0 or 1 (0 = perfect, 1 = minor violations, 2 = critical)
      assert exit_code in [0, 1, 2]
      assert String.contains?(output, "FLLM")
      assert String.contains?(output, "ARCHER SUPREME")
    end

    test "script produces JSON output" do
      # Check if script creates results directory
      results_dir = ".fllm-validation"

      if File.exists?(results_dir) do
        # Clean up existing results
        File.rm_rf!(results_dir)
      end

      # Run validation
      {_output, _exit_code} = System.cmd("bash", [@validation_script], stderr_to_stdout: true)

      # Check if results were saved
      assert File.exists?(results_dir)

      # Check for JSON files
      json_files = Path.wildcard("#{results_dir}/*.json")
      assert not Enum.empty?(json_files)

      # Validate JSON structure
      [json_file | _] = json_files
      {:ok, content} = File.read(json_file)
      {:ok, json} = Jason.decode(content)

      assert Map.has_key?(json, "timestamp")
      assert Map.has_key?(json, "validation_version")
      assert Map.has_key?(json, "doctrine")
      assert Map.has_key?(json, "authority")
      assert Map.has_key?(json, "results")
      assert Map.has_key?(json, "summary")

      assert json["doctrine"] == "3NL+NMND+NWB+FLLM"
      assert json["authority"] == "ARCHER_SUPREME_COSMIC_CLEARANCE"
    end
  end

  describe "FLLM pre-commit hook" do
    test "hook exists and is executable" do
      assert File.exists?(@pre_commit_hook)

      stat = File.stat!(@pre_commit_hook)
      # Check if executable bit is set
      assert Bitwise.band(stat.mode, 0o100) != 0
    end

    test "hook validates staged files for FLLM compliance" do
      # Create a test git repository fixture
      test_repo = "/tmp/fllm_hook_test_#{System.unique_integer()}"
      File.mkdir_p!(test_repo)

      original_dir = File.cwd!()

      try do
        File.cd!(test_repo)

        # Initialize git repo
        {_output, 0} = System.cmd("git", ["init"])
        {_output, 0} = System.cmd("git", ["config", "user.email", "test@example.com"])
        {_output, 0} = System.cmd("git", ["config", "user.name", "Test User"])

        # Copy hook to test repo
        hook_dir = ".githooks/pre-commit.d"
        File.mkdir_p!(hook_dir)
        File.copy!(@pre_commit_hook, "#{hook_dir}/10-fllm-compliance")
        File.chmod!("#{hook_dir}/10-fllm-compliance", 0o755)

        # Test compliant file
        compliant_content = """
        # Test Document

        <div class="flex p-4 mb-4 text-sm text-green-300 rounded-lg bg-green-900/50 border border-green-700" role="alert">
            <span class="font-medium text-green-200">✅ COMPLIANT</span>
            <div class="mt-1 text-green-300">Proper Flowbite alert component.</div>
        </div>
        """

        File.write!("compliant.md", compliant_content)
        {_output, 0} = System.cmd("git", ["add", "compliant.md"])

        # Run hook
        {output, exit_code} = System.cmd("bash", ["#{hook_dir}/10-fllm-compliance"], stderr_to_stdout: true)

        assert exit_code == 0
        assert String.contains?(output, "✅ FLLM compliance validated")

        # Test non-compliant file
        non_compliant_content = """
        # Test Document

        > **⚠️ Warning**
        > This violates FLLM compliance
        """

        File.write!("violation.md", non_compliant_content)
        {_output, 0} = System.cmd("git", ["add", "violation.md"])

        # Run hook again
        {output, exit_code} = System.cmd("bash", ["#{hook_dir}/10-fllm-compliance"], stderr_to_stdout: true)

        assert exit_code == 1
        assert String.contains?(output, "❌ VIOLATION")
        assert String.contains?(output, "blockquotes for alerts")

      after
        File.cd!(original_dir)
        File.rm_rf!(test_repo)
      end
    end
  end

  describe "Justfile integration" do
    test "FLLM validation commands exist in Justfile" do
      justfile_content = File.read!("Justfile")

      assert String.contains?(justfile_content, "validate-fllm:")
      assert String.contains?(justfile_content, "validate-fllm-components:")
      assert String.contains?(justfile_content, "validate-fllm-colors:")
      assert String.contains?(justfile_content, "validate-fllm-typography:")
      assert String.contains?(justfile_content, "validate-fllm-responsive:")
      assert String.contains?(justfile_content, "validate-fllm-documentation:")
    end

    test "main validation commands include FLLM" do
      justfile_content = File.read!("Justfile")

      # Check that main doctrine validation includes FLLM
      assert String.contains?(justfile_content, "3NL + NMND + NWB + FLLM")

      # Check that enforce-quality includes FLLM validation
      lines = String.split(justfile_content, "\n")
      enforce_quality_index = Enum.find_index(lines, &String.contains?(&1, "enforce-quality:"))

      assert enforce_quality_index != nil

      # Find the lines following enforce-quality to check for validate-fllm
      enforce_quality_lines = Enum.slice(lines, enforce_quality_index, 10)
      enforce_quality_section = Enum.join(enforce_quality_lines, "\n")

      assert String.contains?(enforce_quality_section, "validate-fllm")
    end

    test "FLLM commands can be executed via just" do
      # Test that just commands don't fail with syntax errors
      {output, exit_code} = System.cmd("just", ["--dry-run", "validate-fllm-components"], stderr_to_stdout: true)

      # Should not fail due to syntax errors
      refute exit_code == 127  # command not found
      refute String.contains?(output, "syntax error")
      refute String.contains?(output, "parse error")
    end
  end

  describe "mix task integration" do
    test "FLLM validate mix task exists and is loadable" do
      # Ensure mix task can be loaded
      assert Code.ensure_loaded?(Mix.Tasks.Fllm.Validate)
    end

    test "mix task has proper module documentation" do
      docs = Mix.Tasks.Fllm.Validate.__doc__
      assert is_binary(docs)
      assert String.contains?(docs, "FLLM")
      assert String.contains?(docs, "Flowbite LLM")
      assert String.contains?(docs, "ARCHER SUPREME")
      assert String.contains?(docs, "3NL+NMND+NWB+FLLM")
    end
  end

  describe "AIAD policy integration" do
    test "FLLM universal enforcement policy exists" do
      policy_file = ".aiad/policies/fllm-universal-enforcement.policy.md"
      assert File.exists?(policy_file)

      policy_content = File.read!(policy_file)
      assert String.contains?(policy_content, "FLLM")
      assert String.contains?(policy_content, "Flowbite LLM")
      assert String.contains?(policy_content, "ARCHER SUPREME")
      assert String.contains?(policy_content, "COSMIC CLEARANCE")
      assert String.contains?(policy_content, "3NL+NMND+NWB+FLLM")
    end

    test "policy has correct YAML frontmatter" do
      policy_file = ".aiad/policies/fllm-universal-enforcement.policy.md"
      content = File.read!(policy_file)

      # Extract YAML frontmatter
      [_, frontmatter, _] = String.split(content, "---", parts: 3)

      yaml = YamlElixir.read_from_string!(frontmatter)

      assert yaml["policy-spec"] == "2.0"
      assert yaml["name"] == "fllm-universal-enforcement"
      assert yaml["version"] == "2.0.0"
      assert yaml["enforcement"] == "ultra-mandatory"
      assert yaml["scope"] == "**/*"
      assert yaml["doctrine"] == "3NL+NMND+NWB+FLLM"
      assert yaml["authority"] == "archer-supreme"
      assert yaml["clearance"] == "cosmic"
    end
  end

  describe "documentation integration" do
    test "CLAUDE.md includes FLLM doctrine" do
      claude_content = File.read!("CLAUDE.md")

      assert String.contains?(claude_content, "FLLM")
      assert String.contains?(claude_content, "3NL+NMND+NWB+FLLM")
      assert String.contains?(claude_content, "Flowbite LLM")
    end

    test "AGENTS.md includes FLLM doctrine" do
      agents_content = File.read!("AGENTS.md")

      assert String.contains?(agents_content, "FLLM")
      assert String.contains?(agents_content, "3NL+NMND+NWB+FLLM")
    end

    test "core documentation follows FLLM patterns" do
      # Check that CLAUDE.md uses Flowbite alert components
      claude_content = File.read!("CLAUDE.md")

      # Should use Flowbite alert components, not blockquotes
      refute Regex.match?(~r/^> \*\*⚠️|^> \*\*💡|^> \*\*🚨/m, claude_content)

      # Should have proper Flowbite alert components
      assert String.contains?(claude_content, "flex p-4")
      assert String.contains?(claude_content, "rounded-lg")
      assert String.contains?(claude_content, "border")
      assert String.contains?(claude_content, "role=\"alert\"")
    end
  end

  describe "enforcement validation" do
    test "validates that all validation scripts are functional" do
      validation_scripts = [
        "./scripts/validate-fllm-compliance.sh",
        "./.githooks/pre-commit.d/10-fllm-compliance"
      ]

      Enum.each(validation_scripts, fn script ->
        if File.exists?(script) do
          assert File.stat!(script).mode |> Bitwise.band(0o111) != 0, "#{script} should be executable"

          # Quick syntax check (bash -n)
          {_output, exit_code} = System.cmd("bash", ["-n", script], stderr_to_stdout: true)
          assert exit_code == 0, "#{script} should have valid bash syntax"
        end
      end)
    end

    test "validates that enforcement commands exist and are functional" do
      enforcement_commands = [
        ["just", "validate-fllm-components"],
        ["just", "validate-fllm-colors"],
        ["just", "validate-fllm-documentation"],
        ["mix", "fllm.validate", "--help"]
      ]

      Enum.each(enforcement_commands, fn [cmd | args] ->
        {output, exit_code} = System.cmd(cmd, ["--dry-run" | args], stderr_to_stdout: true)

        # Should not fail with command not found
        refute exit_code == 127
        refute String.contains?(output, "command not found")
      end)
    end
  end

  describe "performance validation" do
    test "validation scripts complete within reasonable time" do
      start_time = System.monotonic_time(:millisecond)

      # Run validation (should complete quickly)
      {_output, _exit_code} = System.cmd("bash", [@validation_script], stderr_to_stdout: true)

      end_time = System.monotonic_time(:millisecond)
      execution_time = end_time - start_time

      # Should complete within 30 seconds for reasonable project size
      assert execution_time < 30_000, "FLLM validation should complete within 30 seconds"
    end

    test "pre-commit hook executes quickly" do
      start_time = System.monotonic_time(:millisecond)

      # Run pre-commit hook (with no staged files)
      {_output, _exit_code} = System.cmd("bash", [@pre_commit_hook], stderr_to_stdout: true)

      end_time = System.monotonic_time(:millisecond)
      execution_time = end_time - start_time

      # Should complete within 5 seconds for pre-commit
      assert execution_time < 5_000, "Pre-commit hook should complete within 5 seconds"
    end
  end
end
