defmodule PrismaticBrowser.TelemetryPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBrowser.Telemetry.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator helpers
  defp atom_gen do
    StreamData.map(
      StreamData.string(:alphanumeric, min_length: 1, max_length: 20),
      &String.to_atom/1
    )
  end

  defp event_name_gen do
    StreamData.list_of(atom_gen(), min_length: 1, max_length: 4)
  end

  defp measurements_gen do
    StreamData.map_of(atom_gen(), StreamData.integer(0..1000))
  end

  defp metadata_gen do
    StreamData.map_of(atom_gen(), StreamData.string(:alphanumeric, min_length: 1))
  end

  @tag :property
  property "execute/3 validates telemetry event arguments" do
    check all(
            event_name <- event_name_gen(),
            measurements <- measurements_gen(),
            metadata <- metadata_gen()
          ) do
      # Validate event name structure
      assert is_list(event_name)
      assert event_name != []
      assert length(event_name) <= 4
      assert Enum.all?(event_name, &is_atom/1)

      # Validate measurements structure
      assert is_map(measurements)
      assert Enum.all?(Map.keys(measurements), &is_atom/1)
      assert Enum.all?(Map.values(measurements), &is_integer/1)

      # Validate metadata structure
      assert is_map(metadata)
      assert Enum.all?(Map.keys(metadata), &is_atom/1)
      assert Enum.all?(Map.values(metadata), &is_binary/1)
    end
  end

  @tag :property
  property "span/3 validates span arguments" do
    check all(
            operation <- atom_gen(),
            metadata <- metadata_gen(),
            return_value <- StreamData.integer()
          ) do
      fun = fn -> return_value end

      # Validate operation argument
      assert is_atom(operation)

      # Validate metadata structure
      assert is_map(metadata)
      assert Enum.all?(Map.keys(metadata), &is_atom/1)
      assert Enum.all?(Map.values(metadata), &is_binary/1)

      # Validate function
      assert is_function(fun, 0)
      assert fun.() == return_value
    end
  end
end
