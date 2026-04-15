defmodule PrismaticWeb.Components.DD.ConfidenceLens.ProbeTest do
  @moduledoc """
  TACH mirrored-path test for `ConfidenceLens.Probe`. Full rendering
  coverage lives in `confidence_lens_test.exs`.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.DD.ConfidenceLens.Probe

  test "module is loaded" do
    assert Code.ensure_loaded?(Probe)
  end

  test "components are exported" do
    assert function_exported?(Probe, :probe_tile, 1)
    assert function_exported?(Probe, :probe_strip, 1)
  end
end
