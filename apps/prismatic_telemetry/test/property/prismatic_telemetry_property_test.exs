defmodule PrismaticTelemetryPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticTelemetry.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator helpers

  # Generates a valid event_name: a non-empty list of atoms like [:prismatic, :test]
  defp event_name_gen do
    StreamData.list_of(
      StreamData.member_of([:prismatic, :test, :event, :metric, :request, :response]),
      min_length: 1,
      max_length: 4
    )
  end

  # Generates a valid metadata map with string/atom keys and simple values
  defp metadata_gen do
    StreamData.map_of(
      StreamData.atom(:alphanumeric),
      StreamData.one_of([
        StreamData.integer(),
        StreamData.string(:alphanumeric, min_length: 0, max_length: 20),
        StreamData.boolean(),
        StreamData.atom(:alphanumeric)
      ]),
      max_length: 5
    )
  end

  # Generates a valid measurements map with numeric values
  defp measurements_gen do
    StreamData.map_of(
      StreamData.atom(:alphanumeric),
      StreamData.integer(),
      max_length: 5
    )
  end

  @tag :property
  property "emit/3 satisfies properties" do
    check all event_name <- event_name_gen(),
            measurements <- measurements_gen(),
            metadata <- metadata_gen() do
      result = PrismaticTelemetry.emit(event_name, measurements, metadata)
      assert result == :ok
    end
  end

  @tag :property
  property "counter/3 satisfies properties" do
    check all event_name <- event_name_gen(),
            value <- StreamData.positive_integer(),
            metadata <- metadata_gen() do
      result = PrismaticTelemetry.counter(event_name, value, metadata)
      assert result == :ok
    end
  end

  @tag :property
  property "timing/3 satisfies properties" do
    check all event_name <- event_name_gen(),
            duration_ms <- StreamData.positive_integer(),
            metadata <- metadata_gen() do
      result = PrismaticTelemetry.timing(event_name, duration_ms, metadata)
      assert result == :ok
    end
  end

  @tag :property
  property "gauge/3 satisfies properties" do
    check all event_name <- event_name_gen(),
            value <- StreamData.one_of([StreamData.integer(), StreamData.float()]),
            metadata <- metadata_gen() do
      result = PrismaticTelemetry.gauge(event_name, value, metadata)
      assert result == :ok
    end
  end

  @tag :property
  property "measure/3 satisfies properties" do
    check all event_name <- event_name_gen(),
            metadata <- metadata_gen(),
            return_value <- StreamData.integer() do
      result = PrismaticTelemetry.measure(event_name, metadata, fn -> return_value end)
      assert result == return_value
    end
  end
end
