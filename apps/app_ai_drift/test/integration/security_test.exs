defmodule AppAiDrift.Integration.SecurityTest do
  @moduledoc """
  Integration tests for AI Drift security subsystems.

  Tests RBAC authorization, audit logging, and input validation
  using the actual modules in the app_ai_drift application.
  """

  use ExUnit.Case, async: true

  alias AppAiDrift.Auth.RBAC
  alias AppAiDrift.Audit.Logger, as: AuditLogger

  describe "RBAC Authorization" do
    test "admin role has full access to all permissions" do
      admin_ctx = RBAC.create_user_context("admin-user", :admin, "tenant-1")

      assert RBAC.authorize(admin_ctx, :read_events)
      assert RBAC.authorize(admin_ctx, :write_events)
      assert RBAC.authorize(admin_ctx, :delete_events)
      assert RBAC.authorize(admin_ctx, :read_audit_logs)
      assert RBAC.authorize(admin_ctx, :execute_analysis)
    end

    test "viewer role has read-only access" do
      viewer_ctx = RBAC.create_user_context("viewer-user", :viewer, "tenant-1")

      assert RBAC.authorize(viewer_ctx, :read_events)
      assert RBAC.authorize(viewer_ctx, :read_detections)
      assert RBAC.authorize(viewer_ctx, :read_baselines)
      assert RBAC.authorize(viewer_ctx, :read_risks)
      assert RBAC.authorize(viewer_ctx, :read_analytics)
      assert RBAC.authorize(viewer_ctx, :read_alerts)

      # Viewer cannot write or execute
      refute RBAC.authorize(viewer_ctx, :write_events)
      refute RBAC.authorize(viewer_ctx, :execute_analysis)
      refute RBAC.authorize(viewer_ctx, :read_audit_logs)
    end

    test "operator role has read/write but not admin access" do
      operator_ctx = RBAC.create_user_context("operator-user", :operator, "tenant-1")

      assert RBAC.authorize(operator_ctx, :read_events)
      assert RBAC.authorize(operator_ctx, :write_events)
      assert RBAC.authorize(operator_ctx, :execute_analysis)

      # Operator cannot access audit logs or governance writes
      refute RBAC.authorize(operator_ctx, :read_audit_logs)
      refute RBAC.authorize(operator_ctx, :write_governance)
    end

    test "analyst role can read and analyze but not delete" do
      analyst_ctx = RBAC.create_user_context("analyst-user", :analyst, "tenant-1")

      assert RBAC.authorize(analyst_ctx, :read_events)
      assert RBAC.authorize(analyst_ctx, :execute_analysis)
      assert RBAC.authorize(analyst_ctx, :create_baselines)

      refute RBAC.authorize(analyst_ctx, :delete_events)
      refute RBAC.authorize(analyst_ctx, :write_events)
    end

    test "auditor role has audit and governance read access" do
      auditor_ctx = RBAC.create_user_context("auditor-user", :auditor, "tenant-1")

      assert RBAC.authorize(auditor_ctx, :read_audit_logs)
      assert RBAC.authorize(auditor_ctx, :read_governance)
      assert RBAC.authorize(auditor_ctx, :export_reports)

      refute RBAC.authorize(auditor_ctx, :write_events)
      refute RBAC.authorize(auditor_ctx, :execute_analysis)
    end

    test "rejects authorization for nil/invalid user context" do
      refute RBAC.authorize(nil, :read_events)
      refute RBAC.authorize(%{}, :read_events)
      refute RBAC.authorize("invalid", :read_events)
    end
  end

  describe "RBAC Resource Access Control" do
    test "admin can access any resource with any action" do
      admin_ctx = RBAC.create_user_context("admin-user", :admin, "tenant-1")

      assert RBAC.authorize_resource(admin_ctx, "events", :read)
      assert RBAC.authorize_resource(admin_ctx, "events", :write)
      assert RBAC.authorize_resource(admin_ctx, "events", :delete)
      assert RBAC.authorize_resource(admin_ctx, "governance", :execute)
    end

    test "viewer can only read resources" do
      viewer_ctx = RBAC.create_user_context("viewer-user", :viewer, "tenant-1")

      assert RBAC.authorize_resource(viewer_ctx, "events", :read)
      assert RBAC.authorize_resource(viewer_ctx, "alerts", :read)

      refute RBAC.authorize_resource(viewer_ctx, "events", :write)
      refute RBAC.authorize_resource(viewer_ctx, "events", :delete)
    end

    test "operator can read and write events but not delete" do
      operator_ctx = RBAC.create_user_context("operator-user", :operator, "tenant-1")

      assert RBAC.authorize_resource(operator_ctx, "events", :read)
      assert RBAC.authorize_resource(operator_ctx, "events", :write)

      refute RBAC.authorize_resource(operator_ctx, "events", :delete)
    end

    test "rejects access to non-existent resources" do
      admin_ctx = RBAC.create_user_context("admin-user", :admin, "tenant-1")
      viewer_ctx = RBAC.create_user_context("viewer-user", :viewer, "tenant-1")

      # Admin still passes (admin overrides everything)
      assert RBAC.authorize_resource(admin_ctx, "nonexistent", :read)

      # Viewer fails on unknown resource
      refute RBAC.authorize_resource(viewer_ctx, "nonexistent", :read)
    end
  end

  describe "RBAC Role Management" do
    test "lists all available roles" do
      roles = RBAC.list_roles()

      assert :admin in roles
      assert :analyst in roles
      assert :viewer in roles
      assert :auditor in roles
      assert :operator in roles
    end

    test "creates valid user context" do
      ctx = RBAC.create_user_context("test-user", :analyst, "tenant-42")

      assert ctx.user == "test-user"
      assert ctx.role == :analyst
      assert ctx.tenant_id == "tenant-42"
      assert is_list(ctx.permissions)
      assert %DateTime{} = ctx.created_at
    end

    test "validates user context" do
      valid_ctx = RBAC.create_user_context("user", :admin, "tenant")
      assert {:ok, ^valid_ctx} = RBAC.validate_context(valid_ctx)

      assert {:error, _} = RBAC.validate_context(%{user: "u", role: :unknown, tenant_id: "t"})
      assert {:error, _} = RBAC.validate_context(nil)
      assert {:error, _} = RBAC.validate_context(%{})
    end

    test "role delegation follows hierarchy" do
      admin_ctx = RBAC.create_user_context("admin", :admin, "t")
      operator_ctx = RBAC.create_user_context("operator", :operator, "t")
      viewer_ctx = RBAC.create_user_context("viewer", :viewer, "t")

      # Admin can delegate any role
      assert RBAC.can_delegate?(admin_ctx, :admin)
      assert RBAC.can_delegate?(admin_ctx, :viewer)

      # Operator can delegate to lower roles
      assert RBAC.can_delegate?(operator_ctx, :viewer)
      assert RBAC.can_delegate?(operator_ctx, :analyst)

      # Viewer cannot delegate to higher roles
      refute RBAC.can_delegate?(viewer_ctx, :admin)
      refute RBAC.can_delegate?(viewer_ctx, :operator)
    end

    test "enforce! raises on unauthorized access" do
      viewer_ctx = RBAC.create_user_context("viewer", :viewer, "t")

      assert_raise AppAiDrift.Auth.UnauthorizedError, fn ->
        RBAC.enforce!(viewer_ctx, :write_events)
      end
    end

    test "enforce_resource! raises on unauthorized resource access" do
      viewer_ctx = RBAC.create_user_context("viewer", :viewer, "t")

      assert_raise AppAiDrift.Auth.UnauthorizedError, fn ->
        RBAC.enforce_resource!(viewer_ctx, "events", :write)
      end
    end
  end

  describe "Audit Logger" do
    test "audit logger module is loaded and accessible" do
      # Verify the module exists and key functions are available
      assert function_exported?(AuditLogger, :log_api_call, 1)
      assert function_exported?(AuditLogger, :log_authentication, 3)
      assert function_exported?(AuditLogger, :log_authentication, 4)
      assert function_exported?(AuditLogger, :log_authorization, 4)
      assert function_exported?(AuditLogger, :log_authorization, 5)
      assert function_exported?(AuditLogger, :log_data_access, 3)
      assert function_exported?(AuditLogger, :log_data_access, 4)
      assert function_exported?(AuditLogger, :log_event, 2)
      assert function_exported?(AuditLogger, :start_link, 0)
      assert function_exported?(AuditLogger, :start_link, 1)
      assert function_exported?(AuditLogger, :flush, 0)
    end
  end

  describe "Input Validation" do
    test "EventSchema changeset validates required fields" do
      alias AppAiDrift.Core.EventSchema

      # Valid event attrs
      valid_attrs = %{
        event_type: :inference,
        system_id: "model-v2",
        tenant_id: "tenant-123",
        timestamp: DateTime.utc_now(),
        payload: %{"prediction" => 0.85}
      }

      changeset = EventSchema.changeset(%EventSchema{}, valid_attrs)
      assert changeset.valid?

      # Missing required fields
      empty_changeset = EventSchema.changeset(%EventSchema{}, %{})
      refute empty_changeset.valid?

      # Missing payload
      partial_changeset =
        EventSchema.changeset(%EventSchema{}, %{event_type: :inference, system_id: "m"})

      refute partial_changeset.valid?
    end

    test "EventSchema rejects invalid event types" do
      alias AppAiDrift.Core.EventSchema

      invalid_attrs = %{
        event_type: :invalid_type_xyz,
        system_id: "model-v2",
        tenant_id: "tenant-123",
        timestamp: DateTime.utc_now(),
        payload: %{}
      }

      changeset = EventSchema.changeset(%EventSchema{}, invalid_attrs)
      refute changeset.valid?
    end

    test "EventSchema validates confidence range" do
      alias AppAiDrift.Core.EventSchema

      # Valid confidence
      valid = %{
        event_type: :inference,
        system_id: "m",
        tenant_id: "t",
        timestamp: DateTime.utc_now(),
        payload: %{},
        confidence: 0.95
      }

      assert EventSchema.changeset(%EventSchema{}, valid).valid?

      # Invalid confidence > 1.0
      invalid_high = %{valid | confidence: 1.5}
      refute EventSchema.changeset(%EventSchema{}, invalid_high).valid?

      # Invalid confidence < 0.0
      invalid_low = %{valid | confidence: -0.1}
      refute EventSchema.changeset(%EventSchema{}, invalid_low).valid?
    end
  end
end
