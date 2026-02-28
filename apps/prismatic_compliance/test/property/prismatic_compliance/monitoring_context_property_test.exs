defmodule PrismaticCompliance.MonitoringContextPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCompliance.MonitoringContext.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCompliance.MonitoringContext

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "register_adapter/3 satisfies properties" do
    check all server <- StreamData.term(),
            adapter_id <- StreamData.atom(:alphanumeric),
            adapter_module <- StreamData.atom(:alphanumeric) do
      # Type preservation: function returns without crashing
      # Note: This will fail without a valid GenServer, but we're testing type preservation
      result = MonitoringContext.register_adapter(server, adapter_id, adapter_module)
      assert {:error, _} = result or match?(:ok, result)
    end
  end

  @tag :property
  property "unregister_adapter/2 satisfies properties" do
    check all server <- StreamData.term(),
            adapter_id <- StreamData.atom(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = MonitoringContext.unregister_adapter(server, adapter_id)
      assert {:error, _} = result or match?(:ok, result)
    end
  end

  @tag :property
  property "get_health/1 satisfies properties" do
    check all server <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = MonitoringContext.get_health(server)
      assert {:error, _} = result or match?({:ok, _}, result)
    end
  end

  @tag :property
  property "get_health_history/2 satisfies properties" do
    check all server <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = MonitoringContext.get_health_history(server, opts)
      assert {:error, _} = result or match?({:ok, _}, result)
    end
  end

  @tag :property
  property "force_health_check/1 satisfies properties" do
    check all server <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = MonitoringContext.force_health_check(server)
      assert {:error, _} = result or match?({:ok, _}, result)
    end
  end

  @tag :property
  property "list_adapters/1 satisfies properties" do
    check all server <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = MonitoringContext.list_adapters(server)
      assert {:error, _} = result or match?({:ok, _}, result)
    end
  end
end
