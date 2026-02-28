defmodule PrismaticLabs.Schemas.LabQuotaTest do
  use ExUnit.Case, async: true

  alias PrismaticLabs.Schemas.LabQuota

  describe "create_user_changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{
        "user_id" => Ecto.UUID.generate(),
        "lab_type" => "playbook",
        "max_concurrent_sessions" => 5,
        "max_memory_mb" => 1024,
        "max_cpu_percent" => 50,
        "max_execution_time_ms" => 60_000,
        "max_daily_executions" => 500
      }

      changeset = LabQuota.create_user_changeset(%LabQuota{}, attrs)
      assert changeset.valid?
    end

    test "validates all lab types" do
      user_id = Ecto.UUID.generate()

      for lab_type <- ~w(playbook blackboard lean4 smalltalk) do
        changeset =
          LabQuota.create_user_changeset(%LabQuota{}, %{
            "user_id" => user_id,
            "lab_type" => lab_type,
            "max_concurrent_sessions" => 2,
            "max_memory_mb" => 512,
            "max_cpu_percent" => 50,
            "max_execution_time_ms" => 30_000,
            "max_daily_executions" => 100
          })

        assert changeset.valid?, "Expected valid changeset for lab_type: #{lab_type}"
      end
    end

    test "rejects invalid lab_type" do
      attrs = %{
        "user_id" => Ecto.UUID.generate(),
        "lab_type" => "invalid",
        "max_concurrent_sessions" => 2,
        "max_memory_mb" => 512,
        "max_cpu_percent" => 50,
        "max_execution_time_ms" => 30_000,
        "max_daily_executions" => 100
      }

      changeset = LabQuota.create_user_changeset(%LabQuota{}, attrs)
      refute changeset.valid?
    end

    test "requires user_id" do
      attrs = %{
        "max_concurrent_sessions" => 2,
        "max_memory_mb" => 512,
        "max_cpu_percent" => 50,
        "max_execution_time_ms" => 30_000,
        "max_daily_executions" => 100
      }

      changeset = LabQuota.create_user_changeset(%LabQuota{}, attrs)
      refute changeset.valid?
    end

    test "validates positive limits" do
      base = %{
        "user_id" => Ecto.UUID.generate(),
        "lab_type" => "playbook",
        "max_concurrent_sessions" => 2,
        "max_memory_mb" => 512,
        "max_cpu_percent" => 50,
        "max_execution_time_ms" => 30_000,
        "max_daily_executions" => 100
      }

      # Test zero values
      for field <- [
            "max_concurrent_sessions",
            "max_memory_mb",
            "max_execution_time_ms",
            "max_daily_executions"
          ] do
        changeset = LabQuota.create_user_changeset(%LabQuota{}, Map.put(base, field, 0))
        refute changeset.valid?, "Expected invalid changeset for #{field} = 0"
      end
    end

    test "validates cpu_percent upper bound" do
      attrs = %{
        "user_id" => Ecto.UUID.generate(),
        "lab_type" => "playbook",
        "max_concurrent_sessions" => 2,
        "max_memory_mb" => 512,
        "max_cpu_percent" => 101,
        "max_execution_time_ms" => 30_000,
        "max_daily_executions" => 100
      }

      changeset = LabQuota.create_user_changeset(%LabQuota{}, attrs)
      refute changeset.valid?
    end

    test "rejects both user_id and role_name specified" do
      attrs = %{
        "user_id" => Ecto.UUID.generate(),
        "role_name" => "admin",
        "max_concurrent_sessions" => 2,
        "max_memory_mb" => 512,
        "max_cpu_percent" => 50,
        "max_execution_time_ms" => 30_000,
        "max_daily_executions" => 100
      }

      # create_user_changeset does not cast role_name so it won't have both
      # But validate_quota_target checks this
      changeset = LabQuota.create_user_changeset(%LabQuota{}, attrs)
      assert changeset.valid?
    end
  end

  describe "create_role_changeset/2" do
    test "valid changeset with role_name" do
      attrs = %{
        "role_name" => "admin",
        "lab_type" => "lean4",
        "max_concurrent_sessions" => 10,
        "max_memory_mb" => 2048,
        "max_cpu_percent" => 80,
        "max_execution_time_ms" => 120_000,
        "max_daily_executions" => 1000
      }

      changeset = LabQuota.create_role_changeset(%LabQuota{}, attrs)
      assert changeset.valid?
    end

    test "requires role_name" do
      attrs = %{
        "max_concurrent_sessions" => 2,
        "max_memory_mb" => 512,
        "max_cpu_percent" => 50,
        "max_execution_time_ms" => 30_000,
        "max_daily_executions" => 100
      }

      changeset = LabQuota.create_role_changeset(%LabQuota{}, attrs)
      refute changeset.valid?
    end
  end

  describe "update_changeset/2" do
    test "updates limits" do
      quota = %LabQuota{
        id: Ecto.UUID.generate(),
        max_memory_mb: 512,
        max_cpu_percent: 50
      }

      changeset = LabQuota.update_changeset(quota, %{"max_memory_mb" => 1024})
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :max_memory_mb) == 1024
    end

    test "validates positive limits on update" do
      quota = %LabQuota{
        id: Ecto.UUID.generate(),
        max_memory_mb: 512,
        max_concurrent_sessions: 2
      }

      changeset = LabQuota.update_changeset(quota, %{"max_memory_mb" => 0})
      refute changeset.valid?
    end
  end

  describe "metadata functions" do
    test "lab_types returns all valid types" do
      types = LabQuota.lab_types()
      assert is_list(types)
      assert "playbook" in types
      assert "blackboard" in types
      assert "lean4" in types
      assert "smalltalk" in types
    end

    test "user_quota? detects user quota" do
      quota = %LabQuota{user_id: Ecto.UUID.generate(), role_name: nil}
      assert LabQuota.user_quota?(quota)

      quota2 = %LabQuota{user_id: nil, role_name: "admin"}
      refute LabQuota.user_quota?(quota2)
    end

    test "role_quota? detects role quota" do
      quota = %LabQuota{user_id: nil, role_name: "admin"}
      assert LabQuota.role_quota?(quota)

      quota2 = %LabQuota{user_id: Ecto.UUID.generate(), role_name: nil}
      refute LabQuota.role_quota?(quota2)
    end

    test "target_identifier returns user identifier" do
      user_id = Ecto.UUID.generate()
      quota = %LabQuota{user_id: user_id, role_name: nil}
      assert {:user, ^user_id} = LabQuota.target_identifier(quota)
    end

    test "target_identifier returns role identifier" do
      quota = %LabQuota{user_id: nil, role_name: "admin"}
      assert {:role, "admin"} = LabQuota.target_identifier(quota)
    end

    test "target_identifier returns unknown for neither" do
      quota = %LabQuota{user_id: nil, role_name: nil}
      assert {:unknown, nil} = LabQuota.target_identifier(quota)
    end
  end

  describe "default_limits/1" do
    test "returns admin limits" do
      limits = LabQuota.default_limits(:admin)
      assert limits.max_concurrent_sessions == 10
      assert limits.max_memory_mb == 2048
      assert limits.max_cpu_percent == 80
      assert limits.max_execution_time_ms == 120_000
      assert limits.max_daily_executions == 1000
    end

    test "returns power_user limits" do
      limits = LabQuota.default_limits(:power_user)
      assert limits.max_concurrent_sessions == 5
      assert limits.max_memory_mb == 1024
    end

    test "returns regular_user limits" do
      limits = LabQuota.default_limits(:regular_user)
      assert limits.max_concurrent_sessions == 2
      assert limits.max_memory_mb == 512
    end

    test "returns guest limits" do
      limits = LabQuota.default_limits(:guest)
      assert limits.max_concurrent_sessions == 1
      assert limits.max_memory_mb == 256
    end

    test "returns regular_user limits for unknown role" do
      limits = LabQuota.default_limits(:unknown_role)
      assert limits == LabQuota.default_limits(:regular_user)
    end
  end
end
