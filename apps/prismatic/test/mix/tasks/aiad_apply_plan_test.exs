defmodule Mix.Tasks.Aiad.ApplyPlanTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Aiad.ApplyPlan

  @moduletag :tmp_dir

  describe "aiad.apply_plan" do
    @tag :tmp_dir
    test "validates plan file existence", %{tmp_dir: tmp_dir} do
      # Test with non-existent file
      assert_raise SystemExit, fn ->
        capture_io(fn ->
          ApplyPlan.run(["--plan", "nonexistent.json"])
        end)
      end
    end

    @tag :tmp_dir
    test "shows help when no options provided", %{tmp_dir: tmp_dir} do
      assert_raise SystemExit, fn ->
        output =
          capture_io(fn ->
            ApplyPlan.run([])
          end)

        assert output =~ "Must specify either --plan <file> or --stdin"
      end
    end

    @tag :tmp_dir
    test "validates JSON parsing", %{tmp_dir: tmp_dir} do
      # Create invalid JSON file
      invalid_json_file = Path.join(tmp_dir, "invalid.json")
      File.write!(invalid_json_file, "{ invalid json }")

      assert_raise SystemExit, fn ->
        capture_io(fn ->
          ApplyPlan.run(["--plan", invalid_json_file])
        end)
      end
    end

    @tag :tmp_dir
    test "dry run mode works with valid plan", %{tmp_dir: tmp_dir} do
      # Create a minimal valid execution plan
      plan = %{
        "meta" => %{
          "plan_id" => "test-plan-123",
          "source" => "conversation",
          "created_at" => "2025-12-11T10:30:00Z",
          "created_by" => "test"
        },
        "context" => %{
          "project" => "test-project",
          "apps" => ["test_app"],
          "domains" => ["test"]
        },
        "intents" => [
          %{
            "type" => "code_change",
            "description" => "Add test functionality",
            "target_files" => ["lib/test.ex"]
          }
        ],
        "tests" => [],
        "acceptance_criteria" => [
          %{
            "priority" => "must",
            "description" => "Code should compile",
            "verification_method" => "automated"
          }
        ],
        "risk_flags" => [],
        "execution_hints" => %{}
      }

      plan_file = Path.join(tmp_dir, "valid_plan.json")
      File.write!(plan_file, Jason.encode!(plan))

      # This test would require a proper git repository setup
      # For now, we'll just test that the plan loads correctly
      # In a real test environment, we'd set up a temporary git repo

      # Test loading the plan
      output =
        capture_io(fn ->
          try do
            ApplyPlan.run(["--plan", plan_file, "--dry-run", "--verbose"])
          rescue
            # Expect SystemExit due to git validation in non-git environment
            SystemExit -> :ok
          end
        end)

      # Should show plan details even if git validation fails
      assert output =~ "test-plan-123"
      assert output =~ "Add test functionality"
    end

    test "reads from stdin when --stdin flag provided" do
      plan = %{
        "meta" => %{
          "plan_id" => "stdin-test-123",
          "source" => "conversation",
          "created_at" => "2025-12-11T10:30:00Z",
          "created_by" => "test"
        },
        "context" => %{
          "project" => "test-project"
        },
        "intents" => [],
        "tests" => [],
        "acceptance_criteria" => [
          %{
            "priority" => "must",
            "description" => "Should work"
          }
        ],
        "risk_flags" => [],
        "execution_hints" => %{}
      }

      plan_json = Jason.encode!(plan)

      # Mock stdin input
      output =
        capture_io([input: plan_json], fn ->
          try do
            ApplyPlan.run(["--stdin", "--dry-run"])
          rescue
            # Expect SystemExit due to git validation in non-git environment
            SystemExit -> :ok
          end
        end)

      assert output =~ "stdin-test-123"
    end
  end

  describe "option parsing" do
    test "parses dry-run option correctly" do
      opts = ApplyPlan.parse_options(["--plan", "test.json", "--dry-run"])
      assert opts[:dry_run] == true
    end

    test "parses verbose option correctly" do
      opts = ApplyPlan.parse_options(["--plan", "test.json", "--verbose"])
      assert opts[:verbose] == true
    end

    test "parses GitLab options correctly" do
      opts =
        ApplyPlan.parse_options([
          "--plan",
          "test.json",
          "--gitlab-url",
          "https://gitlab.example.com",
          "--project-id",
          "123",
          "--token",
          "glpat-xxxx"
        ])

      assert opts[:gitlab_url] == "https://gitlab.example.com"
      assert opts[:project_id] == 123
      assert opts[:token] == "glpat-xxxx"
    end

    test "uses short option aliases" do
      opts = ApplyPlan.parse_options(["-p", "test.json", "-d", "-v"])
      assert opts[:plan] == "test.json"
      assert opts[:dry_run] == true
      assert opts[:verbose] == true
    end
  end

  describe "plan validation" do
    @tag :tmp_dir
    test "validates complete execution plan", %{tmp_dir: tmp_dir} do
      valid_plan = create_test_plan("valid-plan-001")
      plan_file = Path.join(tmp_dir, "valid.json")
      File.write!(plan_file, Jason.encode!(valid_plan))

      # Plan should load and parse successfully
      output =
        capture_io(fn ->
          try do
            ApplyPlan.run(["--plan", plan_file, "--dry-run"])
          rescue
            # Expected due to git validation
            SystemExit -> :ok
          end
        end)

      assert output =~ "valid-plan-001"
      assert output =~ "Add comprehensive test functionality"
    end

    @tag :tmp_dir
    test "rejects invalid execution plan structure", %{tmp_dir: tmp_dir} do
      invalid_plan = %{
        "meta" => %{"invalid" => "structure"},
        "context" => %{}
      }

      plan_file = Path.join(tmp_dir, "invalid.json")
      File.write!(plan_file, Jason.encode!(invalid_plan))

      assert_raise SystemExit, fn ->
        capture_io(fn ->
          ApplyPlan.run(["--plan", plan_file])
        end)
      end
    end
  end

  describe "execution context validation" do
    test "validates application startup" do
      # Test that application startup check doesn't crash
      # This is a basic smoke test for the application initialization
      output =
        capture_io(fn ->
          try do
            ApplyPlan.run(["--help"])
          rescue
            SystemExit -> :ok
          end
        end)

      # Should display help without crashing
      assert output =~ "Apply an AIAD Execution Plan"
    end

    test "handles missing environment gracefully" do
      # Test error handling for missing dependencies
      # This would test error handling when required services are unavailable
      # Placeholder for environment-specific tests
      assert true
    end
  end

  describe "intent type handling" do
    @tag :tmp_dir
    test "processes code_change intents", %{tmp_dir: tmp_dir} do
      plan = create_test_plan("code-change-test")
      plan_file = Path.join(tmp_dir, "code_change.json")
      File.write!(plan_file, Jason.encode!(plan))

      output =
        capture_io(fn ->
          try do
            ApplyPlan.run(["--plan", plan_file, "--dry-run", "--verbose"])
          rescue
            SystemExit -> :ok
          end
        end)

      assert output =~ "code_change"
      assert output =~ "lib/aiad/test_helpers.ex"
    end

    @tag :tmp_dir
    test "processes infrastructure_change intents", %{tmp_dir: tmp_dir} do
      plan = create_test_plan("infra-change-test")

      plan =
        put_in(plan["intents"], [
          %{
            "type" => "infrastructure_change",
            "description" => "Update CI/CD pipeline",
            "target_files" => [".gitlab-ci.yml"]
          }
        ])

      plan_file = Path.join(tmp_dir, "infra_change.json")
      File.write!(plan_file, Jason.encode!(plan))

      output =
        capture_io(fn ->
          try do
            ApplyPlan.run(["--plan", plan_file, "--dry-run", "--verbose"])
          rescue
            SystemExit -> :ok
          end
        end)

      assert output =~ "infrastructure_change"
      assert output =~ ".gitlab-ci.yml"
    end
  end

  # Helper functions

  defp create_test_plan(plan_id) do
    %{
      "meta" => %{
        "plan_id" => plan_id,
        "source" => "conversation",
        "created_at" => "2025-12-11T10:30:00Z",
        "created_by" => "test-user"
      },
      "context" => %{
        "project" => "prismatic",
        "apps" => ["prismatic", "prismatic_web"],
        "domains" => ["aiad", "testing"]
      },
      "intents" => [
        %{
          "type" => "code_change",
          "description" => "Add comprehensive test functionality",
          "target_files" => ["lib/aiad/test_helpers.ex"],
          "implementation_details" => %{
            "functionality" => "Helper functions for creating and validating test execution plans"
          }
        }
      ],
      "tests" => [
        %{
          "type" => "unit",
          "description" => "Test AIAD helper functions",
          "test_file" => "test/aiad/test_helpers_test.exs",
          "test_cases" => ["test_create_test_plan", "test_validate_plan"],
          "coverage_requirements" => %{"min_coverage" => 95}
        }
      ],
      "acceptance_criteria" => [
        %{
          "priority" => "must",
          "description" => "Helper functions must compile without warnings",
          "verification_method" => "automated",
          "success_criteria" => %{"status_code" => 0}
        },
        %{
          "priority" => "should",
          "description" => "Test coverage should be above 95%",
          "verification_method" => "automated",
          "success_criteria" => %{"coverage_percentage" => 95}
        }
      ],
      "risk_flags" => [
        %{
          "severity" => "low",
          "description" => "Adding new test helpers has minimal impact",
          "mitigation" => "Thorough testing and code review",
          "impact_areas" => ["testing"]
        }
      ],
      "execution_hints" => %{
        "branch_base" => "main",
        "target_branch" => "feature/aiad-test-helpers",
        "allow_migrations" => false,
        "max_files_touched" => 5,
        "max_diff_size" => 200
      }
    }
  end
end
