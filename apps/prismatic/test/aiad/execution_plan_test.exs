defmodule AIAD.ExecutionPlanTest do
  use ExUnit.Case, async: true

  alias AIAD.ExecutionPlan

  describe "new/1" do
    test "creates a valid execution plan from map" do
      attrs = %{
        "meta" => %{
          "plan_id" => "plan-123",
          "source" => "conversation",
          "created_by" => "test-user"
        },
        "context" => %{
          "project" => "prismatic",
          "apps" => ["prismatic", "prismatic_web"],
          "domains" => ["llm", "storage"]
        },
        "intents" => [
          %{
            "type" => "code_change",
            "description" => "Add new endpoint",
            "target_files" => ["lib/prismatic_web/router.ex"],
            "implementation_details" => %{"method" => "post"}
          }
        ],
        "tests" => [
          %{
            "type" => "unit",
            "description" => "Test new endpoint",
            "test_file" => "test/prismatic_web/router_test.exs",
            "test_cases" => ["test_new_endpoint"],
            "coverage_requirements" => %{"min_coverage" => 90}
          }
        ],
        "acceptance_criteria" => [
          %{
            "priority" => "must",
            "description" => "Endpoint returns 200",
            "verification_method" => "automated",
            "success_criteria" => %{"status_code" => 200}
          }
        ],
        "risk_flags" => [
          %{
            "severity" => "low",
            "description" => "Minor API change",
            "mitigation" => "Test thoroughly",
            "impact_areas" => ["api"]
          }
        ],
        "execution_hints" => %{
          "branch_base" => "main",
          "target_branch" => "feature/new-endpoint",
          "allow_migrations" => false,
          "max_files_touched" => 5,
          "max_diff_size" => 500
        }
      }

      assert {:ok, plan} = ExecutionPlan.new(attrs)
      assert plan.meta.plan_id == "plan-123"
      assert plan.context.project == "prismatic"
      assert length(plan.intents) == 1
      assert length(plan.tests) == 1
      assert length(plan.acceptance_criteria) == 1
      assert length(plan.risk_flags) == 1
      assert plan.execution_hints.branch_base == "main"
    end

    test "creates plan with minimal data" do
      attrs = %{
        "meta" => %{},
        "context" => %{},
        "intents" => [],
        "tests" => [],
        "acceptance_criteria" => [],
        "risk_flags" => [],
        "execution_hints" => %{}
      }

      assert {:ok, plan} = ExecutionPlan.new(attrs)
      assert is_binary(plan.meta.plan_id)
      assert plan.meta.source == "conversation"
      assert plan.context.project == "unknown"
      assert plan.intents == []
    end
  end

  describe "validate/1" do
    test "validates a complete execution plan" do
      {:ok, plan} =
        ExecutionPlan.new(%{
          "meta" => %{
            "plan_id" => "plan-123",
            "source" => "conversation",
            "created_by" => "test"
          },
          "context" => %{
            "project" => "test-project"
          },
          "intents" => [
            %{
              "type" => "code_change",
              "description" => "Test change"
            }
          ],
          "tests" => [],
          "acceptance_criteria" => [
            %{
              "priority" => "must",
              "description" => "Must work"
            }
          ],
          "risk_flags" => [],
          "execution_hints" => %{}
        })

      assert :ok = ExecutionPlan.validate(plan)
    end
  end

  describe "to_json/1 and from_json/1" do
    test "round-trip JSON conversion" do
      attrs = %{
        "meta" => %{
          "plan_id" => "plan-456",
          "source" => "template"
        },
        "context" => %{
          "project" => "test"
        },
        "intents" => [],
        "tests" => [],
        "acceptance_criteria" => [],
        "risk_flags" => [],
        "execution_hints" => %{}
      }

      # Create plan
      {:ok, original_plan} = ExecutionPlan.new(attrs)

      # Convert to JSON
      {:ok, json_string} = ExecutionPlan.to_json(original_plan)
      assert is_binary(json_string)

      # Convert back from JSON
      {:ok, restored_plan} = ExecutionPlan.from_json(json_string)

      # Verify data is preserved (plan_id will be the same since it's in JSON)
      assert restored_plan.meta.plan_id == "plan-456"
      assert restored_plan.meta.source == original_plan.meta.source
      assert restored_plan.context.project == original_plan.context.project
    end

    test "handles invalid JSON" do
      assert {:error, _} = ExecutionPlan.from_json("invalid json")
    end
  end

  describe "intent types" do
    test "supports all defined intent types" do
      types = [:code_change, :infra_change, :doc_update, :config_change]

      for type <- types do
        attrs = %{
          "meta" => %{"plan_id" => "test", "source" => "test", "created_by" => "test"},
          "context" => %{"project" => "test"},
          "intents" => [%{"type" => Atom.to_string(type), "description" => "test"}],
          "tests" => [],
          "acceptance_criteria" => [],
          "risk_flags" => [],
          "execution_hints" => %{}
        }

        assert {:ok, plan} = ExecutionPlan.new(attrs)
        assert length(plan.intents) == 1
        [intent] = plan.intents
        assert intent.type == type
      end
    end
  end

  describe "validation edge cases" do
    test "rejects invalid intent type" do
      attrs = %{
        "meta" => %{"plan_id" => "test", "source" => "conversation", "created_by" => "test"},
        "context" => %{"project" => "test"},
        "intents" => [%{"type" => "invalid_type", "description" => "test"}],
        "tests" => [],
        "acceptance_criteria" => [],
        "risk_flags" => [],
        "execution_hints" => %{}
      }

      # Should fail at creation time, not validation
      assert {:error, _} = ExecutionPlan.new(attrs)
    end

    test "rejects empty description for intent" do
      attrs = %{
        "meta" => %{"plan_id" => "test", "source" => "conversation", "created_by" => "test"},
        "context" => %{"project" => "test"},
        "intents" => [%{"type" => "code_change", "description" => ""}],
        "tests" => [],
        "acceptance_criteria" => [],
        "risk_flags" => [],
        "execution_hints" => %{}
      }

      # Should fail at creation time due to empty description
      assert {:error, _} = ExecutionPlan.new(attrs)
    end
  end
end
