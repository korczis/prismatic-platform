defmodule PrismaticWeb.Components.DD.ConfidenceLens.DriftTest do
  @moduledoc """
  TACH mirrored-path test for `ConfidenceLens.Drift`. Full rendering
  coverage lives in `confidence_lens_test.exs`.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.DD.ConfidenceLens.Drift

  test "module is loaded" do
    assert Code.ensure_loaded?(Drift)
  end

  test "components are exported" do
    assert function_exported?(Drift, :drift_panel, 1)
    assert function_exported?(Drift, :drift_pair, 1)
  end
end
