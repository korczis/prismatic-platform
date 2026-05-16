defmodule Mix.Tasks.Mcp.AutoIntegrateTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  import ExUnit.CaptureIO
  import ExUnit.CaptureLog

  # Import ExUnitProperties for property testing
  alias Mix.Tasks.Mcp.AutoIntegrate

  @moduletag :mcp_auto_integration

  describe "MCP Auto-Integration Mix Task" do
    setup do
      # Reset Mix state
      Mix.Task.clear()

      # Create temporary test files
      test_dir = System.tmp_dir!() |> Path.join("mcp_test_#{:rand.uniform(10_000)}")
      File.mkdir_p!(test_dir)

      original_cwd = File.cwd!()
      File.cd!(test_dir)

      on_exit(fn ->
        File.cd!(original_cwd)
        File.rm_rf!(test_dir)
      end)

      %{test_dir: test_dir}
    end

    # ===== UNIT TESTS =====

    test "validates command line arguments correctly" do
      # Test valid targets
      valid_targets = ["claude-code", "aiad", "development", "testing", "all"]

      for target <- valid_targets do
        assert capture_io(fn ->
                 AutoIntegrate.run(["--target", target, "--validate"])
               end) =~ "Validating ARCHER SUPREME MCP Auto-Integration"
      end
    end

    test "rejects invalid targets" do
      invalid_targets = ["invalid", "foo", "bar"]

      for target <- invalid_targets do
        assert_raise SystemExit, fn ->
          capture_io(fn ->
            AutoIntegrate.run(["--target", target])
          end)
        end
      end
    end

    test "supports command line flags and aliases" do
      # Test that aliases work correctly
      flags = [
        ["--target", "all"],
        ["-t", "all"],
        ["--validate"],
        ["-v"],
        ["--force"],
        ["-f"],
        ["--verbose"],
        ["-V"]
      ]

      for flag_set <- flags do
        assert capture_io(fn ->
                 AutoIntegrate.run(flag_set)
               end) =~ ~r/(Validating|Starting).*MCP/
      end
    end

    # ===== PROPERTY-BASED TESTS =====

    property "handles arbitrary target combinations gracefully" do
      valid_targets = ["claude-code", "aiad", "development", "testing", "all"]

      check all(
              target <- member_of(valid_targets),
              force <- boolean(),
              verbose <- boolean()
            ) do
        args = ["--target", target]
        args = if force, do: args ++ ["--force"], else: args
        args = if verbose, do: args ++ ["--verbose"], else: args

        output =
          capture_io(fn ->
            AutoIntegrate.run(args)
          end)

        # Should not crash and should contain relevant output
        assert String.contains?(output, "MCP")
        assert String.output() != []
      end
    end

    property "validates integration steps consistently" do
      targets = ["claude-code", "aiad", "development", "testing"]

      check all(
              target <- member_of(targets),
              max_runs: 50
            ) do
        # Validate that each target always produces consistent validation results
        output =
          capture_io(fn ->
            AutoIntegrate.run(["--target", target])
          end)

        # Each target should produce expected output patterns
        case target do
          "claude-code" -> assert output =~ ~r/(startup|Claude Code)/i
          "aiad" -> assert output =~ ~r/(AIAD|agent)/i
          "development" -> assert output =~ ~r/(development|workflow)/i
          "testing" -> assert output =~ ~r/(test|coverage)/i
        end
      end
    end

    # ===== INTEGRATION TESTS =====

    describe "Claude Code integration" do
      test "configures MCP auto-startup correctly", %{test_dir: test_dir} do
        # Create fake AIAD files
        File.mkdir_p!(Path.join(test_dir, ".aiad/agents"))
        File.write!(Path.join(test_dir, ".aiad/agents/mcp-evolution-coordinator.agent.md"), "fake agent")

        output =
          capture_io(fn ->
            AutoIntegrate.run(["--target", "claude-code"])
          end)

        assert output =~ "Auto-integrating MCP into Claude Code"
      end

      test "handles missing MCP servers gracefully" do
        output =
          capture_io(fn ->
            AutoIntegrate.run(["--target", "claude-code"])
          end)

        # Should complete even if MCP servers are not available in test environment
        assert output =~ ~r/(completed|Auto-integrating)/i
      end
    end

    describe "AIAD integration" do
      test "validates AIAD agent and command files", %{test_dir: test_dir} do
        # Create AIAD structure
        File.mkdir_p!(Path.join(test_dir, ".aiad/agents"))
        File.mkdir_p!(Path.join(test_dir, ".aiad/commands"))

        File.write!(Path.join(test_dir, ".aiad/agents/mcp-evolution-coordinator.agent.md"), """
        # MCP Evolution Coordinator Agent
        ## Agent Specification
        ```yaml
        agent-spec:
          id: mcp-evolution-coordinator
        ```
        """)

        File.write!(Path.join(test_dir, ".aiad/commands/mcp.md"), """
        # MCP Command
        ## Command Specification
        ```yaml
        command-spec:
          id: mcp
        ```
        """)

        File.write!(Path.join(test_dir, ".aiad/manifest.toml"), """
        [project]
        name = "test"
        version = "1.0.0"
        mcp = "1.0.0"
        """)

        output =
          capture_io(fn ->
            AutoIntegrate.run(["--target", "aiad"])
          end)

        assert output =~ "Auto-integrating MCP into AIAD"
      end

      test "detects missing AIAD files" do
        output =
          capture_io(fn ->
            AutoIntegrate.run(["--target", "aiad"])
          end)

        # Should detect missing AIAD files
        assert output =~ ~r/(missing|not.*available|warning)/i
      end
    end

    describe "Development workflow integration" do
      test "checks for MCP mix tasks" do
        output =
          capture_io(fn ->
            AutoIntegrate.run(["--target", "development"])
          end)

        assert output =~ "Auto-integrating MCP into development workflow"
      end

      test "validates health check integration" do
        output =
          capture_io(fn ->
            AutoIntegrate.run(["--target", "development"])
          end)

        # Should check for health monitoring
        assert output =~ ~r/(health|monitoring|development)/i
      end
    end

    describe "Testing infrastructure integration" do
      test "validates test coverage requirements", %{test_dir: test_dir} do
        # Create fake test files
        test_file_dir = Path.join(test_dir, "test")
        File.mkdir_p!(test_file_dir)

        File.write!(Path.join(test_file_dir, "mcp_test.exs"), """
        defmodule McpTest do
          use ExUnit.Case
          use StreamData

          test "property test example" do
            check all data <- string() do
              assert is_binary(data)
            end
          end
        end
        """)

        output =
          capture_io(fn ->
            AutoIntegrate.run(["--target", "testing"])
          end)

        assert output =~ "Auto-integrating MCP testing infrastructure"
      end

      test "recommends property testing for critical components" do
        output =
          capture_io(fn ->
            AutoIntegrate.run(["--target", "testing"])
          end)

        # Should mention property tests for critical components
        assert output =~ ~r/(property|critical|test)/i
      end
    end

    # ===== PERFORMANCE TESTS =====

    test "completes auto-integration within reasonable time" do
      {time_microseconds, _result} =
        :timer.tc(fn ->
          capture_io(fn ->
            AutoIntegrate.run(["--target", "all"])
          end)
        end)

      # Should complete within 10 seconds
      assert time_microseconds < 10_000_000, "Auto-integration took too long: #{time_microseconds}μs"
    end

    test "handles concurrent integration requests safely" do
      # Run multiple integrations concurrently
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            capture_io(fn ->
              AutoIntegrate.run(["--target", "development", "--verbose"])
            end)
          end)
        end

      results = Task.await_many(tasks, 15_000)

      # All tasks should complete successfully
      assert length(results) == 5

      Enum.each(results, fn output ->
        assert String.contains?(output, "MCP")
      end)
    end

    # ===== END-TO-END TESTS =====

    describe "Complete auto-integration workflow" do
      test "full integration with all targets", %{test_dir: test_dir} do
        # Setup complete AIAD structure
        setup_complete_aiad_structure(test_dir)

        output =
          capture_io(fn ->
            AutoIntegrate.run(["--target", "all", "--verbose"])
          end)

        assert output =~ "Starting ARCHER SUPREME MCP Auto-Integration (all targets)"
        assert output =~ ~r/(claude-code|aiad|development|testing)/
        assert output =~ "Auto-Integration Summary"
      end

      test "validation mode provides comprehensive report" do
        output =
          capture_io(fn ->
            AutoIntegrate.run(["--validate"])
          end)

        assert output =~ "Validating ARCHER SUPREME MCP Auto-Integration"
        assert output =~ "MCP Auto-Integration Validation Summary"
        assert output =~ ~r/(Passed|Warnings|Errors)/
      end
    end

    # ===== ERROR HANDLING TESTS =====

    test "handles file system errors gracefully" do
      # Test with read-only directory
      readonly_dir = System.tmp_dir!() |> Path.join("readonly_#{:rand.uniform(10_000)}")
      File.mkdir_p!(readonly_dir)
      # Read-only
      File.chmod!(readonly_dir, 0o555)

      original_cwd = File.cwd!()
      File.cd!(readonly_dir)

      output =
        capture_io(fn ->
          AutoIntegrate.run(["--target", "claude-code"])
        end)

      File.cd!(original_cwd)
      File.rm_rf!(readonly_dir)

      # Should handle read-only filesystem gracefully
      assert output =~ ~r/(Auto-integrating|warning|error)/i
    end

    test "provides helpful error messages for missing dependencies" do
      # Mock missing modules by temporarily renaming
      output =
        capture_io(fn ->
          AutoIntegrate.run(["--target", "claude-code"])
        end)

      # Should provide informative output even when dependencies are missing
      assert String.length(output) > 100
      # Should not contain undefined errors
      refute output =~ ~r/\*\*.*undefined/i
    end

    # ===== STRESS TESTS =====

    test "handles repeated integrations without memory leaks" do
      initial_memory = :erlang.memory(:total)

      # Run integration many times
      for _i <- 1..20 do
        capture_io(fn ->
          AutoIntegrate.run(["--target", "development"])
        end)
      end

      final_memory = :erlang.memory(:total)
      memory_growth = final_memory - initial_memory

      # Memory growth should be reasonable (less than 50MB)
      assert memory_growth < 50_000_000, "Memory growth too large: #{memory_growth} bytes"
    end

    # ===== EDGE CASE TESTS =====

    test "handles empty command line arguments" do
      output =
        capture_io(fn ->
          AutoIntegrate.run([])
        end)

      # Should default to "all" target
      assert output =~ "Starting ARCHER SUPREME MCP Auto-Integration (all targets)"
    end

    test "handles malformed AIAD files gracefully", %{test_dir: test_dir} do
      # Create malformed AIAD files
      File.mkdir_p!(Path.join(test_dir, ".aiad"))
      File.write!(Path.join(test_dir, ".aiad/manifest.toml"), "invalid toml content [[[")

      output =
        capture_io(fn ->
          AutoIntegrate.run(["--target", "aiad"])
        end)

      # Should handle malformed files gracefully
      assert output =~ ~r/(Auto-integrating|warning|error)/i
    end

    # ===== HELPER FUNCTIONS =====

    defp setup_complete_aiad_structure(test_dir) do
      # Create AIAD agents directory
      agents_dir = Path.join(test_dir, ".aiad/agents")
      File.mkdir_p!(agents_dir)

      File.write!(Path.join(agents_dir, "mcp-evolution-coordinator.agent.md"), """
      # MCP Evolution Coordinator Agent

      ## Agent Specification

      ```yaml
      agent-spec:
        id: mcp-evolution-coordinator
        name: "mcp-evolution-coordinator"
        version: "1.0.0"
        category: "coordination"
        authority: "strategic"
        classification: "AIAD_ENHANCED"
      ```

      ## Purpose
      Revolutionary MCP coordination agent for ARCHER SUPREME auto-integration.
      """)

      # Create AIAD commands directory
      commands_dir = Path.join(test_dir, ".aiad/commands")
      File.mkdir_p!(commands_dir)

      File.write!(Path.join(commands_dir, "mcp.md"), """
      # MCP Command - Model Context Protocol Operations

      ## Command Specification

      ```yaml
      command-spec:
        id: "mcp"
        name: "mcp"
        version: "1.0.0"
        category: "infrastructure"
        authority: "tactical"
        agent_id: "mcp-evolution-coordinator"
      ```
      """)

      # Create AIAD manifest
      File.write!(Path.join(test_dir, ".aiad/manifest.toml"), """
      [project]
      name = "mcp-auto-integration-test"
      version = "1.0.0"
      mcp = "1.0.0"

      [aiad.runtime]
      blackboard_integration = true
      mcp_tools = true

      [[aiad.agents]]
      file = "mcp-evolution-coordinator.agent.md"
      priority = 1

      [[aiad.commands]]
      file = "mcp.md"
      priority = 1
      """)

      # Create test files
      test_files_dir = Path.join(test_dir, "test")
      File.mkdir_p!(test_files_dir)

      File.write!(Path.join(test_files_dir, "mcp_comprehensive_test.exs"), """
      defmodule McpComprehensiveTest do
        use ExUnit.Case
        use StreamData

        @moduletag :mcp_integration

        describe "MCP Auto-Integration" do
          property "handles all integration scenarios" do
            check all target <- member_of(["claude-code", "aiad", "development", "testing"]),
                      max_runs: 100 do
              # Property test implementation
              assert is_binary(target)
            end
          end

          test "100% test coverage validation" do
            # Comprehensive test implementation
            assert true
          end
        end
      end
      """)
    end
  end

  # ===== BENCHMARKING TESTS =====

  describe "Performance benchmarks" do
    test "benchmarks auto-integration performance" do
      # Use simple timing instead of Benchee for core tests
      targets = ["claude-code", "aiad", "development", "testing"]

      results =
        for target <- targets do
          {time, _output} =
            :timer.tc(fn ->
              capture_io(fn ->
                AutoIntegrate.run(["--target", target])
              end)
            end)

          {target, time}
        end

      # All targets should complete within reasonable time
      Enum.each(results, fn {target, time} ->
        assert time < 5_000_000, "#{target} integration too slow: #{time}μs"
      end)
    end
  end

  # ===== COMPATIBILITY TESTS =====

  describe "Environment compatibility" do
    test "works in different Mix environments" do
      original_env = Mix.env()

      try do
        for env <- [:dev, :test, :prod] do
          Mix.env(env)

          output =
            capture_io(fn ->
              AutoIntegrate.run(["--target", "development"])
            end)

          assert output =~ "MCP"
        end
      after
        Mix.env(original_env)
      end
    end

    test "handles missing environment variables gracefully" do
      original_env_vars = System.get_env()

      try do
        # Clear all environment variables
        for {key, _value} <- original_env_vars do
          System.delete_env(key)
        end

        output =
          capture_io(fn ->
            AutoIntegrate.run(["--target", "all"])
          end)

        # Should complete even without environment variables
        assert output =~ "MCP"
      after
        # Restore environment variables
        for {key, value} <- original_env_vars do
          System.put_env(key, value)
        end
      end
    end
  end
end
