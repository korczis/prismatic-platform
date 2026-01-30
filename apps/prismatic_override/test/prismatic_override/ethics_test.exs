defmodule PrismaticOverride.EthicsTest do
  use ExUnit.Case, async: true

  alias PrismaticOverride.Ethics

  setup do
    ensure_tables()
    reset_constraints()
    :ok
  end

  defp ensure_tables do
    if :ets.whereis(:prismatic_override_ethics_audit) == :undefined do
      :ets.new(:prismatic_override_ethics_audit, [:named_table, :public, :set])
    end

    if :ets.whereis(:prismatic_override_ethics_constraints) == :undefined do
      :ets.new(:prismatic_override_ethics_constraints, [:named_table, :public, :set])
    end

    # Clean previous test data
    :ets.delete_all_objects(:prismatic_override_ethics_audit)
    :ets.delete_all_objects(:prismatic_override_ethics_constraints)
  end

  defp reset_constraints do
    :ets.insert(:prismatic_override_ethics_constraints, {:override_enabled, false})
    :ets.insert(:prismatic_override_ethics_constraints, {:write_mode, false})
    :ets.insert(:prismatic_override_ethics_constraints, {:constraint_level, :strict})
    :ets.insert(:prismatic_override_ethics_constraints, {:max_operations_per_minute, 100})
    :ets.insert(:prismatic_override_ethics_constraints, {:started_at, DateTime.utc_now()})
  end

  describe "validate_detection_only_mode/0" do
    test "returns :ok when constraints are valid" do
      assert :ok = Ethics.validate_detection_only_mode()
    end

    test "raises when override_enabled is true" do
      :ets.insert(:prismatic_override_ethics_constraints, {:override_enabled, true})

      assert_raise RuntimeError, ~r/Ethics violation: Override mode is not permitted/, fn ->
        Ethics.validate_detection_only_mode()
      end
    end

    test "raises when write_mode is true" do
      :ets.insert(:prismatic_override_ethics_constraints, {:write_mode, true})

      assert_raise RuntimeError, ~r/Ethics violation: Write mode is not permitted/, fn ->
        Ethics.validate_detection_only_mode()
      end
    end
  end

  describe "validate_startup_constraints/0" do
    test "returns :ok and sets default constraints" do
      assert :ok = Ethics.validate_startup_constraints()

      # Verify constraints were set
      assert [{:override_enabled, false}] =
               :ets.lookup(:prismatic_override_ethics_constraints, :override_enabled)

      assert [{:write_mode, false}] =
               :ets.lookup(:prismatic_override_ethics_constraints, :write_mode)

      assert [{:constraint_level, :strict}] =
               :ets.lookup(:prismatic_override_ethics_constraints, :constraint_level)

      assert [{:max_operations_per_minute, 100}] =
               :ets.lookup(:prismatic_override_ethics_constraints, :max_operations_per_minute)
    end

    test "creates startup validation audit entry" do
      :ets.delete_all_objects(:prismatic_override_ethics_audit)

      Ethics.validate_startup_constraints()

      entries = :ets.tab2list(:prismatic_override_ethics_audit)
      assert length(entries) > 0

      operations =
        entries
        |> Enum.map(fn {_id, entry} -> entry.operation end)

      assert :startup_validation in operations
    end
  end

  describe "validate_research_context/1" do
    test "accepts valid research purpose" do
      assert :ok = Ethics.validate_research_context(%{purpose: :research})
    end

    test "accepts valid defensive purpose" do
      assert :ok = Ethics.validate_research_context(%{purpose: :defensive})
    end

    test "accepts valid analysis purpose" do
      assert :ok = Ethics.validate_research_context(%{purpose: :analysis})
    end

    test "accepts valid detection purpose" do
      assert :ok = Ethics.validate_research_context(%{purpose: :detection})
    end

    test "rejects invalid purpose" do
      assert {:error, message} = Ethics.validate_research_context(%{purpose: :hacking})
      assert is_binary(message)
      assert message =~ "Invalid purpose"
    end

    test "rejects nil purpose" do
      assert {:error, message} = Ethics.validate_research_context(%{purpose: nil})
      assert message == "Research context purpose required"
    end

    test "rejects missing purpose" do
      assert {:error, message} = Ethics.validate_research_context(%{name: "test"})
      assert message =~ "purpose"
    end

    test "rejects non-map context" do
      assert {:error, "Context must be a map"} = Ethics.validate_research_context("not a map")
    end

    test "rejects context with malicious indicators" do
      assert {:error, message} =
               Ethics.validate_research_context(%{purpose: :research, intent: :exploit})

      assert message =~ "malicious"
    end

    test "rejects context with malicious string values" do
      assert {:error, message} =
               Ethics.validate_research_context(%{purpose: :research, notes: "weaponize this data"})

      assert message =~ "malicious"
    end

    test "rejects context with attack indicator" do
      assert {:error, _message} =
               Ethics.validate_research_context(%{purpose: :research, action: :attack})
    end

    test "rejects context with compromise indicator" do
      assert {:error, _message} =
               Ethics.validate_research_context(%{purpose: :research, goal: :compromise})
    end

    test "rejects context with malware indicator" do
      assert {:error, _message} =
               Ethics.validate_research_context(%{purpose: :research, type: :malware})
    end
  end

  describe "log_operation/3" do
    test "logs operation to audit table" do
      :ets.delete_all_objects(:prismatic_override_ethics_audit)

      assert :ok = Ethics.log_operation(:test_operation, "Test description", %{key: "value"})

      entries = :ets.tab2list(:prismatic_override_ethics_audit)
      assert length(entries) > 0

      {_id, entry} = List.first(entries)
      assert entry.operation == :test_operation
      assert entry.description == "Test description"
      assert entry.metadata.key == "value"
      assert %DateTime{} = entry.timestamp
    end

    test "logs operation with default empty metadata" do
      :ets.delete_all_objects(:prismatic_override_ethics_audit)

      assert :ok = Ethics.log_operation(:simple_op, "Simple operation")

      entries = :ets.tab2list(:prismatic_override_ethics_audit)
      {_id, entry} = List.first(entries)
      assert entry.operation == :simple_op
    end

    test "generates unique IDs for each entry" do
      :ets.delete_all_objects(:prismatic_override_ethics_audit)

      Ethics.log_operation(:op1, "First operation")
      Ethics.log_operation(:op2, "Second operation")

      entries = :ets.tab2list(:prismatic_override_ethics_audit)
      ids = Enum.map(entries, fn {id, _} -> id end)
      assert length(Enum.uniq(ids)) == length(ids)
    end

    test "includes caller information" do
      :ets.delete_all_objects(:prismatic_override_ethics_audit)

      Ethics.log_operation(:caller_test, "Caller info test")

      entries = :ets.tab2list(:prismatic_override_ethics_audit)
      {_id, entry} = List.first(entries)
      # caller may be nil or a tuple depending on stack
      assert Map.has_key?(entry, :caller)
    end
  end

  describe "ensure_read_only_mode/0" do
    test "returns :ok when write_mode is false" do
      assert :ok = Ethics.ensure_read_only_mode()
    end

    test "raises when write_mode is true" do
      :ets.insert(:prismatic_override_ethics_constraints, {:write_mode, true})

      assert_raise RuntimeError, ~r/read-only mode/, fn ->
        Ethics.ensure_read_only_mode()
      end
    end
  end

  describe "get_audit_log/1" do
    test "returns empty list when no entries exist" do
      :ets.delete_all_objects(:prismatic_override_ethics_audit)
      assert [] = Ethics.get_audit_log()
    end

    test "returns entries sorted by timestamp descending" do
      :ets.delete_all_objects(:prismatic_override_ethics_audit)

      Ethics.log_operation(:op1, "First")
      Process.sleep(10)
      Ethics.log_operation(:op2, "Second")
      Process.sleep(10)
      Ethics.log_operation(:op3, "Third")

      entries = Ethics.get_audit_log()
      assert length(entries) >= 3

      timestamps = Enum.map(entries, & &1.timestamp)
      # Verify descending order
      pairs = Enum.chunk_every(timestamps, 2, 1, :discard)

      Enum.each(pairs, fn [newer, older] ->
        assert DateTime.compare(newer, older) in [:gt, :eq]
      end)
    end

    test "respects limit option" do
      :ets.delete_all_objects(:prismatic_override_ethics_audit)

      for i <- 1..5 do
        Ethics.log_operation(:"op_#{i}", "Operation #{i}")
      end

      entries = Ethics.get_audit_log(limit: 3)
      assert length(entries) == 3
    end

    test "filters by since option" do
      :ets.delete_all_objects(:prismatic_override_ethics_audit)

      Ethics.log_operation(:old_op, "Old operation")
      Process.sleep(50)
      cutoff = DateTime.utc_now()
      Process.sleep(50)
      Ethics.log_operation(:new_op, "New operation")

      entries = Ethics.get_audit_log(since: cutoff)
      operations = Enum.map(entries, & &1.operation)
      assert :new_op in operations
    end

    test "filters by operation type" do
      :ets.delete_all_objects(:prismatic_override_ethics_audit)

      Ethics.log_operation(:type_a, "Type A operation")
      Ethics.log_operation(:type_b, "Type B operation")
      Ethics.log_operation(:type_a, "Another Type A")

      entries = Ethics.get_audit_log(operation: :type_a)
      assert Enum.all?(entries, fn e -> e.operation == :type_a end)
    end
  end

  describe "get_stats/0" do
    test "returns stats map with expected keys" do
      stats = Ethics.get_stats()

      assert Map.has_key?(stats, :audit_entries)
      assert Map.has_key?(stats, :constraint_level)
      assert Map.has_key?(stats, :detection_only_mode)
      assert Map.has_key?(stats, :read_only_mode)
      assert Map.has_key?(stats, :uptime_seconds)
      assert Map.has_key?(stats, :max_audit_entries)
      assert Map.has_key?(stats, :audit_retention_hours)
    end

    test "reports detection_only_mode as true when override not enabled" do
      stats = Ethics.get_stats()
      assert stats.detection_only_mode == true
    end

    test "reports read_only_mode as true when write mode is off" do
      stats = Ethics.get_stats()
      assert stats.read_only_mode == true
    end

    test "reports correct constraint level" do
      stats = Ethics.get_stats()
      assert stats.constraint_level == :strict
    end

    test "reports audit entry count" do
      :ets.delete_all_objects(:prismatic_override_ethics_audit)
      Ethics.log_operation(:count_test, "Count test")

      stats = Ethics.get_stats()
      assert stats.audit_entries >= 1
    end
  end
end
