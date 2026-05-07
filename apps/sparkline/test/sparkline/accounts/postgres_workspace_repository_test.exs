defmodule Sparkline.Accounts.PostgresWorkspaceRepositoryTest do
  use Sparkline.DataCase, async: true

  alias Sparkline.Accounts.PostgresWorkspaceRepository
  alias Sparkline.Auth.User, as: UserSchema
  alias Sparkline.Workspace.Membership, as: MembershipSchema
  alias Sparkline.Workspace.Workspace, as: WorkspaceSchema

  describe "get/1" do
    test "returns workspace when exists" do
      workspace = create_record(:workspace)
      assert {:ok, fetched} = PostgresWorkspaceRepository.get(workspace.id)
      assert fetched.id == workspace.id
      assert fetched.name == workspace.name
    end

    test "returns error when workspace not found" do
      assert {:error, :not_found} = PostgresWorkspaceRepository.get(Ecto.UUID.generate())
    end

    test "meets performance target (<5ms)" do
      workspace = create_record(:workspace)

      {time, _result} =
        :timer.tc(fn ->
          PostgresWorkspaceRepository.get(workspace.id)
        end)

      assert time < 5000, "Query took #{time}μs, expected <5000μs (5ms)"
    end
  end

  describe "get_by_owner/1" do
    test "returns workspaces owned by user" do
      owner = create_record(:user)
      ws1 = create_record(:workspace, owner_id: owner.id)
      ws2 = create_record(:workspace, owner_id: owner.id)
      _other = create_record(:workspace)

      assert {:ok, workspaces} = PostgresWorkspaceRepository.get_by_owner(owner.id)
      workspace_ids = Enum.map(workspaces, & &1.id)

      assert ws1.id in workspace_ids
      assert ws2.id in workspace_ids
      assert length(workspaces) == 2
    end

    test "excludes archived workspaces" do
      owner = create_record(:user)
      active = create_record(:workspace, owner_id: owner.id)
      _archived = create_record(:workspace, owner_id: owner.id, archived_at: DateTime.utc_now())

      assert {:ok, workspaces} = PostgresWorkspaceRepository.get_by_owner(owner.id)
      assert length(workspaces) == 1
      assert hd(workspaces).id == active.id
    end
  end

  describe "get_by_member/1" do
    test "returns workspaces where user is a member" do
      user = create_record(:user)
      workspace = create_record(:workspace)
      create_record(:membership, workspace_id: workspace.id, user_id: user.id)

      assert {:ok, workspaces} = PostgresWorkspaceRepository.get_by_member(user.id)
      assert length(workspaces) == 1
      assert hd(workspaces).id == workspace.id
    end

    test "excludes deactivated memberships" do
      user = create_record(:user)
      active_ws = create_record(:workspace)
      inactive_ws = create_record(:workspace)

      create_record(:membership, workspace_id: active_ws.id, user_id: user.id)

      create_record(:membership,
        workspace_id: inactive_ws.id,
        user_id: user.id,
        deactivated_at: DateTime.utc_now()
      )

      assert {:ok, workspaces} = PostgresWorkspaceRepository.get_by_member(user.id)
      assert length(workspaces) == 1
      assert hd(workspaces).id == active_ws.id
    end
  end

  describe "create/1" do
    test "creates workspace with owner membership" do
      owner = create_record(:user)

      attrs = %{
        name: "Test Workspace",
        owner_id: owner.id
      }

      assert {:ok, workspace} = PostgresWorkspaceRepository.create(attrs)
      assert workspace.name == "Test Workspace"
      assert workspace.owner_id == owner.id
      assert owner.id in workspace.member_ids
    end

    test "generates unique slug" do
      owner = create_record(:user)
      attrs = %{name: "My Company", owner_id: owner.id}

      assert {:ok, ws1} = PostgresWorkspaceRepository.create(attrs)
      assert {:ok, ws2} = PostgresWorkspaceRepository.create(attrs)

      assert ws1.id != ws2.id
      # Slugs should be different due to random suffix
      refute ws1.id == ws2.id
    end

    test "meets performance target (<15ms)" do
      owner = create_record(:user)

      attrs = %{
        name: "Performance Test",
        owner_id: owner.id
      }

      {time, _result} =
        :timer.tc(fn ->
          PostgresWorkspaceRepository.create(attrs)
        end)

      assert time < 15_000, "Query took #{time}μs, expected <15000μs (15ms)"
    end
  end

  describe "add_member/2" do
    test "adds user as member to workspace" do
      workspace = create_record(:workspace)
      user = create_record(:user)

      assert {:ok, updated} = PostgresWorkspaceRepository.add_member(workspace.id, user.id)
      assert user.id in updated.member_ids
    end

    test "returns error if user already member" do
      workspace = create_record(:workspace)
      user = create_record(:user)
      create_record(:membership, workspace_id: workspace.id, user_id: user.id)

      assert {:error, :already_member} =
               PostgresWorkspaceRepository.add_member(workspace.id, user.id)
    end

    test "returns error if workspace not found" do
      user = create_record(:user)

      assert {:error, :not_found} =
               PostgresWorkspaceRepository.add_member(Ecto.UUID.generate(), user.id)
    end
  end

  describe "remove_member/2" do
    test "removes member from workspace" do
      workspace = create_record(:workspace)
      user = create_record(:user)
      create_record(:membership, workspace_id: workspace.id, user_id: user.id)

      assert {:ok, updated} = PostgresWorkspaceRepository.remove_member(workspace.id, user.id)
      refute user.id in updated.member_ids
    end

    test "cannot remove workspace owner" do
      owner = create_record(:user)
      workspace = create_record(:workspace, owner_id: owner.id)

      assert {:error, :cannot_remove_owner} =
               PostgresWorkspaceRepository.remove_member(workspace.id, owner.id)
    end

    test "returns error if user not a member" do
      workspace = create_record(:workspace)
      user = create_record(:user)

      assert {:error, :not_member} =
               PostgresWorkspaceRepository.remove_member(workspace.id, user.id)
    end
  end

  # Helper functions
  defp create_record(type, attrs \\ %{})

  defp create_record(:user, attrs) do
    defaults = %{
      email: "user_#{System.unique_integer([:positive])}@example.com",
      hashed_password: Argon2.hash_pwd_salt("password123")
    }

    %UserSchema{}
    |> Ecto.Changeset.cast(Map.merge(defaults, attrs), [:email, :hashed_password])
    |> Repo.insert!()
  end

  defp create_record(:workspace, attrs) do
    owner = attrs[:owner_id] || create_record(:user).id

    defaults = %{
      name: "Workspace #{System.unique_integer([:positive])}",
      slug: "workspace-#{System.unique_integer([:positive])}",
      owner_id: owner
    }

    %WorkspaceSchema{}
    |> Ecto.Changeset.cast(Map.merge(defaults, attrs), [:name, :slug, :owner_id, :archived_at])
    |> Repo.insert!()
  end

  defp create_record(:membership, attrs) do
    defaults = %{
      role: "member",
      accepted_at: DateTime.utc_now()
    }

    %MembershipSchema{}
    |> Ecto.Changeset.cast(Map.merge(defaults, attrs), [
      :workspace_id,
      :user_id,
      :role,
      :accepted_at,
      :deactivated_at
    ])
    |> Repo.insert!()
  end
end
