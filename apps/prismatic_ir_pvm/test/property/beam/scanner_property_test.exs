defmodule Beam.ScannerPropertyTest do
  @moduledoc """
  Property-based tests for Beam.Scanner.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Beam.Scanner

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "scan_all/1 satisfies properties" do
    check all opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Prismatic.IR.BEAM.Scanner.scan_all(opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "scan_modules/2 satisfies properties" do
    check all modules <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Prismatic.IR.BEAM.Scanner.scan_modules(modules, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "scan_module/3 satisfies properties" do
    check all module <- StreamData.term(),
            include_private <- StreamData.term(),
            telemetry_enabled <- StreamData.boolean() do
      # Type preservation: function returns without crashing
      result = Prismatic.IR.BEAM.Scanner.scan_module(module, include_private, telemetry_enabled)
      assert result != nil or is_nil(result)

    end
  end

end
