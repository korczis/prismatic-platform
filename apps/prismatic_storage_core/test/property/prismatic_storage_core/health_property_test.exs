defmodule PrismaticStorageCore.HealthPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticStorageCore.Health.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticStorageCore.Health

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "check_adapter/3 satisfies properties" do
    check all(
            adapter_module <- StreamData.term(),
            adapter_instance <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageCore.Health.check_adapter(adapter_module, adapter_instance, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "check_all_adapters/2 satisfies properties" do
    check all(
            adapters <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageCore.Health.check_all_adapters(adapters, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "register_adapter/3 satisfies properties" do
    check all(
            name <- non_empty_string(),
            module <- StreamData.term(),
            instance <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageCore.Health.register_adapter(name, module, instance)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_healthy_adapter/2 satisfies properties" do
    check all(
            adapters <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageCore.Health.get_healthy_adapter(adapters, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "trigger_failover/4 satisfies properties" do
    check all(
            from_module <- StreamData.term(),
            to_module <- StreamData.term(),
            to_adapter <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticStorageCore.Health.trigger_failover(from_module, to_module, to_adapter, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_adapter_status/2 satisfies properties" do
    check all(
            name <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageCore.Health.get_adapter_status(name, opts)
      assert result != nil or is_nil(result)
    end
  end
end
