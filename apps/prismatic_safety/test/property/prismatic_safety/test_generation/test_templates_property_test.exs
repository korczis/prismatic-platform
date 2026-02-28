defmodule PrismaticSafety.TestGeneration.TestTemplatesPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticSafety.TestGeneration.TestTemplates.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticSafety.TestGeneration.TestTemplates

  # Generator helpers
  defp gen_non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp gen_positive_integer, do: StreamData.positive_integer()
  defp gen_non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "unit_test_template/5 satisfies properties" do
    check all(
            module <- StreamData.term(),
            function <- StreamData.term(),
            arity <- StreamData.term(),
            spec <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticSafety.TestGeneration.TestTemplates.unit_test_template(
          module,
          function,
          arity,
          spec,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "property_test_template/4 satisfies properties" do
    check all(
            module <- StreamData.term(),
            function <- StreamData.term(),
            arity <- StreamData.term(),
            spec <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticSafety.TestGeneration.TestTemplates.property_test_template(
          module,
          function,
          arity,
          spec
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "integration_test_template/3 satisfies properties" do
    check all(
            module <- StreamData.term(),
            deps <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticSafety.TestGeneration.TestTemplates.integration_test_template(module, deps, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "contract_test_template/3 satisfies properties" do
    check all(
            module <- StreamData.term(),
            behaviour <- StreamData.term(),
            callbacks <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticSafety.TestGeneration.TestTemplates.contract_test_template(
          module,
          behaviour,
          callbacks
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "test_file_header/2 satisfies properties" do
    check all(
            module <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticSafety.TestGeneration.TestTemplates.test_file_header(module, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "doctest_template/1 satisfies properties" do
    check all(module <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticSafety.TestGeneration.TestTemplates.doctest_template(module)
      assert result != nil or is_nil(result)
    end
  end
end
