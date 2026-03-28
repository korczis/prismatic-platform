defmodule PrismaticAuth.Policy.ModelTest do
  use ExUnit.Case, async: true

  alias PrismaticAuth.Policy.Model

  @basic_rbac_model """
  [request_definition]
  r = sub, obj, act

  [policy_definition]
  p = sub, obj, act

  [role_definition]
  g = _, _

  [policy_effect]
  e = some(where (p.eft == allow))

  [matchers]
  m = g(r.sub, p.sub) && r.obj == p.obj && r.act == p.act
  """

  @acl_model """
  [request_definition]
  r = sub, obj, act

  [policy_definition]
  p = sub, obj, act

  [policy_effect]
  e = some(where (p.eft == allow))

  [matchers]
  m = r.sub == p.sub && r.obj == p.obj && r.act == p.act
  """

  describe "parse/1" do
    test "parses basic RBAC model" do
      {:ok, model} = Model.parse(@basic_rbac_model)
      assert %Model{} = model
      assert model.request_definition != nil
      assert model.policy_definition != nil
      assert model.matchers != nil
    end

    test "parses ACL model without role_definition" do
      {:ok, model} = Model.parse(@acl_model)
      assert %Model{} = model
      assert model.request_definition != nil
      assert model.matchers != nil
    end

    test "parses request definition with standard attributes" do
      {:ok, model} = Model.parse(@basic_rbac_model)
      r_def = Map.get(model.request_definition, :r, [])
      assert :sub in r_def
      assert :obj in r_def
      assert :act in r_def
    end

    test "parses policy definition" do
      {:ok, model} = Model.parse(@basic_rbac_model)
      p_def = Map.get(model.policy_definition, :p, [])
      assert :sub in p_def
      assert :obj in p_def
      assert :act in p_def
    end

    test "parses role definition with wildcards" do
      {:ok, model} = Model.parse(@basic_rbac_model)
      g_def = Map.get(model.role_definition, :g, [])
      assert length(g_def) == 2
    end

    test "parses matchers as string expression" do
      {:ok, model} = Model.parse(@basic_rbac_model)
      assert is_binary(model.matchers)
      assert model.matchers =~ "g(r.sub, p.sub)"
    end

    test "uses safe atom conversion for known PERM tokens" do
      {:ok, model} = Model.parse(@basic_rbac_model)
      # All definition keys should be known atoms from the allowlist
      for {key, _val} <- model.request_definition do
        assert is_atom(key)
      end

      for {key, _val} <- model.policy_definition do
        assert is_atom(key)
      end
    end
  end
end
