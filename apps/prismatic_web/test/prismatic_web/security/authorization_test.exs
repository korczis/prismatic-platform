defmodule PrismaticWeb.Security.AuthorizationTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Security.Authorization

  describe "authorized?/2" do
    test "authorizes admin for all capabilities" do
      user = %{id: "user-1", role: :admin}
      assert Authorization.authorized?(user, :read_all)
      assert Authorization.authorized?(user, :manage_users)
      assert Authorization.authorized?(user, :admin_api)
    end

    test "authorizes analyst for analyst capabilities" do
      user = %{id: "user-2", role: :analyst}
      assert Authorization.authorized?(user, :read_dashboards)
      assert Authorization.authorized?(user, :write_reports)
      assert Authorization.authorized?(user, :export_data)
    end

    test "denies analyst admin capabilities" do
      user = %{id: "user-2", role: :analyst}
      refute Authorization.authorized?(user, :manage_users)
      refute Authorization.authorized?(user, :admin_api)
    end

    test "authorizes viewer for read capabilities only" do
      user = %{id: "user-3", role: :viewer}
      assert Authorization.authorized?(user, :read_dashboards)
      refute Authorization.authorized?(user, :write_reports)
      refute Authorization.authorized?(user, :manage_users)
    end

    test "denies guest all capabilities" do
      user = %{id: "user-4", role: :guest}
      refute Authorization.authorized?(user, :read_dashboards)
      refute Authorization.authorized?(user, :manage_users)
    end

    test "handles string user ID" do
      assert is_boolean(Authorization.authorized?("user-id-string", :read_dashboards))
    end

    test "defaults to guest for missing role" do
      user = %{id: "user-5"}
      refute Authorization.authorized?(user, :manage_users)
    end

    test "handles string map keys" do
      user = %{"id" => "user-6", "role" => "admin"}
      assert Authorization.authorized?(user, :read_all)
    end
  end

  describe "authorize!/3" do
    test "returns :ok when authorized" do
      user = %{id: "admin-1", role: :admin}
      assert :ok = Authorization.authorize!(user, :read_all)
    end

    test "raises UnauthorizedError when not authorized" do
      user = %{id: "guest-1", role: :guest}

      assert_raise PrismaticWeb.UnauthorizedError, fn ->
        Authorization.authorize!(user, :manage_users)
      end
    end

    test "includes user info in error message" do
      user = %{id: "guest-2", role: :guest}

      error =
        assert_raise PrismaticWeb.UnauthorizedError, fn ->
          Authorization.authorize!(user, :manage_users)
        end

      assert error.message =~ "guest-2"
      assert error.message =~ "manage_users"
    end
  end

  describe "authorized?/3 with resource context" do
    test "passes resource to authorization check" do
      user = %{id: "user-1", role: :admin}
      resource = %{agent_id: "test-agent"}
      assert Authorization.authorized?(user, :manage_agents, resource)
    end

    test "handles nil resource" do
      user = %{id: "user-1", role: :admin}
      assert Authorization.authorized?(user, :read_all, nil)
    end
  end
end
