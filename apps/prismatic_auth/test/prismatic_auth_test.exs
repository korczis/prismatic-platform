defmodule PrismaticAuthTest do
  use ExUnit.Case, async: true

  alias PrismaticAuth
  alias PrismaticAuth.Enforcer.Server
  alias PrismaticAuth.Policy.Model

  describe "basic ACL authorization" do
    setup do
      # Start a fresh enforcer for each test
      name = :"test_enforcer_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = Server.start_link(name: name, adapter: :ets)

      # Load simple ACL model
      model_config = Model.acl_model()
      {:ok, model} = Model.parse(model_config)
      Server.set_model(pid, model)

      # Add some policies
      Server.add_policy(pid, :p, ["alice", "data1", "read"])
      Server.add_policy(pid, :p, ["bob", "data2", "write"])

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      %{enforcer: pid}
    end

    test "allows authorized access", %{enforcer: enforcer} do
      assert Server.enforce(enforcer, ["alice", "data1", "read"]) == true
      assert Server.enforce(enforcer, ["bob", "data2", "write"]) == true
    end

    test "denies unauthorized access", %{enforcer: enforcer} do
      assert Server.enforce(enforcer, ["alice", "data1", "write"]) == false
      assert Server.enforce(enforcer, ["bob", "data1", "read"]) == false
      assert Server.enforce(enforcer, ["charlie", "data1", "read"]) == false
    end

    test "adding and removing policies", %{enforcer: enforcer} do
      # Initially charlie has no access
      assert Server.enforce(enforcer, ["charlie", "data3", "read"]) == false

      # Add policy
      :ok = Server.add_policy(enforcer, :p, ["charlie", "data3", "read"])
      assert Server.enforce(enforcer, ["charlie", "data3", "read"]) == true

      # Remove policy
      :ok = Server.remove_policy(enforcer, :p, ["charlie", "data3", "read"])
      assert Server.enforce(enforcer, ["charlie", "data3", "read"]) == false
    end
  end

  describe "RBAC authorization" do
    setup do
      name = :"test_rbac_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = Server.start_link(name: name, adapter: :ets)

      # Load RBAC model
      model_config = Model.rbac_model()
      {:ok, model} = Model.parse(model_config)
      Server.set_model(pid, model)

      # Add role-based policies
      Server.add_policy(pid, :p, ["admin", "data1", "read"])
      Server.add_policy(pid, :p, ["admin", "data1", "write"])
      Server.add_policy(pid, :p, ["editor", "data1", "read"])

      # Add role assignments
      Server.add_grouping(pid, :g, ["alice", "admin"])
      Server.add_grouping(pid, :g, ["bob", "editor"])

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      %{enforcer: pid}
    end

    test "allows access based on role", %{enforcer: enforcer} do
      # Admin can read and write
      assert Server.enforce(enforcer, ["alice", "data1", "read"]) == true
      assert Server.enforce(enforcer, ["alice", "data1", "write"]) == true

      # Editor can only read
      assert Server.enforce(enforcer, ["bob", "data1", "read"]) == true
      assert Server.enforce(enforcer, ["bob", "data1", "write"]) == false
    end

    test "role grouping management", %{enforcer: enforcer} do
      # Check groupings
      assert Server.has_grouping(enforcer, :g, ["alice", "admin"]) == true
      assert Server.has_grouping(enforcer, :g, ["bob", "editor"]) == true
      assert Server.has_grouping(enforcer, :g, ["alice", "editor"]) == false

      # Get all roles for a user
      assert Server.get_groupings(enforcer, :g, "alice") == ["admin"]

      # Remove role
      :ok = Server.remove_grouping(enforcer, :g, ["alice", "admin"])
      assert Server.has_grouping(enforcer, :g, ["alice", "admin"]) == false
    end
  end

  describe "Model parsing" do
    test "parses ACL model correctly" do
      {:ok, model} = Model.parse(Model.acl_model())

      assert model.request_definition == %{r: [:sub, :obj, :act]}
      assert model.policy_definition == %{p: [:sub, :obj, :act]}
      assert model.matchers == "r.sub == p.sub && r.obj == p.obj && r.act == p.act"
    end

    test "parses RBAC model correctly" do
      {:ok, model} = Model.parse(Model.rbac_model())

      assert model.request_definition == %{r: [:sub, :obj, :act]}
      assert model.policy_definition == %{p: [:sub, :obj, :act]}
      assert model.role_definition == %{g: [:_, :_]}
      assert model.matchers =~ "g(r.sub, p.sub)"
    end

    test "returns error for invalid model" do
      assert {:error, :missing_matchers} = Model.parse("""
      [request_definition]
      r = sub, obj, act

      [policy_definition]
      p = sub, obj, act
      """)
    end
  end

  describe "custom functions" do
    setup do
      name = :"test_custom_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = Server.start_link(name: name, adapter: :ets)

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      %{enforcer: pid}
    end

    test "keyMatch function works", %{enforcer: enforcer} do
      # keyMatch is registered by default
      model_config = """
      [request_definition]
      r = sub, obj, act

      [policy_definition]
      p = sub, obj, act

      [policy_effect]
      e = some(where (p.eft == allow))

      [matchers]
      m = r.sub == p.sub && keyMatch(r.obj, p.obj) && r.act == p.act
      """

      {:ok, model} = Model.parse(model_config)
      Server.set_model(enforcer, model)

      Server.add_policy(enforcer, :p, ["alice", "/data/*", "read"])

      assert Server.enforce(enforcer, ["alice", "/data/file1", "read"]) == true
      assert Server.enforce(enforcer, ["alice", "/other/file1", "read"]) == false
    end
  end
end
