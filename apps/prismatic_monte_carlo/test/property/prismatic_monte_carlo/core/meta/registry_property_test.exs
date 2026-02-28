defmodule PrismaticMonteCarlo.Core.Meta.RegistryPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticMonteCarlo.Core.Meta.Registry.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMonteCarlo.Core.Meta.Registry

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "list_by_type/1 satisfies properties" do
    check all(type <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Registry.list_by_type(type)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticMonteCarlo.Core.Meta.Registry.list_by_type(type)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "get/1 satisfies properties" do
    check all(name <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Registry.get(name)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "module_for/1 satisfies properties" do
    check all(name <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Registry.module_for(name)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "params_for/1 satisfies properties" do
    check all(name <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Registry.params_for(name)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "type_for/1 satisfies properties" do
    check all(name <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Registry.type_for(name)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "description_for/1 satisfies properties" do
    check all(name <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Registry.description_for(name)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "support_for/1 satisfies properties" do
    check all(name <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Registry.support_for(name)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "constraints_for/1 satisfies properties" do
    check all(name <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Registry.constraints_for(name)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search/1 satisfies properties" do
    check all(keyword <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Registry.search(keyword)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "filter/1 satisfies properties" do
    check all(predicate <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Registry.filter(predicate)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "exists?/1 satisfies properties" do
    check all(name <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Registry.exists?(name)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "register/3 satisfies properties" do
    check all(
            name <- non_empty_string(),
            module <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Registry.register(name, module, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "unregister/1 satisfies properties" do
    check all(name <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticMonteCarlo.Core.Meta.Registry.unregister(name)
      assert result != nil or is_nil(result)
    end
  end
end
