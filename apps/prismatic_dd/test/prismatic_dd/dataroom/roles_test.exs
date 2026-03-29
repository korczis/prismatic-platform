defmodule PrismaticDd.Dataroom.RolesTest do
  @moduledoc """
  Tests for DD Dataroom role-based access control.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Dataroom.Roles

  describe "authorized?/2" do
    test "admin can do everything" do
      assert Roles.authorized?("admin", "create_deal")
      assert Roles.authorized?("admin", "advance_phase")
      assert Roles.authorized?("admin", "approve_draft")
      assert Roles.authorized?("admin", "view_dataroom")
      assert Roles.authorized?("admin", "view_audit_trail")
    end

    test "reviewer can review and approve but not create deals" do
      refute Roles.authorized?("reviewer", "create_deal")
      refute Roles.authorized?("reviewer", "advance_phase")
      assert Roles.authorized?("reviewer", "approve_draft")
      assert Roles.authorized?("reviewer", "reject_draft")
      assert Roles.authorized?("reviewer", "register_document")
      assert Roles.authorized?("reviewer", "view_dataroom")
    end

    test "contributor can create content but not approve" do
      refute Roles.authorized?("contributor", "create_deal")
      refute Roles.authorized?("contributor", "approve_draft")
      refute Roles.authorized?("contributor", "reject_draft")
      assert Roles.authorized?("contributor", "register_document")
      assert Roles.authorized?("contributor", "create_draft")
      assert Roles.authorized?("contributor", "submit_for_review")
      assert Roles.authorized?("contributor", "view_dataroom")
    end

    test "observer is read-only" do
      refute Roles.authorized?("observer", "create_deal")
      refute Roles.authorized?("observer", "register_document")
      refute Roles.authorized?("observer", "create_draft")
      refute Roles.authorized?("observer", "approve_draft")
      assert Roles.authorized?("observer", "view_dataroom")
      assert Roles.authorized?("observer", "view_audit_trail")
    end

    test "unknown role has no permissions" do
      refute Roles.authorized?("unknown", "view_dataroom")
      refute Roles.authorized?("hacker", "approve_draft")
    end

    test "unknown action returns false" do
      refute Roles.authorized?("admin", "nonexistent_action")
    end
  end

  describe "guard/2" do
    test "returns :ok for authorized actions" do
      assert :ok = Roles.guard("admin", "approve_draft")
      assert :ok = Roles.guard("reviewer", "approve_draft")
    end

    test "returns {:error, :unauthorized} for unauthorized actions" do
      assert {:error, :unauthorized} = Roles.guard("observer", "approve_draft")
      assert {:error, :unauthorized} = Roles.guard("contributor", "approve_draft")
    end
  end

  describe "valid_roles/0" do
    test "returns expected roles" do
      roles = Roles.valid_roles()
      assert "admin" in roles
      assert "reviewer" in roles
      assert "contributor" in roles
      assert "observer" in roles
      assert length(roles) == 4
    end
  end

  describe "permissions_for/1" do
    test "admin has the most permissions" do
      admin_perms = Roles.permissions_for("admin")
      reviewer_perms = Roles.permissions_for("reviewer")
      observer_perms = Roles.permissions_for("observer")

      assert length(admin_perms) >= length(reviewer_perms)
      assert length(reviewer_perms) >= length(observer_perms)
    end

    test "observer only has view permissions" do
      perms = Roles.permissions_for("observer")

      for perm <- perms do
        assert String.starts_with?(perm, "view"),
               "Observer has non-view permission: #{perm}"
      end
    end

    test "invalid role returns empty list" do
      assert Roles.permissions_for("invalid") == []
    end
  end

  describe "separation of duties" do
    test "contributor cannot approve their own work" do
      assert Roles.authorized?("contributor", "create_draft")
      assert Roles.authorized?("contributor", "submit_for_review")
      refute Roles.authorized?("contributor", "approve_draft")
    end

    test "only admin can create deals and advance phases" do
      for role <- ~w(reviewer contributor observer) do
        refute Roles.authorized?(role, "create_deal"),
               "#{role} should not be able to create deals"

        refute Roles.authorized?(role, "advance_phase"),
               "#{role} should not be able to advance phases"
      end
    end
  end
end
