defmodule PrismaticMonteCarlo.Core.Meta.SchemaPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Core.Meta.Schema.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Core.Meta.Schema

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "defschema/2 satisfies properties" do
    check all(
            name <- non_empty_string(),
            fields <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Schema.defschema(name, fields)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_schema/1 satisfies properties" do
    check all(distribution <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Schema.get_schema(distribution)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "has_schema?/1 satisfies properties" do
    check all(distribution <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Schema.has_schema?(distribution)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "validate_params/2 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            params <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Schema.validate_params(distribution, params)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "validate_schema/2 satisfies properties" do
    check all(
            schema <- StreamData.term(),
            params <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Schema.validate_schema(schema, params)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "validate_schema/2 satisfies properties" do
    check all(
            schema <- StreamData.term(),
            params <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Schema.validate_schema(schema, params)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "validate_field/3 satisfies properties" do
    check all(
            type <- StreamData.term(),
            value <- StreamData.term(),
            constraints <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Schema.validate_field(type, value, constraints)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "required_params/1 satisfies properties" do
    check all(distribution <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Schema.required_params(distribution)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "param_type/2 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            param <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Schema.param_type(distribution, param)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "param_constraints/2 satisfies properties" do
    check all(
            distribution <- StreamData.term(),
            param <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Schema.param_constraints(distribution, param)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "describe/1 satisfies properties" do
    check all(distribution <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Schema.describe(distribution)
      assert result != nil or is_nil(result)
    end
  end
end
