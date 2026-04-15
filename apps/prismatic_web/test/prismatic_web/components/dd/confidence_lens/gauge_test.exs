defmodule PrismaticWeb.Components.DD.ConfidenceLens.GaugeTest do
  @moduledoc """
  TACH mirrored-path test for `ConfidenceLens.Gauge`. Full rendering
  coverage lives in `confidence_lens_test.exs`.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.DD.ConfidenceLens.Gauge

  test "module is loaded" do
    assert Code.ensure_loaded?(Gauge)
  end

  test "confidence_gauge/1 is exported" do
    assert function_exported?(Gauge, :confidence_gauge, 1)
  end
end
