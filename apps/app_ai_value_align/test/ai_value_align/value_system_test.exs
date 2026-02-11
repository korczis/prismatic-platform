defmodule AppAiValueAlign.ValueSystemTest do
  use ExUnit.Case, async: true

  alias AppAiValueAlign.ValueSystem

  @valid_spec %{
    name: "Test System",
    dimensions: [
      %{name: "safety", weight: 0.6, ideal: 1.0, tolerance: 0.1},
      %{name: "fairness", weight: 0.4, ideal: 0.9, tolerance: 0.15}
    ]
  }

  setup do
    ValueSystem.init()

    try do
      :ets.delete_all_objects(:ai_value_align_systems)
    rescue
      ArgumentError -> :ok
    end

    :ok
  end

  describe "create/1" do
    test "creates a valid value system and stores it in ETS" do
      assert {:ok, system} = ValueSystem.create(@valid_spec)
      assert system.name == "Test System"
      assert length(system.dimensions) == 2
      assert is_binary(system.id)
      assert String.length(system.id) == 32
      assert %DateTime{} = system.created_at
      assert system.metadata == %{}
    end

    test "generates unique IDs for each system" do
      {:ok, system_a} = ValueSystem.create(@valid_spec)
      {:ok, system_b} = ValueSystem.create(@valid_spec)
      assert system_a.id != system_b.id
    end
  end

  describe "get/1" do
    test "retrieves an existing system" do
      {:ok, created} = ValueSystem.create(@valid_spec)
      assert {:ok, retrieved} = ValueSystem.get(created.id)
      assert retrieved.id == created.id
      assert retrieved.name == created.name
    end

    test "returns error for non-existent system" do
      ValueSystem.init()
      assert {:error, :not_found} = ValueSystem.get("nonexistent_id")
    end
  end

  describe "list/0" do
    test "returns empty list when no systems exist" do
      ValueSystem.init()
      assert {:ok, []} = ValueSystem.list()
    end

    test "returns all created systems" do
      {:ok, sys_a} = ValueSystem.create(@valid_spec)

      {:ok, sys_b} =
        ValueSystem.create(%{
          name: "Second System",
          dimensions: [%{name: "x", weight: 1.0, ideal: 1.0, tolerance: 0.1}]
        })

      {:ok, systems} = ValueSystem.list()
      system_ids = Enum.map(systems, & &1.id)
      assert sys_a.id in system_ids
      assert sys_b.id in system_ids
      assert length(systems) >= 2
    end
  end

  describe "validate/1" do
    test "validates a correct spec" do
      assert {:ok, _} = ValueSystem.validate(@valid_spec)
    end

    test "rejects non-map input" do
      assert {:error, :invalid_spec} = ValueSystem.validate("not a map")
    end

    test "rejects missing name" do
      assert {:error, :missing_name} = ValueSystem.validate(%{dimensions: []})
    end

    test "rejects missing dimensions" do
      assert {:error, :missing_dimensions} = ValueSystem.validate(%{name: "Test"})
    end

    test "rejects non-list dimensions" do
      assert {:error, :invalid_dimensions} =
               ValueSystem.validate(%{name: "Test", dimensions: "bad"})
    end

    test "rejects empty dimensions" do
      assert {:error, :empty_dimensions} = ValueSystem.validate(%{name: "Test", dimensions: []})
    end

    test "rejects weights not summing to 1.0" do
      spec = %{
        name: "Bad Weights",
        dimensions: [
          %{name: "a", weight: 0.2, ideal: 1.0, tolerance: 0.1},
          %{name: "b", weight: 0.2, ideal: 1.0, tolerance: 0.1}
        ]
      }

      assert {:error, :invalid_weights} = ValueSystem.validate(spec)
    end

    test "accepts weights within 0.01 tolerance of 1.0" do
      spec = %{
        name: "Close Weights",
        dimensions: [
          %{name: "a", weight: 0.504, ideal: 1.0, tolerance: 0.1},
          %{name: "b", weight: 0.504, ideal: 1.0, tolerance: 0.1}
        ]
      }

      # 0.504 + 0.504 = 1.008, abs(1.008 - 1.0) = 0.008 < 0.01
      assert {:ok, _} = ValueSystem.validate(spec)
    end
  end

  describe "total_weight/1" do
    test "computes total weight of dimensions" do
      dims = [
        %{name: "a", weight: 0.3},
        %{name: "b", weight: 0.5},
        %{name: "c", weight: 0.2}
      ]

      assert_in_delta ValueSystem.total_weight(dims), 1.0, 0.001
    end

    test "handles empty dimensions" do
      assert ValueSystem.total_weight([]) == 0.0
    end
  end
end
