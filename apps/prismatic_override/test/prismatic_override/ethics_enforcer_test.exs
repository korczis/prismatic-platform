defmodule PrismaticOverride.EthicsEnforcerTest do
  use ExUnit.Case, async: true

  alias PrismaticOverride.EthicsEnforcer

  setup do
    ensure_tables()
    reset_tables()
    :ok
  end

  defp ensure_tables do
    if :ets.whereis(:prismatic_override_ethics_violations) == :undefined do
      :ets.new(:prismatic_override_ethics_violations, [:named_table, :public, :set])
    end

    if :ets.whereis(:prismatic_override_ethics_audit) == :undefined do
      :ets.new(:prismatic_override_ethics_audit, [:named_table, :public, :set])
    end

    if :ets.whereis(:prismatic_override_ethics_constraints) == :undefined do
      :ets.new(:prismatic_override_ethics_constraints, [:named_table, :public, :set])
    end

    :ets.insert(:prismatic_override_ethics_constraints, {:override_enabled, false})
    :ets.insert(:prismatic_override_ethics_constraints, {:write_mode, false})
    :ets.insert(:prismatic_override_ethics_constraints, {:constraint_level, :strict})
    :ets.insert(:prismatic_override_ethics_constraints, {:max_operations_per_minute, 100})
    :ets.insert(:prismatic_override_ethics_constraints, {:started_at, DateTime.utc_now()})
  end

  defp reset_tables do
    :ets.delete_all_objects(:prismatic_override_ethics_violations)
  end

  describe "get_violations/1" do
    test "returns empty list when no violations exist" do
      assert [] = EthicsEnforcer.get_violations()
    end

    test "returns violations sorted by detected_at descending" do
      now = DateTime.utc_now()

      violations = [
        %{type: :old_violation, severity: :warning, detected_at: DateTime.add(now, -60, :second),
          description: "Old violation", remediation: nil},
        %{type: :new_violation, severity: :error, detected_at: now,
          description: "New violation", remediation: nil}
      ]

      Enum.each(violations, fn v ->
        :ets.insert(:prismatic_override_ethics_violations, {System.unique_integer([:positive]), v})
      end)

      result = EthicsEnforcer.get_violations()
      assert length(result) == 2
      assert List.first(result).type == :new_violation
    end

    test "respects limit option" do
      now = DateTime.utc_now()

      for i <- 1..10 do
        violation = %{
          type: :"violation_#{i}",
          severity: :warning,
          detected_at: DateTime.add(now, -i, :second),
          description: "Violation #{i}",
          remediation: nil
        }

        :ets.insert(:prismatic_override_ethics_violations, {System.unique_integer([:positive]), violation})
      end

      result = EthicsEnforcer.get_violations(limit: 3)
      assert length(result) == 3
    end

    test "filters by since option" do
      now = DateTime.utc_now()

      old = %{type: :old, severity: :warning, detected_at: DateTime.add(now, -3600, :second),
        description: "Old", remediation: nil}
      new = %{type: :new, severity: :error, detected_at: now,
        description: "New", remediation: nil}

      :ets.insert(:prismatic_override_ethics_violations, {1, old})
      :ets.insert(:prismatic_override_ethics_violations, {2, new})

      cutoff = DateTime.add(now, -60, :second)
      result = EthicsEnforcer.get_violations(since: cutoff)

      types = Enum.map(result, & &1.type)
      assert :new in types
      refute :old in types
    end
  end

  describe "reset_violations/0" do
    test "clears all violations" do
      violation = %{
        type: :test,
        severity: :warning,
        detected_at: DateTime.utc_now(),
        description: "Test",
        remediation: nil
      }

      :ets.insert(:prismatic_override_ethics_violations, {1, violation})
      assert :ets.info(:prismatic_override_ethics_violations, :size) > 0

      assert :ok = EthicsEnforcer.reset_violations()
      assert :ets.info(:prismatic_override_ethics_violations, :size) == 0
    end
  end

  describe "stats/0" do
    test "returns stats map with expected keys" do
      stats = EthicsEnforcer.stats()

      assert Map.has_key?(stats, :total_violations)
      assert Map.has_key?(stats, :check_interval_ms)
      assert Map.has_key?(stats, :default_level)
    end

    test "reports correct violation count" do
      reset_tables()

      violation = %{
        type: :stat_test,
        severity: :warning,
        detected_at: DateTime.utc_now(),
        description: "Stats test",
        remediation: nil
      }

      :ets.insert(:prismatic_override_ethics_violations, {1, violation})

      stats = EthicsEnforcer.stats()
      assert stats.total_violations == 1
    end

    test "reports configuration values" do
      stats = EthicsEnforcer.stats()
      assert stats.check_interval_ms == 15_000
      assert stats.default_level == :strict
    end
  end

  describe "violation structure" do
    test "violations have required fields" do
      violation = %{
        type: :test_type,
        severity: :warning,
        detected_at: DateTime.utc_now(),
        description: "Test violation description",
        remediation: :restart_ethics
      }

      :ets.insert(:prismatic_override_ethics_violations, {1, violation})

      [result] = EthicsEnforcer.get_violations()

      assert result.type == :test_type
      assert result.severity == :warning
      assert %DateTime{} = result.detected_at
      assert is_binary(result.description)
      assert result.remediation == :restart_ethics
    end

    test "severity levels are valid atoms" do
      valid_severities = [:warning, :error, :critical]

      Enum.each(valid_severities, fn severity ->
        violation = %{
          type: :"#{severity}_test",
          severity: severity,
          detected_at: DateTime.utc_now(),
          description: "#{severity} test",
          remediation: nil
        }

        id = System.unique_integer([:positive])
        :ets.insert(:prismatic_override_ethics_violations, {id, violation})
      end)

      results = EthicsEnforcer.get_violations()
      severities = Enum.map(results, & &1.severity)

      Enum.each(valid_severities, fn s ->
        assert s in severities
      end)
    end
  end
end
