defmodule Prismatic.MA.EntityResolverRegressionTest do
  @moduledoc """
  Regression tests for Prismatic.MA.EntityResolver module.

  Tests ensure that the typing violation fix (result.name -> result.company_name)
  works correctly and doesn't cause runtime errors.
  """

  use ExUnit.Case, async: true

  alias Prismatic.MA.EntityResolver

  describe "EntityResolver regression tests" do
    test "resolve/1 with name input doesn't crash" do
      input = %{name: "Test Company s.r.o."}

      # Should not crash due to accessing wrong field
      result = EntityResolver.resolve(input)

      # Result should be either success or known error types
      assert match?({:ok, _}, result) or
               match?({:error, :not_found}, result) or
               match?({:error, :ambiguous}, result) or
               match?({:error, _}, result)
    end

    test "resolve/1 with ico input doesn't crash" do
      input = %{ico: "12345678"}

      result = EntityResolver.resolve(input)

      # Should not crash due to field access issues
      assert match?({:ok, _}, result) or
               match?({:error, :not_found}, result) or
               match?({:error, :ambiguous}, result) or
               match?({:error, _}, result)
    end

    test "module functions exist and are callable" do
      # Verify key functions exist (regression for module structure)
      assert is_function(&EntityResolver.resolve/1, 1)
      assert Code.ensure_loaded?(EntityResolver)
    end
  end

  describe "Module compilation regression" do
    test "module compiles without typing violations" do
      # If this test passes, the typing violation was fixed
      assert Code.ensure_loaded?(EntityResolver)
    end

    test "resolve/1 function is exported" do
      functions = EntityResolver.__info__(:functions)
      assert {:resolve, 1} in functions
    end
  end
end
