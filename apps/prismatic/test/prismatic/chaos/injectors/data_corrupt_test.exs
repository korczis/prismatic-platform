defmodule Prismatic.Chaos.Injectors.DataCorruptTest do
  @moduledoc """
  Comprehensive tests for DataCorrupt chaos injector.

  Tests Blackboard frame mutations with snapshot/rollback capabilities,
  various corruption strategies, and data integrity verification.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Chaos.Injectors.DataCorrupt
  alias Prismatic.Blackboard

  @moduletag :chaos
  @moduletag :integration

  setup do
    # Start test blackboard
    {:ok, blackboard} = Blackboard.start_link()

    # Seed test data
    test_frame = %{
      id: "test-frame-001",
      type: :investigation,
      data: %{
        company_name: "Test Corp",
        founded_year: 2020,
        employees: 150,
        revenue_usd: 5_000_000,
        metadata: %{
          verified: true,
          source: "official_registry",
          timestamp: ~U[2024-01-01 00:00:00Z]
        }
      },
      version: 1
    }

    Blackboard.store(blackboard, test_frame)

    on_exit(fn ->
      if Process.alive?(blackboard), do: GenServer.stop(blackboard)
    end)

    {:ok, %{blackboard: blackboard, test_frame: test_frame}}
  end

  describe "inject/2" do
    test "field_mutation corrupts specific fields", %{blackboard: blackboard, test_frame: frame} do
      # Arrange
      request = %{
        frame_id: frame.id,
        severity: :low,
        strategy: :field_mutation,
        fields: [:company_name]
      }

      # Act
      {:ok, result} = DataCorrupt.inject(request, blackboard: blackboard)

      # Assert
      assert result.success
      assert result.strategy == :field_mutation
      assert result.fields_mutated == [:company_name]

      # Verify frame was corrupted
      corrupted = Blackboard.get(blackboard, frame.id)
      refute corrupted.data.company_name == frame.data.company_name
      # Other fields unchanged
      assert corrupted.data.founded_year == frame.data.founded_year
    end

    test "type_corruption changes field types", %{blackboard: blackboard, test_frame: frame} do
      # Arrange
      request = %{
        frame_id: frame.id,
        severity: :medium,
        strategy: :type_corruption,
        fields: [:founded_year, :employees]
      }

      # Act
      {:ok, result} = DataCorrupt.inject(request, blackboard: blackboard)

      # Assert
      assert result.success
      corrupted = Blackboard.get(blackboard, frame.id)

      # Founded year might become string "2020" instead of integer 2020
      assert is_binary(corrupted.data.founded_year) or is_nil(corrupted.data.founded_year)

      # Employees might become string "150" instead of integer 150
      assert is_binary(corrupted.data.employees) or is_nil(corrupted.data.employees)
    end

    test "structure_damage corrupts nested structures", %{
      blackboard: blackboard,
      test_frame: frame
    } do
      # Arrange
      request = %{
        frame_id: frame.id,
        severity: :high,
        strategy: :structure_damage
      }

      # Act
      {:ok, result} = DataCorrupt.inject(request, blackboard: blackboard)

      # Assert
      assert result.success
      corrupted = Blackboard.get(blackboard, frame.id)

      # Nested metadata structure should be damaged
      # Could be converted to list, flattened, or keys removed
      assert corrupted.data.metadata != frame.data.metadata
    end

    test "reference_break corrupts ID references", %{blackboard: blackboard} do
      # Arrange
      parent_frame = %{
        id: "parent-001",
        type: :company,
        data: %{name: "Parent Corp"}
      }

      child_frame = %{
        id: "child-001",
        type: :subsidiary,
        data: %{name: "Child Corp", parent_id: "parent-001"}
      }

      Blackboard.store(blackboard, parent_frame)
      Blackboard.store(blackboard, child_frame)

      request = %{
        frame_id: "child-001",
        severity: :medium,
        strategy: :reference_break
      }

      # Act
      {:ok, result} = DataCorrupt.inject(request, blackboard: blackboard)

      # Assert
      assert result.success
      corrupted = Blackboard.get(blackboard, "child-001")

      # Parent ID reference should be corrupted
      assert corrupted.data.parent_id != "parent-001"
      # Could be nil, invalid UUID, or wrong ID
      assert is_nil(corrupted.data.parent_id) or is_binary(corrupted.data.parent_id)
    end

    test "encoding_corruption damages string encoding", %{
      blackboard: blackboard,
      test_frame: frame
    } do
      # Arrange
      request = %{
        frame_id: frame.id,
        severity: :low,
        strategy: :encoding_corruption,
        fields: [:company_name]
      }

      # Act
      {:ok, result} = DataCorrupt.inject(request, blackboard: blackboard)

      # Assert
      assert result.success
      corrupted = Blackboard.get(blackboard, frame.id)

      # Encoding should be corrupted (mojibake, truncation, etc.)
      assert corrupted.data.company_name != frame.data.company_name
      # Still a string but corrupted
      assert is_binary(corrupted.data.company_name)
    end

    test "creates snapshot before corruption", %{blackboard: blackboard, test_frame: frame} do
      # Arrange
      request = %{
        frame_id: frame.id,
        severity: :medium,
        strategy: :field_mutation
      }

      # Act
      {:ok, result} = DataCorrupt.inject(request, blackboard: blackboard)

      # Assert
      assert result.snapshot_id
      snapshot = Blackboard.get(blackboard, result.snapshot_id)
      assert snapshot
      assert snapshot.data == frame.data
      assert snapshot.type == :chaos_snapshot
    end

    test "supports rollback to snapshot", %{blackboard: blackboard, test_frame: frame} do
      # Arrange
      request = %{
        frame_id: frame.id,
        severity: :high,
        strategy: :structure_damage
      }

      # Act - Corrupt
      {:ok, result} = DataCorrupt.inject(request, blackboard: blackboard)
      corrupted = Blackboard.get(blackboard, frame.id)
      assert corrupted.data != frame.data

      # Act - Rollback
      {:ok, _rollback_result} = DataCorrupt.rollback(result.snapshot_id, blackboard: blackboard)

      # Assert
      restored = Blackboard.get(blackboard, frame.id)
      assert restored.data == frame.data
    end

    test "respects severity levels", %{blackboard: blackboard, test_frame: frame} do
      # Low severity - single field
      {:ok, low_result} =
        DataCorrupt.inject(
          %{frame_id: frame.id, severity: :low, strategy: :field_mutation},
          blackboard: blackboard
        )

      assert length(low_result.fields_mutated) == 1

      # Restore
      DataCorrupt.rollback(low_result.snapshot_id, blackboard: blackboard)

      # Medium severity - 2 fields
      {:ok, med_result} =
        DataCorrupt.inject(
          %{frame_id: frame.id, severity: :medium, strategy: :field_mutation},
          blackboard: blackboard
        )

      assert length(med_result.fields_mutated) == 2

      # Restore
      DataCorrupt.rollback(med_result.snapshot_id, blackboard: blackboard)

      # High severity - 3 fields
      {:ok, high_result} =
        DataCorrupt.inject(
          %{frame_id: frame.id, severity: :high, strategy: :field_mutation},
          blackboard: blackboard
        )

      assert length(high_result.fields_mutated) == 3
    end

    test "calculates corruption percentage", %{blackboard: blackboard, test_frame: frame} do
      # Arrange
      request = %{
        frame_id: frame.id,
        severity: :medium,
        strategy: :field_mutation
      }

      # Act
      {:ok, result} = DataCorrupt.inject(request, blackboard: blackboard)

      # Assert
      assert result.corruption_percentage
      assert result.corruption_percentage >= 0.0
      assert result.corruption_percentage <= 100.0
      # Medium severity should corrupt ~20-50% of fields
      assert result.corruption_percentage >= 10.0
      assert result.corruption_percentage <= 60.0
    end

    test "records injection in blackboard", %{blackboard: blackboard, test_frame: frame} do
      # Arrange
      request = %{
        frame_id: frame.id,
        severity: :low,
        strategy: :field_mutation
      }

      # Act
      {:ok, _result} = DataCorrupt.inject(request, blackboard: blackboard)

      # Assert
      frames = Blackboard.query(blackboard, %{type: :chaos_injection})
      assert length(frames) > 0

      injection_frame = hd(frames)
      assert injection_frame.injector == :data_corrupt
      assert injection_frame.strategy == :field_mutation
      assert injection_frame.target_frame == frame.id
    end

    test "handles non-existent frame gracefully", %{blackboard: blackboard} do
      # Arrange
      request = %{
        frame_id: "non-existent-id",
        severity: :low,
        strategy: :field_mutation
      }

      # Act
      result = DataCorrupt.inject(request, blackboard: blackboard)

      # Assert
      assert {:error, :frame_not_found} = result
    end

    test "validates strategy is valid", %{blackboard: blackboard, test_frame: frame} do
      # Arrange
      request = %{
        frame_id: frame.id,
        severity: :low,
        strategy: :invalid_strategy
      }

      # Act
      result = DataCorrupt.inject(request, blackboard: blackboard)

      # Assert
      assert {:error, :invalid_strategy} = result
    end
  end

  describe "complex corruption scenarios" do
    test "corrupts deeply nested structures", %{blackboard: blackboard} do
      # Arrange
      complex_frame = %{
        id: "complex-001",
        type: :nested_data,
        data: %{
          level1: %{
            level2: %{
              level3: %{
                value: "deep_value",
                numbers: [1, 2, 3, 4, 5]
              }
            }
          }
        }
      }

      Blackboard.store(blackboard, complex_frame)

      request = %{
        frame_id: "complex-001",
        severity: :high,
        strategy: :structure_damage
      }

      # Act
      {:ok, result} = DataCorrupt.inject(request, blackboard: blackboard)

      # Assert
      assert result.success
      corrupted = Blackboard.get(blackboard, "complex-001")
      refute corrupted.data == complex_frame.data
    end

    test "handles list corruption", %{blackboard: blackboard} do
      # Arrange
      list_frame = %{
        id: "list-001",
        type: :list_data,
        data: %{
          items: ["item1", "item2", "item3", "item4", "item5"],
          numbers: [10, 20, 30, 40, 50]
        }
      }

      Blackboard.store(blackboard, list_frame)

      request = %{
        frame_id: "list-001",
        severity: :medium,
        strategy: :type_corruption
      }

      # Act
      {:ok, result} = DataCorrupt.inject(request, blackboard: blackboard)

      # Assert
      assert result.success
      corrupted = Blackboard.get(blackboard, "list-001")

      # Lists might be shuffled, truncated, or have wrong types
      refute corrupted.data.items == list_frame.data.items or
               corrupted.data.numbers == list_frame.data.numbers
    end

    test "handles datetime corruption", %{blackboard: blackboard} do
      # Arrange
      time_frame = %{
        id: "time-001",
        type: :temporal_data,
        data: %{
          created_at: ~U[2024-01-01 12:00:00Z],
          updated_at: ~U[2024-01-15 14:30:00Z],
          expires_at: ~U[2024-12-31 23:59:59Z]
        }
      }

      Blackboard.store(blackboard, time_frame)

      request = %{
        frame_id: "time-001",
        severity: :medium,
        strategy: :type_corruption
      }

      # Act
      {:ok, result} = DataCorrupt.inject(request, blackboard: blackboard)

      # Assert
      assert result.success
      corrupted = Blackboard.get(blackboard, "time-001")

      # Timestamps might become strings, nil, or invalid dates
      refute corrupted.data == time_frame.data
    end
  end

  describe "safety checks" do
    test "refuses to corrupt protected frames", %{blackboard: blackboard} do
      # Arrange
      protected_frame = %{
        id: "protected-001",
        type: :system_critical,
        data: %{important: "data"},
        protected: true
      }

      Blackboard.store(blackboard, protected_frame)

      request = %{
        frame_id: "protected-001",
        severity: :high,
        strategy: :structure_damage
      }

      # Act
      result = DataCorrupt.inject(request, blackboard: blackboard)

      # Assert
      assert {:error, :protected_frame} = result

      # Verify frame unchanged
      unchanged = Blackboard.get(blackboard, "protected-001")
      assert unchanged.data == protected_frame.data
    end
  end

  describe "telemetry" do
    test "emits corruption events", %{blackboard: blackboard, test_frame: frame} do
      # Arrange
      test_pid = self()

      :telemetry.attach(
        "test-data-corrupt",
        [:prismatic, :chaos, :data_corrupt, :inject],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      request = %{
        frame_id: frame.id,
        severity: :low,
        strategy: :field_mutation
      }

      # Act
      DataCorrupt.inject(request, blackboard: blackboard)

      # Assert
      assert_receive {:telemetry, _event, measurements, metadata}, 1000
      assert is_integer(measurements.duration)
      assert metadata.strategy == :field_mutation
      assert metadata.corruption_percentage

      :telemetry.detach("test-data-corrupt")
    end
  end
end
