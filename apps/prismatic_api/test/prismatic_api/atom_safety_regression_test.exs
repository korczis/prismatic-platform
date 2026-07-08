defmodule PrismaticApi.AtomSafetyRegressionTest do
  @moduledoc """
  Regression tests for issue #1425 — six bare `String.to_existing_atom/1`
  call sites that crashed the request handler with `ArgumentError -> 500`
  when given a string that had never been interned as an atom.

  This file consolidates the regression coverage for all six sites so the
  contract — "external strings never crash on atom coercion" — is enforced
  in one place. Pre-fix invocations raised; post-fix they degrade
  gracefully (typed error, nil, original key, sentinel, or whitelisted
  default).

  Every assertion exercises the **runtime behaviour** of the fixed helper
  (the private coercion functions are exposed `@doc false` precisely so the
  contract is executed, not asserted against source text). Each unknown
  string is salted with `System.unique_integer/0` to guarantee it has never
  been interned and would have crashed `to_existing_atom/1` before the fix.

  Doctrine: ZERO (no runtime crashes from external input).
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.Controllers.FallbackController
  alias PrismaticApi.DevTools.ApiExplorer
  alias PrismaticApi.GraphQL.ResolverBuilder
  alias PrismaticApi.Plugs.ParamCoercion
  alias PrismaticApi.Security.ApiKeyManager
  alias PrismaticApi.Security.RBACEnforcer

  defp never_interned(prefix), do: "#{prefix}_#{System.unique_integer([:positive])}"

  describe "ParamCoercion.coerce_to_type/2 — :atom" do
    test "returns {:error, _} for an unknown atom string instead of raising" do
      bogus = never_interned("never_existed_atom_xyz")

      assert {:error, msg} = ParamCoercion.coerce_to_type(bogus, :atom)
      assert msg =~ "existing atom"
    end

    test "still returns {:ok, atom} for a known atom string" do
      assert {:ok, :ok} = ParamCoercion.coerce_to_type("ok", :atom)
    end
  end

  describe "RBACEnforcer.permission_for_endpoint/2" do
    test "returns nil for an unknown app_name string instead of raising" do
      bogus = never_interned("app_that_does_not_exist")

      # Pre-fix: ArgumentError from String.to_existing_atom on unknown app.
      # Post-fix: nil result; contract @spec already permits nil.
      assert RBACEnforcer.permission_for_endpoint(bogus, "index") == nil
    end
  end

  describe "ResolverBuilder.to_atom/1 — GraphQL arg-key coercion" do
    test "returns the original string (no raise) for an unknown key" do
      bogus = never_interned("graphql_arg_key")

      assert ResolverBuilder.to_atom(bogus) == bogus
    end

    test "returns the interned atom for a known key string" do
      assert ResolverBuilder.to_atom("ok") == :ok
    end

    test "passes atoms through unchanged" do
      assert ResolverBuilder.to_atom(:already_atom) == :already_atom
    end
  end

  describe "FallbackController.safe_key_atom/1 — changeset interpolation keys" do
    test "returns the sentinel atom (no raise) for an unknown key" do
      bogus = never_interned("interpolation_key")

      assert FallbackController.safe_key_atom(bogus) == :__missing_interpolation_key__
    end

    test "returns the interned atom for a known key string" do
      assert FallbackController.safe_key_atom("count") == :count
    end
  end

  describe "ApiKeyManager.safe_tier/1 — DB tier coercion" do
    test "defaults to :free (no raise) for a corrupted tier string" do
      bogus = never_interned("corrupted_tier")

      assert ApiKeyManager.safe_tier(bogus) == :free
    end

    test "coerces the canonical tier strings to their atoms" do
      assert ApiKeyManager.safe_tier("free") == :free
      assert ApiKeyManager.safe_tier("pro") == :pro
      assert ApiKeyManager.safe_tier("enterprise") == :enterprise
    end

    test "passes valid tier atoms through unchanged" do
      assert ApiKeyManager.safe_tier(:enterprise) == :enterprise
    end

    # Locks the line-264 fix: safe_tier/1 must ALWAYS yield a value the
    # default_rate_limits/1 lookup can match, otherwise a corrupted tier with
    # nil rate_limits re-introduces the FunctionClauseError (#1425).
    test "always returns a tier within the canonical whitelist" do
      for input <- [never_interned("garbage"), "FREE", "", :unknown_atom, nil, 42] do
        assert ApiKeyManager.safe_tier(input) in [:free, :pro, :enterprise]
      end
    end
  end

  describe "ApiExplorer.filter_by_method/2 — HTTP method whitelist" do
    test "returns the list unchanged (no raise) for an adversarial method string" do
      bogus = never_interned("BOGUS_METHOD")
      endpoints = [%{http_method: :get, name: "a"}, %{http_method: :post, name: "b"}]

      assert ApiExplorer.filter_by_method(endpoints, bogus) == endpoints
    end

    test "filters to the matching method for a whitelisted string" do
      endpoints = [%{http_method: :get, name: "a"}, %{http_method: :post, name: "b"}]

      assert ApiExplorer.filter_by_method(endpoints, "GET") == [%{http_method: :get, name: "a"}]
    end

    test "returns the list unchanged for empty / nil filters" do
      endpoints = [%{http_method: :get, name: "a"}]

      assert ApiExplorer.filter_by_method(endpoints, "") == endpoints
      assert ApiExplorer.filter_by_method(endpoints, nil) == endpoints
    end
  end
end
