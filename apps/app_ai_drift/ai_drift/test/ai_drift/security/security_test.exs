defmodule AppAiDrift.Security.SecurityTest do
  use ExUnit.Case
  alias AppAiDrift.Security.AccessControl
  alias AppAiDrift.Security.DataRetention

  describe "AccessControl.get_permissions/1" do
    test "returns correct permissions for admin role" do
      permissions = AccessControl.get_permissions(:admin)
      assert permissions == [:read, :write, :delete, :configure]
      assert length(permissions) == 4
    end

    test "returns correct permissions for analyst role" do
      permissions = AccessControl.get_permissions(:analyst)
      assert permissions == [:read, :write]
      assert length(permissions) == 2
    end

    test "returns correct permissions for viewer role" do
      permissions = AccessControl.get_permissions(:viewer)
      assert permissions == [:read]
      assert length(permissions) == 1
    end

    test "returns correct permissions for auditor role" do
      permissions = AccessControl.get_permissions(:auditor)
      assert permissions == [:read, :audit]
      assert length(permissions) == 2
    end

    test "returns empty list for unknown role" do
      assert AccessControl.get_permissions(:unknown) == []
      assert AccessControl.get_permissions(:superuser) == []
      assert AccessControl.get_permissions(nil) == []
      assert AccessControl.get_permissions("admin") == []
    end

    test "handles various invalid input types" do
      assert AccessControl.get_permissions(123) == []
      assert AccessControl.get_permissions(%{}) == []
      assert AccessControl.get_permissions([]) == []
      assert AccessControl.get_permissions(:random_role) == []
    end
  end

  describe "AccessControl.has_permission?/2" do
    test "admin has all permissions" do
      assert AccessControl.has_permission?(:admin, :read) == true
      assert AccessControl.has_permission?(:admin, :write) == true
      assert AccessControl.has_permission?(:admin, :delete) == true
      assert AccessControl.has_permission?(:admin, :configure) == true
    end

    test "admin does not have non-existent permissions" do
      assert AccessControl.has_permission?(:admin, :audit) == false
      assert AccessControl.has_permission?(:admin, :execute) == false
      assert AccessControl.has_permission?(:admin, :random) == false
    end

    test "analyst has read and write permissions only" do
      assert AccessControl.has_permission?(:analyst, :read) == true
      assert AccessControl.has_permission?(:analyst, :write) == true
      assert AccessControl.has_permission?(:analyst, :delete) == false
      assert AccessControl.has_permission?(:analyst, :configure) == false
      assert AccessControl.has_permission?(:analyst, :audit) == false
    end

    test "viewer has only read permission" do
      assert AccessControl.has_permission?(:viewer, :read) == true
      assert AccessControl.has_permission?(:viewer, :write) == false
      assert AccessControl.has_permission?(:viewer, :delete) == false
      assert AccessControl.has_permission?(:viewer, :configure) == false
      assert AccessControl.has_permission?(:viewer, :audit) == false
    end

    test "auditor has read and audit permissions" do
      assert AccessControl.has_permission?(:auditor, :read) == true
      assert AccessControl.has_permission?(:auditor, :audit) == true
      assert AccessControl.has_permission?(:auditor, :write) == false
      assert AccessControl.has_permission?(:auditor, :delete) == false
      assert AccessControl.has_permission?(:auditor, :configure) == false
    end

    test "unknown role has no permissions" do
      assert AccessControl.has_permission?(:unknown, :read) == false
      assert AccessControl.has_permission?(:unknown, :write) == false
      assert AccessControl.has_permission?(:unknown, :delete) == false
      assert AccessControl.has_permission?(:unknown, :configure) == false
      assert AccessControl.has_permission?(:unknown, :audit) == false
    end

    test "handles nil and invalid inputs gracefully" do
      assert AccessControl.has_permission?(nil, :read) == false
      assert AccessControl.has_permission?(:admin, nil) == false
      assert AccessControl.has_permission?(nil, nil) == false
      assert AccessControl.has_permission?("admin", :read) == false
      assert AccessControl.has_permission?(:admin, "read") == false
    end

    test "permission check is case-sensitive for atoms" do
      # These are different atoms, should return false
      assert AccessControl.has_permission?(:admin, :READ) == false
      assert AccessControl.has_permission?(:admin, :Write) == false
    end
  end

  describe "DataRetention.enforce_ttl/2" do
    test "returns correct structure with cutoff date" do
      tenant_id = "tenant_123"
      retention_days = 30

      {:ok, result} = DataRetention.enforce_ttl(tenant_id, retention_days)

      assert is_map(result)
      assert Map.has_key?(result, :deleted)
      assert Map.has_key?(result, :cutoff)
      assert result.deleted == 0
      assert %DateTime{} = result.cutoff
    end

    test "calculates correct cutoff date for various retention periods" do
      now = DateTime.utc_now()

      # Test 30 days retention
      {:ok, %{cutoff: cutoff_30}} = DataRetention.enforce_ttl("tenant_1", 30)
      diff_30 = DateTime.diff(now, cutoff_30, :second)
      # Should be approximately 30 days (with small margin for execution time)
      assert_in_delta(diff_30, 30 * 24 * 60 * 60, 5)

      # Test 7 days retention
      {:ok, %{cutoff: cutoff_7}} = DataRetention.enforce_ttl("tenant_2", 7)
      diff_7 = DateTime.diff(now, cutoff_7, :second)
      assert_in_delta(diff_7, 7 * 24 * 60 * 60, 5)

      # Test 90 days retention
      {:ok, %{cutoff: cutoff_90}} = DataRetention.enforce_ttl("tenant_3", 90)
      diff_90 = DateTime.diff(now, cutoff_90, :second)
      assert_in_delta(diff_90, 90 * 24 * 60 * 60, 5)
    end

    test "handles zero retention days" do
      {:ok, %{cutoff: cutoff}} = DataRetention.enforce_ttl("tenant_zero", 0)
      now = DateTime.utc_now()

      # With 0 retention, cutoff should be approximately now
      diff = DateTime.diff(now, cutoff, :second)
      assert diff >= 0 and diff <= 5
    end

    test "handles single day retention" do
      {:ok, %{cutoff: cutoff}} = DataRetention.enforce_ttl("tenant_one", 1)
      now = DateTime.utc_now()

      diff = DateTime.diff(now, cutoff, :second)
      assert_in_delta(diff, 24 * 60 * 60, 5)
    end

    test "handles large retention periods" do
      {:ok, %{cutoff: cutoff}} = DataRetention.enforce_ttl("tenant_year", 365)
      now = DateTime.utc_now()

      diff = DateTime.diff(now, cutoff, :second)
      assert_in_delta(diff, 365 * 24 * 60 * 60, 10)
    end

    test "consistent cutoff times for same retention period" do
      {:ok, %{cutoff: cutoff1}} = DataRetention.enforce_ttl("tenant_a", 30)
      # Small delay
      Process.sleep(100)
      {:ok, %{cutoff: cutoff2}} = DataRetention.enforce_ttl("tenant_b", 30)

      # Cutoffs should be very close (within 1 second)
      diff = DateTime.diff(cutoff2, cutoff1, :second)
      assert abs(diff) <= 1
    end

    test "different tenant IDs with same retention get similar cutoffs" do
      {:ok, result1} = DataRetention.enforce_ttl("tenant_abc", 14)
      {:ok, result2} = DataRetention.enforce_ttl("tenant_xyz", 14)

      diff = DateTime.diff(result1.cutoff, result2.cutoff, :second)
      assert abs(diff) <= 1
    end

    test "cutoff is always in the past" do
      for days <- [1, 7, 30, 90, 365] do
        {:ok, %{cutoff: cutoff}} = DataRetention.enforce_ttl("tenant_test", days)
        assert DateTime.compare(cutoff, DateTime.utc_now()) == :lt
      end
    end

    test "deleted count is always initialized to zero" do
      for _ <- 1..10 do
        tenant_id = "tenant_#{:rand.uniform(1000)}"
        days = :rand.uniform(100)
        {:ok, %{deleted: deleted}} = DataRetention.enforce_ttl(tenant_id, days)
        assert deleted == 0
      end
    end
  end

  describe "DataRetention.ensure_zero_training/1" do
    test "returns success for any tenant ID" do
      assert DataRetention.ensure_zero_training("tenant_123") == {:ok, :zero_training_enforced}
      assert DataRetention.ensure_zero_training("tenant_abc") == {:ok, :zero_training_enforced}
      assert DataRetention.ensure_zero_training("") == {:ok, :zero_training_enforced}
    end

    test "consistent response for same tenant" do
      tenant_id = "consistent_tenant"
      result1 = DataRetention.ensure_zero_training(tenant_id)
      result2 = DataRetention.ensure_zero_training(tenant_id)

      assert result1 == result2
      assert result1 == {:ok, :zero_training_enforced}
    end

    test "handles various tenant ID formats" do
      assert DataRetention.ensure_zero_training("123") == {:ok, :zero_training_enforced}

      assert DataRetention.ensure_zero_training("tenant-with-dashes") ==
               {:ok, :zero_training_enforced}

      assert DataRetention.ensure_zero_training("tenant_with_underscores") ==
               {:ok, :zero_training_enforced}

      assert DataRetention.ensure_zero_training("UPPERCASE_TENANT") ==
               {:ok, :zero_training_enforced}
    end

    test "multiple calls for different tenants" do
      tenants = ["tenant_1", "tenant_2", "tenant_3", "tenant_4", "tenant_5"]

      results = Enum.map(tenants, &DataRetention.ensure_zero_training/1)

      assert Enum.all?(results, fn result ->
               result == {:ok, :zero_training_enforced}
             end)
    end
  end

  # Property-based tests for permission consistency
  describe "AccessControl permission consistency properties" do
    test "no role has permissions outside the defined set" do
      all_defined_permissions = [:read, :write, :delete, :configure, :audit]
      all_roles = [:admin, :analyst, :viewer, :auditor]

      for role <- all_roles do
        permissions = AccessControl.get_permissions(role)
        assert Enum.all?(permissions, fn perm -> perm in all_defined_permissions end)
      end
    end

    test "permission hierarchy is consistent" do
      # Admin should have all analyst permissions
      analyst_perms = AccessControl.get_permissions(:analyst)
      admin_perms = AccessControl.get_permissions(:admin)
      assert Enum.all?(analyst_perms, fn perm -> perm in admin_perms end)

      # Analyst should have all viewer permissions
      viewer_perms = AccessControl.get_permissions(:viewer)
      assert Enum.all?(viewer_perms, fn perm -> perm in analyst_perms end)
    end

    test "all roles have at least read permission except unknown roles" do
      known_roles = [:admin, :analyst, :viewer, :auditor]

      for role <- known_roles do
        assert AccessControl.has_permission?(role, :read)
      end
    end

    test "permission check is consistent with get_permissions" do
      all_roles = [:admin, :analyst, :viewer, :auditor, :unknown, :random]
      all_permissions = [:read, :write, :delete, :configure, :audit, :execute]

      for role <- all_roles do
        role_permissions = AccessControl.get_permissions(role)

        for permission <- all_permissions do
          has_perm = AccessControl.has_permission?(role, permission)
          in_list = permission in role_permissions

          assert has_perm == in_list,
                 "Inconsistency for role #{role}, permission #{permission}: has_permission? returned #{has_perm}, but in list: #{in_list}"
        end
      end
    end

    test "no duplicate permissions in any role" do
      all_roles = [:admin, :analyst, :viewer, :auditor]

      for role <- all_roles do
        permissions = AccessControl.get_permissions(role)
        assert length(permissions) == length(Enum.uniq(permissions))
      end
    end
  end

  # Property tests for data retention
  describe "DataRetention properties" do
    test "cutoff date is always exactly N days in the past" do
      for days <- 0..365//30 do
        {:ok, %{cutoff: cutoff}} = DataRetention.enforce_ttl("tenant", days)
        now = DateTime.utc_now()

        expected_seconds = days * 24 * 60 * 60
        actual_seconds = DateTime.diff(now, cutoff, :second)

        # Allow 10 second tolerance for execution time
        assert_in_delta(actual_seconds, expected_seconds, 10)
      end
    end

    test "enforce_ttl always returns the same structure" do
      for _ <- 1..20 do
        tenant_id = "tenant_#{:rand.uniform(1000)}"
        days = :rand.uniform(365)

        {:ok, result} = DataRetention.enforce_ttl(tenant_id, days)

        assert is_map(result)
        assert Map.keys(result) -- [:deleted, :cutoff] == []
        assert is_integer(result.deleted)
        assert result.deleted >= 0
        assert %DateTime{} = result.cutoff
      end
    end

    test "zero training is idempotent" do
      tenant_id = "idempotent_tenant"

      results =
        for _ <- 1..10 do
          DataRetention.ensure_zero_training(tenant_id)
        end

      assert Enum.all?(results, fn r -> r == {:ok, :zero_training_enforced} end)
    end
  end

  # Boundary and edge case tests
  describe "boundary and edge cases" do
    test "AccessControl handles atom/string confusion" do
      # These should all return empty since they're not the correct atom format
      assert AccessControl.get_permissions("admin") == []
      assert AccessControl.has_permission?("admin", "read") == false
      assert AccessControl.has_permission?("admin", :read) == false
      assert AccessControl.has_permission?(:admin, "read") == false
    end

    test "DataRetention handles negative retention days gracefully" do
      # Negative days should work - it will create a future cutoff
      {:ok, %{cutoff: cutoff}} = DataRetention.enforce_ttl("tenant", -7)
      now = DateTime.utc_now()

      # Cutoff should be in the future
      assert DateTime.compare(cutoff, now) == :gt
    end

    test "DataRetention handles extremely large retention periods" do
      # 10 years
      {:ok, %{cutoff: cutoff}} = DataRetention.enforce_ttl("tenant", 3650)
      now = DateTime.utc_now()

      diff = DateTime.diff(now, cutoff, :second)
      assert_in_delta(diff, 3650 * 24 * 60 * 60, 100)
    end

    test "permission names are all lowercase atoms" do
      all_permissions = [:read, :write, :delete, :configure, :audit]

      for perm <- all_permissions do
        assert is_atom(perm)
        assert perm == String.to_atom(String.downcase(Atom.to_string(perm)))
      end
    end
  end
end
