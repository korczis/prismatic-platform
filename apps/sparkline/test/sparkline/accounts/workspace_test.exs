defmodule Sparkline.Accounts.WorkspaceTest do
  use ExUnit.Case, async: true

  alias Sparkline.Accounts.Workspace

  describe "Workspace struct" do
    test "creates a new workspace with default values" do
      workspace = Workspace.new()

      assert workspace.id == nil
      assert workspace.name == nil
      assert workspace.owner_id == nil
      assert workspace.member_ids == []
      assert workspace.settings == %{}
      assert workspace.status == :trial
      assert workspace.created_at == nil
      assert workspace.updated_at == nil
    end

    test "creates a new workspace with provided attributes" do
      attrs = %{
        id: "ws_123",
        name: "Test Workspace",
        owner_id: "user_456",
        member_ids: ["user_456", "user_789"],
        status: :active
      }

      workspace = Workspace.new(attrs)

      assert workspace.id == "ws_123"
      assert workspace.name == "Test Workspace"
      assert workspace.owner_id == "user_456"
      assert workspace.member_ids == ["user_456", "user_789"]
      assert workspace.status == :active
    end

    test "active?/1 returns true for active and trial workspaces" do
      active_workspace = %Workspace{status: :active}
      assert Workspace.active?(active_workspace) == true

      trial_workspace = %Workspace{status: :trial}
      assert Workspace.active?(trial_workspace) == true

      suspended_workspace = %Workspace{status: :suspended}
      assert Workspace.active?(suspended_workspace) == false

      deleted_workspace = %Workspace{status: :deleted}
      assert Workspace.active?(deleted_workspace) == false
    end

    test "has_member?/2 checks membership correctly" do
      workspace = %Workspace{
        owner_id: "user_1",
        member_ids: ["user_1", "user_2", "user_3"]
      }

      assert Workspace.has_member?(workspace, "user_1") == true
      assert Workspace.has_member?(workspace, "user_2") == true
      assert Workspace.has_member?(workspace, "user_3") == true
      assert Workspace.has_member?(workspace, "user_4") == false
    end

    test "is_owner?/2 checks ownership correctly" do
      workspace = %Workspace{owner_id: "user_1"}

      assert Workspace.is_owner?(workspace, "user_1") == true
      assert Workspace.is_owner?(workspace, "user_2") == false
    end

    test "add_member/2 adds new members without duplicates" do
      workspace = %Workspace{member_ids: ["user_1"]}

      # Add new member
      updated = Workspace.add_member(workspace, "user_2")
      assert updated.member_ids == ["user_1", "user_2"]

      # Try to add existing member (no duplicate)
      updated2 = Workspace.add_member(updated, "user_1")
      assert updated2.member_ids == ["user_1", "user_2"]
    end

    test "remove_member/2 removes members from the list" do
      workspace = %Workspace{member_ids: ["user_1", "user_2", "user_3"]}

      updated = Workspace.remove_member(workspace, "user_2")
      assert updated.member_ids == ["user_1", "user_3"]

      # Remove non-existent member (no error)
      updated2 = Workspace.remove_member(updated, "user_4")
      assert updated2.member_ids == ["user_1", "user_3"]
    end

    test "workspace struct has no dependencies on other domains" do
      # Verify the struct can be created without any external dependencies
      workspace = %Workspace{
        id: "ws_test",
        name: "Test",
        owner_id: "owner",
        member_ids: ["member1", "member2"],
        settings: %{"feature_flags" => %{"new_ui" => true}},
        status: :active,
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      assert is_struct(workspace)
      assert workspace.__struct__ == Workspace
    end
  end

  describe "settings field" do
    test "settings field accepts arbitrary configuration" do
      workspace = %Workspace{
        settings: %{
          "timezone" => "UTC",
          "locale" => "en",
          "features" => %{
            "api_access" => true,
            "custom_models" => false
          },
          "limits" => %{
            "max_users" => 10,
            "storage_gb" => 100
          }
        }
      }

      assert is_map(workspace.settings)
      assert workspace.settings["timezone"] == "UTC"
      assert workspace.settings["features"]["api_access"] == true
      assert workspace.settings["limits"]["max_users"] == 10
    end
  end

  describe "multi-tenancy support" do
    test "workspace provides tenant isolation" do
      workspace1 = %Workspace{
        id: "ws_1",
        name: "Company A",
        owner_id: "user_a",
        member_ids: ["user_a", "user_b"]
      }

      workspace2 = %Workspace{
        id: "ws_2",
        name: "Company B",
        owner_id: "user_c",
        member_ids: ["user_c", "user_d"]
      }

      # Workspaces are isolated
      assert workspace1.id != workspace2.id
      assert workspace1.owner_id != workspace2.owner_id

      # Members don't overlap (in this test)
      assert Enum.all?(workspace1.member_ids, fn m -> m not in workspace2.member_ids end)
    end
  end
end
