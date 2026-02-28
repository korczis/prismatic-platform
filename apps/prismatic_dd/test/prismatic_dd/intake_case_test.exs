defmodule PrismaticDd.IntakeCaseTest do
  use ExUnit.Case

  alias PrismaticDd.IntakeCase

  setup do
    # Ensure ETS table exists and is clean before each test
    IntakeCase.init()
    :ets.delete_all_objects(:prismatic_dd_intake_cases)
    :ok
  end

  describe "init/0" do
    test "creates ETS table if it doesn't exist" do
      # Delete table if exists
      if :ets.whereis(:prismatic_dd_intake_cases) != :undefined do
        :ets.delete(:prismatic_dd_intake_cases)
      end

      assert IntakeCase.init() == :ok
      assert :ets.whereis(:prismatic_dd_intake_cases) != :undefined
    end

    test "is idempotent - doesn't fail if table already exists" do
      IntakeCase.init()
      assert IntakeCase.init() == :ok
      assert IntakeCase.init() == :ok
    end

    test "creates table with correct options" do
      IntakeCase.init()

      info = :ets.info(:prismatic_dd_intake_cases)
      assert info[:type] == :set
      assert info[:protection] == :public
      assert info[:read_concurrency] == true
    end
  end

  describe "create/1" do
    test "creates intake case with valid parameters" do
      intake_params = %{
        "deal_name" => "Test Acquisition",
        "target_company" => "Target Corp",
        "key_people" => ["John Doe"],
        "jurisdiction" => "US",
        "urgency" => "standard"
      }

      {:ok, intake_case} = IntakeCase.create(intake_params)

      assert %IntakeCase{
               id: id,
               status: :new,
               intake: ^intake_params,
               executive_frame: executive_frame,
               created_at: created_at,
               updated_at: updated_at
             } = intake_case

      assert is_binary(id)
      assert String.length(id) > 0
      assert is_map(executive_frame)
      assert %DateTime{} = created_at
      assert %DateTime{} = updated_at
      assert DateTime.compare(created_at, updated_at) == :eq
    end

    test "stores case in ETS table" do
      intake_params = %{"deal_name" => "ETS Test"}

      {:ok, intake_case} = IntakeCase.create(intake_params)

      # Verify it was stored in ETS
      [{_id, stored_case}] = :ets.lookup(:prismatic_dd_intake_cases, intake_case.id)
      assert stored_case == intake_case
    end

    test "generates executive frame automatically" do
      intake_params = %{
        "deal_name" => "Frame Test",
        "urgency" => "urgent"
      }

      {:ok, intake_case} = IntakeCase.create(intake_params)

      assert %{
               risk_rating: risk_rating,
               scenarios: scenarios,
               red_flags: red_flags,
               next_steps: next_steps
             } = intake_case.executive_frame

      assert is_map(risk_rating)
      assert is_list(scenarios)
      assert is_list(red_flags)
      assert is_list(next_steps)
    end

    test "generates unique IDs for different cases" do
      {:ok, case1} = IntakeCase.create(%{"deal_name" => "Deal 1"})
      {:ok, case2} = IntakeCase.create(%{"deal_name" => "Deal 2"})

      assert case1.id != case2.id
    end

    test "handles empty intake params" do
      {:ok, intake_case} = IntakeCase.create(%{})

      assert %IntakeCase{
               intake: %{},
               executive_frame: executive_frame
             } = intake_case

      # Should still generate executive frame
      assert is_map(executive_frame)
    end

    test "handles complex intake params" do
      complex_params = %{
        "deal_name" => "Complex Deal",
        "metadata" => %{
          "nested" => %{"value" => 123},
          "list" => [1, 2, 3]
        },
        "key_people" => ["Person A", "Person B", "Person C"]
      }

      {:ok, intake_case} = IntakeCase.create(complex_params)
      assert intake_case.intake == complex_params
    end

    test "truncates datetime to second precision" do
      {:ok, intake_case} = IntakeCase.create(%{"deal_name" => "DateTime Test"})

      # Verify microsecond is 0 (truncated)
      assert intake_case.created_at.microsecond == {0, 0}
      assert intake_case.updated_at.microsecond == {0, 0}
    end
  end

  describe "get/1" do
    test "retrieves existing case by ID" do
      intake_params = %{"deal_name" => "Retrieve Test"}
      {:ok, created_case} = IntakeCase.create(intake_params)

      {:ok, retrieved_case} = IntakeCase.get(created_case.id)

      assert retrieved_case == created_case
    end

    test "returns not_found for non-existent ID" do
      assert {:error, :not_found} = IntakeCase.get("non-existent-id")
    end

    test "returns not_found for nil ID" do
      assert {:error, :not_found} = IntakeCase.get(nil)
    end

    test "returns not_found for empty string ID" do
      assert {:error, :not_found} = IntakeCase.get("")
    end

    test "initializes ETS table if not exists" do
      # Delete table
      if :ets.whereis(:prismatic_dd_intake_cases) != :undefined do
        :ets.delete(:prismatic_dd_intake_cases)
      end

      # get/1 should initialize the table
      {:error, :not_found} = IntakeCase.get("test-id")

      # Verify table was created
      assert :ets.whereis(:prismatic_dd_intake_cases) != :undefined
    end
  end

  describe "list/0" do
    test "returns empty list when no cases exist" do
      assert IntakeCase.list() == []
    end

    test "returns all cases in most recent first order" do
      # Create cases with 1.1s delay to ensure different second-precision timestamps
      {:ok, case1} = IntakeCase.create(%{"deal_name" => "Deal 1"})
      Process.sleep(1100)
      {:ok, case2} = IntakeCase.create(%{"deal_name" => "Deal 2"})
      Process.sleep(1100)
      {:ok, case3} = IntakeCase.create(%{"deal_name" => "Deal 3"})

      cases = IntakeCase.list()

      assert length(cases) == 3
      # Most recent first
      assert Enum.at(cases, 0).id == case3.id
      assert Enum.at(cases, 1).id == case2.id
      assert Enum.at(cases, 2).id == case1.id
    end

    test "initializes ETS table if not exists" do
      # Delete table
      if :ets.whereis(:prismatic_dd_intake_cases) != :undefined do
        :ets.delete(:prismatic_dd_intake_cases)
      end

      # list/0 should initialize the table
      cases = IntakeCase.list()
      assert cases == []

      # Verify table was created
      assert :ets.whereis(:prismatic_dd_intake_cases) != :undefined
    end

    test "handles large number of cases efficiently" do
      # Create multiple cases
      for i <- 1..50 do
        IntakeCase.create(%{"deal_name" => "Deal #{i}"})
      end

      cases = IntakeCase.list()
      assert length(cases) == 50

      # Verify they're all unique
      ids = Enum.map(cases, & &1.id)
      assert length(Enum.uniq(ids)) == 50
    end
  end

  describe "update_status/2" do
    test "updates status from new to triage" do
      {:ok, intake_case} = IntakeCase.create(%{"deal_name" => "Status Test"})

      {:ok, updated_case} = IntakeCase.update_status(intake_case.id, :triage)

      assert updated_case.status == :triage
      assert updated_case.id == intake_case.id
      assert updated_case.intake == intake_case.intake
      assert DateTime.compare(updated_case.updated_at, intake_case.created_at) in [:gt, :eq]
    end

    test "updates status to active" do
      {:ok, intake_case} = IntakeCase.create(%{"deal_name" => "Active Test"})

      {:ok, updated_case} = IntakeCase.update_status(intake_case.id, :active)

      assert updated_case.status == :active
    end

    test "updates status to closed" do
      {:ok, intake_case} = IntakeCase.create(%{"deal_name" => "Closed Test"})

      {:ok, updated_case} = IntakeCase.update_status(intake_case.id, :closed)

      assert updated_case.status == :closed
    end

    test "returns error for non-existent case" do
      assert {:error, :not_found} = IntakeCase.update_status("non-existent", :active)
    end

    test "persists status change in ETS" do
      {:ok, intake_case} = IntakeCase.create(%{"deal_name" => "Persist Test"})

      {:ok, _updated_case} = IntakeCase.update_status(intake_case.id, :active)

      # Verify change was persisted
      {:ok, retrieved_case} = IntakeCase.get(intake_case.id)
      assert retrieved_case.status == :active
    end

    test "updates updated_at timestamp" do
      {:ok, intake_case} = IntakeCase.create(%{"deal_name" => "Timestamp Test"})
      original_updated_at = intake_case.updated_at

      # Small delay to ensure different timestamp
      Process.sleep(1100)

      {:ok, updated_case} = IntakeCase.update_status(intake_case.id, :triage)

      assert DateTime.compare(updated_case.updated_at, original_updated_at) == :gt
    end

    test "truncates updated_at to second precision" do
      {:ok, intake_case} = IntakeCase.create(%{"deal_name" => "Precision Test"})

      {:ok, updated_case} = IntakeCase.update_status(intake_case.id, :active)

      assert updated_case.updated_at.microsecond == {0, 0}
    end
  end

  describe "edge cases and robustness" do
    test "handles concurrent access to ETS table" do
      # Ensure table exists before spawning concurrent tasks
      IntakeCase.init()

      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            IntakeCase.create(%{"deal_name" => "Concurrent #{i}"})
          end)
        end

      results = Task.await_many(tasks, 5000)

      assert length(results) == 20
      assert Enum.all?(results, fn {status, _} -> status == :ok end)

      ids = Enum.map(results, fn {:ok, intake_case} -> intake_case.id end)
      assert length(Enum.uniq(ids)) == 20
    end

    test "handles very large intake params" do
      large_params = %{
        "deal_name" => "Large Deal",
        "large_field" => String.duplicate("x", 10_000),
        "large_list" => Enum.to_list(1..1000)
      }

      {:ok, intake_case} = IntakeCase.create(large_params)

      {:ok, retrieved} = IntakeCase.get(intake_case.id)
      assert retrieved.intake == large_params
    end

    test "status validation in update_status" do
      {:ok, intake_case} = IntakeCase.create(%{"deal_name" => "Validation Test"})

      assert {:ok, _} = IntakeCase.update_status(intake_case.id, :new)
      assert {:ok, _} = IntakeCase.update_status(intake_case.id, :triage)
      assert {:ok, _} = IntakeCase.update_status(intake_case.id, :active)
      assert {:ok, _} = IntakeCase.update_status(intake_case.id, :closed)
    end

    test "handles ETS table deletion and recreation" do
      {:ok, case1} = IntakeCase.create(%{"deal_name" => "Before Delete"})

      # Delete ETS table
      :ets.delete(:prismatic_dd_intake_cases)

      # Should create new table and work
      {:ok, case2} = IntakeCase.create(%{"deal_name" => "After Delete"})

      # Old case should not exist
      assert {:error, :not_found} = IntakeCase.get(case1.id)

      # New case should exist
      assert {:ok, _} = IntakeCase.get(case2.id)
    end
  end
end
