defmodule AIAD.VerificationEngineTest do
  use ExUnit.Case, async: true
  doctest AIAD.VerificationEngine

  alias AIAD.VerificationEngine

  @test_project_dir "test/fixtures/aiad_verification_test_project"

  setup do
    # Clean up test directory
    File.rm_rf!(@test_project_dir)
    create_valid_installation()

    on_exit(fn ->
      File.rm_rf!(@test_project_dir)
    end)

    :ok
  end

  defp create_valid_installation do
    File.mkdir_p!(@test_project_dir)

    # Create valid AIAD installation
    files = %{
      ".aiad/manifest.toml" => """
      [project]
      name = "test-project"
      version = "1.0.0"

      [aiad]
      version = "1.0.0"
      """,
      ".aiad/bin/aiad" => """
      #!/usr/bin/env bash
      # AIAD indexer stub
      echo "Indexing..."
      exit 0
      """,
      "CLAUDE.md" => """
      # CLAUDE.md

      ## Overview

      Test project overview

      ## Architecture

      Architecture details
      """,
      ".claude/session-context/test-session.md" => "# Test Session\n\nContent",
      ".aiad/agents/test-agent.agent.md" => """
      # Test Agent

      ```agent-spec
      name: test-agent
      version: 1.0.0
      ```
      """,
      ".aiad/commands/test-cmd.cmd.md" => """
      # Test Command

      ```command-spec
      name: test-cmd
      ```
      """
    }

    Enum.each(files, fn {path, content} ->
      full_path = Path.join(@test_project_dir, path)
      full_path |> Path.dirname() |> File.mkdir_p!()
      File.write!(full_path, content)
    end)

    # Make aiad executable
    File.chmod!(Path.join(@test_project_dir, ".aiad/bin/aiad"), 0o755)
  end

  describe "verify_installation/1" do
    test "passes all checks for valid installation" do
      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      assert report.all_checks_passed
      assert report.health_score == 100
      assert length(report.checks) == 8
      assert Enum.empty?(report.failures)
      assert Enum.empty?(report.warnings)
    end

    test "includes all 8 checks in report" do
      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      check_names = Enum.map(report.checks, & &1.name)

      assert :manifest_valid in check_names
      assert :aiad_executable in check_names
      assert :claude_md_structure in check_names
      assert :session_context_dir in check_names
      assert :agents_valid in check_names
      assert :commands_valid in check_names
      assert :indexer_runs in check_names
      assert :no_conflicts in check_names
    end

    test "each check has required fields" do
      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      Enum.each(report.checks, fn check ->
        assert Map.has_key?(check, :name)
        assert Map.has_key?(check, :description)
        assert Map.has_key?(check, :result)
        assert Map.has_key?(check, :details)
        assert Map.has_key?(check, :duration_ms)

        assert is_atom(check.name)
        assert is_binary(check.description)
        assert check.result == :pass or match?({:fail, _}, check.result)
        assert is_integer(check.duration_ms)
      end)
    end

    test "report includes timestamp and project path" do
      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      assert %DateTime{} = report.timestamp
      assert report.project_path == @test_project_dir
    end

    test "verification completes under 1 second" do
      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      assert report.total_duration_ms < 1000
    end

    test "returns error for invalid project path" do
      assert {:error, {:invalid_path, _}} =
               VerificationEngine.verify_installation("/nonexistent/path")
    end
  end

  describe "check 1: manifest_valid" do
    test "passes for valid manifest" do
      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      manifest_check = Enum.find(report.checks, &(&1.name == :manifest_valid))
      assert manifest_check.result == :pass
    end

    test "fails when manifest missing" do
      File.rm!(Path.join(@test_project_dir, ".aiad/manifest.toml"))

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      manifest_check = Enum.find(report.checks, &(&1.name == :manifest_valid))
      assert {:fail, :manifest_missing} = manifest_check.result
    end

    test "fails when manifest has invalid structure" do
      manifest_path = Path.join(@test_project_dir, ".aiad/manifest.toml")
      File.write!(manifest_path, "invalid toml content")

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      manifest_check = Enum.find(report.checks, &(&1.name == :manifest_valid))
      assert {:fail, :manifest_invalid_structure} = manifest_check.result
    end
  end

  describe "check 2: aiad_executable" do
    test "passes when binary is executable" do
      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      exec_check = Enum.find(report.checks, &(&1.name == :aiad_executable))
      assert exec_check.result == :pass
    end

    test "fails when binary missing" do
      File.rm!(Path.join(@test_project_dir, ".aiad/bin/aiad"))

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      exec_check = Enum.find(report.checks, &(&1.name == :aiad_executable))
      assert {:fail, :aiad_bin_missing} = exec_check.result
    end

    test "fails when binary not executable" do
      aiad_bin = Path.join(@test_project_dir, ".aiad/bin/aiad")
      File.chmod!(aiad_bin, 0o644)

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      exec_check = Enum.find(report.checks, &(&1.name == :aiad_executable))
      assert {:fail, :aiad_bin_not_executable} = exec_check.result
    end
  end

  describe "check 3: claude_md_structure" do
    test "passes for valid CLAUDE.md" do
      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      claude_check = Enum.find(report.checks, &(&1.name == :claude_md_structure))
      assert claude_check.result == :pass
    end

    test "fails when CLAUDE.md missing" do
      File.rm!(Path.join(@test_project_dir, "CLAUDE.md"))

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      claude_check = Enum.find(report.checks, &(&1.name == :claude_md_structure))
      assert {:fail, :claude_md_missing} = claude_check.result
    end

    test "fails when required sections missing" do
      claude_path = Path.join(@test_project_dir, "CLAUDE.md")
      File.write!(claude_path, "# CLAUDE.md\n\nIncomplete file")

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      claude_check = Enum.find(report.checks, &(&1.name == :claude_md_structure))
      assert {:fail, {:missing_sections, _}} = claude_check.result
    end
  end

  describe "check 4: session_context_dir" do
    test "passes when session-context directory exists" do
      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      session_check = Enum.find(report.checks, &(&1.name == :session_context_dir))
      assert session_check.result == :pass
    end

    test "fails when session-context directory missing" do
      File.rm_rf!(Path.join(@test_project_dir, ".claude/session-context"))

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      session_check = Enum.find(report.checks, &(&1.name == :session_context_dir))
      assert {:fail, :session_context_dir_missing} = session_check.result
    end
  end

  describe "check 5: agents_valid" do
    test "passes when all agents have agent-spec" do
      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      agents_check = Enum.find(report.checks, &(&1.name == :agents_valid))
      assert agents_check.result == :pass
    end

    test "fails when agent missing agent-spec" do
      invalid_agent = Path.join(@test_project_dir, ".aiad/agents/invalid.agent.md")
      File.write!(invalid_agent, "# Invalid Agent\n\nNo spec block")

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      agents_check = Enum.find(report.checks, &(&1.name == :agents_valid))
      assert {:fail, {:invalid_agents, agents}} = agents_check.result
      assert "invalid.agent.md" in agents
    end

    test "fails when agents directory missing" do
      File.rm_rf!(Path.join(@test_project_dir, ".aiad/agents"))

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      agents_check = Enum.find(report.checks, &(&1.name == :agents_valid))
      assert {:fail, :agents_dir_missing} = agents_check.result
    end

    test "fails when no agent files found" do
      agents_dir = Path.join(@test_project_dir, ".aiad/agents")
      File.rm_rf!(agents_dir)
      File.mkdir_p!(agents_dir)

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      agents_check = Enum.find(report.checks, &(&1.name == :agents_valid))
      assert {:fail, :no_agent_files_found} = agents_check.result
    end
  end

  describe "check 6: commands_valid" do
    test "passes when all commands have command-spec" do
      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      commands_check = Enum.find(report.checks, &(&1.name == :commands_valid))
      assert commands_check.result == :pass
    end

    test "fails when command missing command-spec" do
      invalid_cmd = Path.join(@test_project_dir, ".aiad/commands/invalid.cmd.md")
      File.write!(invalid_cmd, "# Invalid Command\n\nNo spec block")

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      commands_check = Enum.find(report.checks, &(&1.name == :commands_valid))
      assert {:fail, {:invalid_commands, commands}} = commands_check.result
      assert "invalid.cmd.md" in commands
    end

    test "passes when commands directory empty (optional)" do
      commands_dir = Path.join(@test_project_dir, ".aiad/commands")
      File.rm_rf!(commands_dir)
      File.mkdir_p!(commands_dir)

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      commands_check = Enum.find(report.checks, &(&1.name == :commands_valid))
      assert commands_check.result == :pass
    end
  end

  describe "check 7: indexer_runs" do
    test "passes when indexer executes successfully" do
      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      indexer_check = Enum.find(report.checks, &(&1.name == :indexer_runs))
      assert indexer_check.result == :pass
    end

    test "fails when indexer exits non-zero" do
      aiad_bin = Path.join(@test_project_dir, ".aiad/bin/aiad")

      File.write!(aiad_bin, """
      #!/usr/bin/env bash
      echo "Indexer error"
      exit 1
      """)

      File.chmod!(aiad_bin, 0o755)

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      indexer_check = Enum.find(report.checks, &(&1.name == :indexer_runs))
      assert {:fail, {:indexer_failed, 1, _output}} = indexer_check.result
    end
  end

  describe "check 8: no_conflicts" do
    test "passes when no conflict files exist" do
      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      conflicts_check = Enum.find(report.checks, &(&1.name == :no_conflicts))
      assert conflicts_check.result == :pass
    end

    test "fails when conflict files detected" do
      conflict_file = Path.join(@test_project_dir, "file.conflict")
      File.write!(conflict_file, "Conflict content")

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      conflicts_check = Enum.find(report.checks, &(&1.name == :no_conflicts))
      assert {:fail, {:conflicts_detected, files}} = conflicts_check.result
      assert "file.conflict" in files
    end
  end

  describe "health_score calculation" do
    test "100 when all checks pass" do
      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)
      assert report.health_score == 100
    end

    test "87 when 7 of 8 checks pass" do
      # Make one check fail
      File.rm!(Path.join(@test_project_dir, "CLAUDE.md"))

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)
      assert report.health_score == 87
      assert length(report.failures) == 1
    end

    test "75 when 6 of 8 checks pass" do
      # Make two checks fail
      File.rm!(Path.join(@test_project_dir, "CLAUDE.md"))
      File.rm_rf!(Path.join(@test_project_dir, ".claude/session-context"))

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)
      assert report.health_score == 75
      assert length(report.failures) == 2
    end

    test "0 when all checks fail" do
      # Delete entire installation
      File.rm_rf!(@test_project_dir)
      File.mkdir_p!(@test_project_dir)

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)
      assert report.health_score == 0
      assert length(report.failures) == 8
    end
  end

  describe "failure reporting" do
    test "includes failure details in warnings" do
      # Create invalid agent
      invalid_agent = Path.join(@test_project_dir, ".aiad/agents/invalid.agent.md")
      File.write!(invalid_agent, "# Invalid")

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      refute report.all_checks_passed
      assert not Enum.empty?(report.warnings)
      assert Enum.any?(report.warnings, &String.contains?(&1, "invalid.agent.md"))
    end

    test "failures list only contains failed checks" do
      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      assert Enum.empty?(report.failures)

      # Make one fail
      File.rm!(Path.join(@test_project_dir, "CLAUDE.md"))
      {:ok, report2} = VerificationEngine.verify_installation(@test_project_dir)

      assert length(report2.failures) == 1
      assert hd(report2.failures).name == :claude_md_structure
    end
  end

  describe "integration: realistic scenarios" do
    test "partial installation (some components missing)" do
      # Remove commands (optional)
      File.rm_rf!(Path.join(@test_project_dir, ".aiad/commands"))

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      # Commands are optional, so this should still pass
      assert {:fail, :commands_dir_missing} =
               Enum.find(report.checks, &(&1.name == :commands_valid)).result
    end

    test "corrupted installation (multiple failures)" do
      # Delete multiple critical files
      File.rm!(Path.join(@test_project_dir, ".aiad/manifest.toml"))
      File.rm!(Path.join(@test_project_dir, "CLAUDE.md"))
      File.rm_rf!(Path.join(@test_project_dir, ".aiad/agents"))

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      assert length(report.failures) >= 3
      refute report.all_checks_passed
      assert report.health_score < 50
    end

    test "fresh deployment verification" do
      # Simulate fresh deployment
      create_valid_installation()

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      assert report.all_checks_passed
      assert report.health_score == 100
      assert Enum.all?(report.checks, &(&1.result == :pass))
    end
  end

  describe "performance" do
    test "individual check durations are reasonable" do
      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      Enum.each(report.checks, fn check ->
        # Each check should complete in under 500ms
        assert check.duration_ms < 500,
               "Check #{check.name} took #{check.duration_ms}ms (expected < 500ms)"
      end)
    end

    test "total verification time scales with installation size" do
      # Add more agents
      Enum.each(1..20, fn i ->
        agent_path = Path.join(@test_project_dir, ".aiad/agents/agent-#{i}.agent.md")

        File.write!(agent_path, """
        # Agent #{i}

        ```agent-spec
        name: agent-#{i}
        ```
        """)
      end)

      {:ok, report} = VerificationEngine.verify_installation(@test_project_dir)

      # Even with 20+ agents, should complete under 1s
      assert report.total_duration_ms < 1000
    end
  end
end
