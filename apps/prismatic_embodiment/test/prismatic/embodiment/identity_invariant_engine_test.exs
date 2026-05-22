defmodule PrismaticEmbodiment.IdentityInvariantEngineTest do
  use ExUnit.Case

  alias PrismaticEmbodiment.IdentityInvariantEngine

  describe "via_tuple/1" do
    test "returns Registry via-tuple for avatar id" do
      tuple = IdentityInvariantEngine.via_tuple(42)

      assert {:via, Registry, {PrismaticEmbodiment.Registry, 42}} = tuple
    end
  end

  describe "child_spec/1" do
    test "returns child spec with avatar_id-based id" do
      spec = IdentityInvariantEngine.child_spec(99)

      assert spec.id == {IdentityInvariantEngine, 99}
      assert spec.type == :supervisor
      assert spec.restart == :transient
    end
  end

  describe "whereis/1" do
    test "returns nil for unregistered avatar" do
      assert IdentityInvariantEngine.whereis(99_999) == nil
    end
  end
end
