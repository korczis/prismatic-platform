defmodule Prismatic.PromptLibrary.Cache.PolicyTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.Cache.Policy

  describe "struct defaults" do
    test "a bare struct carries conservative defaults" do
      policy = %Policy{}

      assert policy.mode == :read_write
      assert policy.layer == :all
      assert policy.ttl_ms == nil
      assert policy.scope == :request
      assert policy.sensitive == :deny
      assert policy.stale_while_revalidate_ms == nil
    end

    test "default/0 matches the bare struct" do
      assert Policy.default() == %Policy{}
      assert Policy.default().mode == :read_write
      assert Policy.default().sensitive == :deny
    end
  end

  describe "field value coverage" do
    test "every documented mode is assignable" do
      for mode <- [:bypass, :read_write, :read_only, :write_only, :refresh] do
        assert %Policy{mode: mode}.mode == mode
      end
    end

    test "every documented layer is assignable" do
      for layer <- [:render, :response, :all] do
        assert %Policy{layer: layer}.layer == layer
      end
    end

    test "every documented scope is assignable" do
      for scope <- [:request, :tenant, :platform] do
        assert %Policy{scope: scope}.scope == scope
      end
    end

    test "every documented sensitive value is assignable" do
      for sensitive <- [:deny, :encrypted_only] do
        assert %Policy{sensitive: sensitive}.sensitive == sensitive
      end
    end

    test "ttl and stale-while-revalidate windows accept integers" do
      policy = %Policy{ttl_ms: 5_000, stale_while_revalidate_ms: 1_000}
      assert policy.ttl_ms == 5_000
      assert policy.stale_while_revalidate_ms == 1_000
    end
  end
end
