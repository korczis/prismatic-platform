defmodule AiDrift.Enterprise.AuditLogTest do
  use ExUnit.Case, async: true

  alias AiDrift.Enterprise.AuditLog

  @valid_attrs %{
    policy_id: Ecto.UUID.generate(),
    action: :policy_created,
    actor: "admin@company.com",
    changes: %{version: "1.0.0"},
    metadata: %{environment: "production"}
  }

  describe "changeset/2" do
    test "valid attributes produce valid changeset" do
      changeset = AuditLog.changeset(%AuditLog{}, @valid_attrs)
      assert changeset.valid?
    end

    test "requires policy_id" do
      attrs = Map.delete(@valid_attrs, :policy_id)
      changeset = AuditLog.changeset(%AuditLog{}, attrs)
      refute changeset.valid?
      assert {:policy_id, _} = hd(changeset.errors)
    end

    test "requires action" do
      attrs = Map.delete(@valid_attrs, :action)
      changeset = AuditLog.changeset(%AuditLog{}, attrs)
      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :action)
    end

    test "requires actor" do
      attrs = Map.delete(@valid_attrs, :actor)
      changeset = AuditLog.changeset(%AuditLog{}, attrs)
      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :actor)
    end

    test "validates actor length" do
      attrs = %{@valid_attrs | actor: ""}
      changeset = AuditLog.changeset(%AuditLog{}, attrs)
      refute changeset.valid?
    end

    test "accepts all valid action values" do
      valid_actions = [
        :policy_created, :policy_updated, :policy_deleted,
        :version_created, :version_activated, :version_deactivated,
        :deployment_started, :deployment_completed, :deployment_failed,
        :rollback_initiated, :rollback_completed, :config_updated
      ]

      for action <- valid_actions do
        attrs = %{@valid_attrs | action: action}
        changeset = AuditLog.changeset(%AuditLog{}, attrs)
        assert changeset.valid?, "action #{action} should be valid"
      end
    end

    test "rejects invalid action values" do
      attrs = %{@valid_attrs | action: :nonexistent_action}
      changeset = AuditLog.changeset(%AuditLog{}, attrs)
      refute changeset.valid?
    end

    test "accepts optional fields" do
      attrs = Map.merge(@valid_attrs, %{
        ip_address: "192.168.1.1",
        user_agent: "Mozilla/5.0",
        policy_version_id: Ecto.UUID.generate()
      })

      changeset = AuditLog.changeset(%AuditLog{}, attrs)
      assert changeset.valid?
    end

    test "validates ip_address max length" do
      attrs = Map.put(@valid_attrs, :ip_address, String.duplicate("x", 46))
      changeset = AuditLog.changeset(%AuditLog{}, attrs)
      refute changeset.valid?
    end
  end

  describe "log_policy_creation/4" do
    test "creates valid changeset for policy creation" do
      policy_id = Ecto.UUID.generate()
      changeset = AuditLog.log_policy_creation(policy_id, "admin", %{version: "1.0.0"})
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :action) == :policy_created
      assert Ecto.Changeset.get_change(changeset, :actor) == "admin"
    end
  end

  describe "log_version_activation/4" do
    test "creates valid changeset for version activation" do
      policy_id = Ecto.UUID.generate()
      version_id = Ecto.UUID.generate()

      changeset = AuditLog.log_version_activation(policy_id, version_id, "admin")
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :action) == :version_activated
      assert Ecto.Changeset.get_change(changeset, :policy_version_id) == version_id
    end
  end
end
