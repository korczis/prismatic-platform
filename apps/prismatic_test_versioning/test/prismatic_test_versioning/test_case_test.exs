defmodule PrismaticTestVersioning.TestCaseTest do
  use ExUnit.Case, async: false

  alias PrismaticTestVersioning.{TestCase, Loader, Enforcement, Cache}

  setup do
    Cache.clear_all()
    Enforcement.clear()
    {:ok, _} = Loader.load_version("v1")
    :ok
  end

  describe "run_scenario/2" do
    test "executes scenario steps in order" do
      scenario = %{
        "id" => "test-scenario",
        "steps" => [
          %{
            "action" => "step1",
            "input" => %{"value" => 1},
            "expected" => %{"result" => true},
            "save_as" => "step1_result"
          },
          %{
            "action" => "step2",
            "input" => %{"previous" => "step1_result"},
            "expected" => %{"result" => true}
          }
        ]
      }

      executor = fn step, input ->
        # Simple executor that succeeds
        {:ok, %{action: step["action"], input: input, success: true}}
      end

      {:ok, result} = TestCase.run_scenario(scenario, executor)

      assert result.all_passed == true
      assert length(result.step_results) == 2
      assert Enum.all?(result.step_results, &(&1.status == :pass))
    end

    test "handles step failure" do
      scenario = %{
        "id" => "test-scenario",
        "steps" => [
          %{
            "action" => "step1",
            "input" => %{},
            "expected" => %{}
          },
          %{
            "action" => "failing_step",
            "input" => %{},
            "expected" => %{}
          }
        ]
      }

      executor = fn step, _input ->
        if step["action"] == "failing_step" do
          {:error, "simulated failure"}
        else
          {:ok, %{}}
        end
      end

      {:ok, result} = TestCase.run_scenario(scenario, executor)

      assert result.all_passed == false
      assert length(result.step_results) == 2

      [first, second] = result.step_results
      assert first.status == :pass
      assert second.status == :fail
    end

    test "handles allowed failures" do
      scenario = %{
        "id" => "test-scenario",
        "steps" => [
          %{
            "action" => "allowed_fail",
            "input" => %{},
            "expected" => %{},
            "allow_failure" => true
          },
          %{
            "action" => "next_step",
            "input" => %{},
            "expected" => %{}
          }
        ]
      }

      executor = fn step, _input ->
        if step["action"] == "allowed_fail" do
          {:error, "allowed failure"}
        else
          {:ok, %{}}
        end
      end

      {:ok, result} = TestCase.run_scenario(scenario, executor)

      # All passed because failure was allowed
      assert result.all_passed == true
      assert length(result.step_results) == 2

      [first, _second] = result.step_results
      assert first.status == :allowed_failure
    end

    test "saves and references step outputs" do
      scenario = %{
        "id" => "test-scenario",
        "steps" => [
          %{
            "action" => "produce_data",
            "input" => %{},
            "expected" => %{},
            "save_as" => "my_data"
          },
          %{
            "action" => "use_data",
            "input" => %{"ref" => "my_data"},
            "expected" => %{}
          }
        ]
      }

      executor = fn step, input ->
        case step["action"] do
          "produce_data" ->
            {:ok, %{value: 42, nested: %{key: "test"}}}

          "use_data" ->
            # The input should have the saved data reference
            {:ok, %{received_ref: input["ref"]}}
        end
      end

      {:ok, result} = TestCase.run_scenario(scenario, executor)

      assert result.all_passed == true
      # The saved_data should contain the output from step 1
      assert Map.has_key?(result.saved_data, "my_data")
      assert result.saved_data["my_data"].value == 42
    end
  end

  describe "validate_output/2" do
    test "validates matching simple values" do
      actual = %{"status" => "success", "count" => 10}
      expected = %{"status" => "success", "count" => 10}

      assert :ok = TestCase.validate_output(actual, expected)
    end

    test "fails on mismatched values" do
      actual = %{"status" => "failure"}
      expected = %{"status" => "success"}

      assert {:error, errors} = TestCase.validate_output(actual, expected)
      assert length(errors) > 0
    end

    test "validates exact_match rule" do
      actual = %{"id" => "ABC123"}
      expected = %{
        "id" => %{"rule" => "exact_match", "value" => "ABC123"}
      }

      assert :ok = TestCase.validate_output(actual, expected)
    end

    test "fails exact_match rule on mismatch" do
      actual = %{"id" => "DIFFERENT"}
      expected = %{
        "id" => %{"rule" => "exact_match", "value" => "ABC123"}
      }

      assert {:error, _} = TestCase.validate_output(actual, expected)
    end

    test "validates one_of rule" do
      actual = %{"status" => "active"}
      expected = %{
        "status" => %{"rule" => "one_of", "values" => ["active", "inactive", "pending"]}
      }

      assert :ok = TestCase.validate_output(actual, expected)
    end

    test "fails one_of rule when not in list" do
      actual = %{"status" => "unknown"}
      expected = %{
        "status" => %{"rule" => "one_of", "values" => ["active", "inactive"]}
      }

      assert {:error, _} = TestCase.validate_output(actual, expected)
    end

    test "validates greater_than rule" do
      actual = %{"count" => 10}
      expected = %{
        "count" => %{"rule" => "greater_than", "value" => 5}
      }

      assert :ok = TestCase.validate_output(actual, expected)
    end

    test "validates is_array rule" do
      actual = %{"items" => [1, 2, 3]}
      expected = %{
        "items" => %{"rule" => "is_array", "min_length" => 2}
      }

      assert :ok = TestCase.validate_output(actual, expected)
    end

    test "validates is_present rule" do
      actual = %{"data" => %{}}
      expected = %{
        "data" => %{"rule" => "is_present"}
      }

      assert :ok = TestCase.validate_output(actual, expected)
    end
  end

  describe "get_scenario/2" do
    test "retrieves scenario by ID" do
      {:ok, scenario} = TestCase.get_scenario("scenario-due-diligence-001", "v1")

      assert scenario["id"] == "scenario-due-diligence-001"
      assert is_list(scenario["steps"])
    end

    test "returns error for non-existent scenario" do
      result = TestCase.get_scenario("non-existent", "v1")

      assert {:error, :not_found} = result
    end
  end
end
