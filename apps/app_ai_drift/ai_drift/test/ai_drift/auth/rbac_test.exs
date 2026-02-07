defmodule AppAiDrift.Auth.RBACTest do
  use ExUnit.Case, async: true

  alias AppAiDrift.Auth.RBAC
  alias AppAiDrift.Auth.UnauthorizedError

  describe "role permissions" do
    test "admin has all permissions" do
      user = RBAC.create_user_context("admin-user", :admin, "tenant1")

      assert RBAC.authorize(user, :any_permission)
      assert RBAC.authorize(user, :read_events)
      assert RBAC.authorize(user, :write_governance)
      assert RBAC.authorize_resource(user, "events", :write)
      assert RBAC.authorize_resource(user, "audit_logs", :read)
    end

    test "analyst has read and analyze permissions" do
      user = RBAC.create_user_context("analyst-user", :analyst, "tenant1")

      assert RBAC.authorize(user, :read_events)
      assert RBAC.authorize(user, :execute_analysis)
      assert RBAC.authorize(user, :create_baselines)
      refute RBAC.authorize(user, :delete_events)
      refute RBAC.authorize(user, :write_configuration)
    end

    test "viewer has read-only permissions" do
      user = RBAC.create_user_context("viewer-user", :viewer, "tenant1")

      assert RBAC.authorize(user, :read_events)
      assert RBAC.authorize(user, :read_detections)
      assert RBAC.authorize(user, :read_governance)
      refute RBAC.authorize(user, :write_events)
      refute RBAC.authorize(user, :execute_analysis)
      refute RBAC.authorize(user, :create_alerts)
    end

    test "auditor has audit and compliance permissions" do
      user = RBAC.create_user_context("auditor-user", :auditor, "tenant1")

      assert RBAC.authorize(user, :read_audit_logs)
      assert RBAC.authorize(user, :read_governance)
      assert RBAC.authorize(user, :export_reports)
      refute RBAC.authorize(user, :write_events)
      refute RBAC.authorize(user, :update_baselines)
    end

    test "operator has operational permissions" do
      user = RBAC.create_user_context("operator-user", :operator, "tenant1")

      assert RBAC.authorize(user, :read_events)
      assert RBAC.authorize(user, :write_events)
      assert RBAC.authorize(user, :update_alerts)
      assert RBAC.authorize(user, :execute_analysis)
      refute RBAC.authorize(user, :read_audit_logs)
      refute RBAC.authorize(user, :write_configuration)
    end
  end

  describe "resource authorization" do
    test "checks resource-specific permissions" do
      analyst = RBAC.create_user_context("analyst", :analyst, "tenant1")

      assert RBAC.authorize_resource(analyst, "events", :read)
      refute RBAC.authorize_resource(analyst, "events", :delete)

      assert RBAC.authorize_resource(analyst, "baselines", :write)
      assert RBAC.authorize_resource(analyst, "analytics", :execute)
      refute RBAC.authorize_resource(analyst, "configuration", :write)
    end

    test "returns false for unknown resources" do
      user = RBAC.create_user_context("user", :viewer, "tenant1")

      refute RBAC.authorize_resource(user, "unknown_resource", :read)
      refute RBAC.authorize_resource(user, "unknown_resource", :write)
    end
  end

  describe "role checking" do
    test "has_role? checks user role" do
      admin = RBAC.create_user_context("admin", :admin, "tenant1")
      viewer = RBAC.create_user_context("viewer", :viewer, "tenant1")

      assert RBAC.has_role?(admin, :admin)
      # Admin has all roles
      assert RBAC.has_role?(admin, :viewer)

      assert RBAC.has_role?(viewer, :viewer)
      refute RBAC.has_role?(viewer, :admin)
      refute RBAC.has_role?(viewer, :analyst)
    end
  end

  describe "permission enforcement" do
    test "enforce! raises on unauthorized access" do
      user = RBAC.create_user_context("viewer", :viewer, "tenant1")

      # Should succeed
      assert :ok == RBAC.enforce!(user, :read_events)

      # Should raise
      assert_raise UnauthorizedError, ~r/lacks permission: write_events/, fn ->
        RBAC.enforce!(user, :write_events)
      end
    end

    test "enforce_resource! raises on unauthorized resource access" do
      user = RBAC.create_user_context("viewer", :viewer, "tenant1")

      # Should succeed
      assert :ok == RBAC.enforce_resource!(user, "events", :read)

      # Should raise
      assert_raise UnauthorizedError, ~r/cannot write resource: events/, fn ->
        RBAC.enforce_resource!(user, "events", :write)
      end
    end
  end

  describe "context validation" do
    test "validates user context structure" do
      valid = %{
        user: "user1",
        role: :analyst,
        tenant_id: "tenant1"
      }

      {:ok, context} = RBAC.validate_context(valid)
      assert context.user == "user1"
      assert context.role == :analyst
      assert context.tenant_id == "tenant1"
    end

    test "rejects invalid contexts" do
      assert {:error, _} = RBAC.validate_context(%{})
      assert {:error, _} = RBAC.validate_context(%{user: "user1"})

      assert {:error, _} =
               RBAC.validate_context(%{user: "user1", role: :invalid_role, tenant_id: "t1"})
    end
  end

  describe "delegation" do
    test "admin can delegate any role" do
      admin = RBAC.create_user_context("admin", :admin, "tenant1")

      assert RBAC.can_delegate?(admin, :admin)
      assert RBAC.can_delegate?(admin, :operator)
      assert RBAC.can_delegate?(admin, :analyst)
      assert RBAC.can_delegate?(admin, :viewer)
    end

    test "users can only delegate equal or lower roles" do
      operator = RBAC.create_user_context("op", :operator, "tenant1")

      refute RBAC.can_delegate?(operator, :admin)
      assert RBAC.can_delegate?(operator, :operator)
      assert RBAC.can_delegate?(operator, :analyst)
      assert RBAC.can_delegate?(operator, :viewer)
    end

    test "viewer cannot delegate any roles except viewer" do
      viewer = RBAC.create_user_context("viewer", :viewer, "tenant1")

      refute RBAC.can_delegate?(viewer, :admin)
      refute RBAC.can_delegate?(viewer, :operator)
      refute RBAC.can_delegate?(viewer, :analyst)
      assert RBAC.can_delegate?(viewer, :viewer)
    end
  end

  describe "utility functions" do
    test "list_roles returns all available roles" do
      roles = RBAC.list_roles()

      assert :admin in roles
      assert :analyst in roles
      assert :viewer in roles
      assert :auditor in roles
      assert :operator in roles
    end

    test "get_role_permissions returns role permissions" do
      analyst_perms = RBAC.get_role_permissions(:analyst)

      assert :read_events in analyst_perms
      assert :execute_analysis in analyst_perms
      assert :create_baselines in analyst_perms
      refute :all_permissions in analyst_perms
    end

    test "effective_permissions returns user permissions" do
      viewer = RBAC.create_user_context("viewer", :viewer, "tenant1")
      perms = RBAC.effective_permissions(viewer)

      assert :read_events in perms
      assert :read_governance in perms
      refute :write_events in perms
    end
  end
end
