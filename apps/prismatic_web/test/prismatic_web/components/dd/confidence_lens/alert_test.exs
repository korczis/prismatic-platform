defmodule PrismaticWeb.Components.DD.ConfidenceLens.AlertTest do
  @moduledoc """
  TACH mirrored-path test for `ConfidenceLens.Alert`. Full rendering
  coverage lives in `confidence_lens_test.exs`.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.DD.ConfidenceLens.Alert

  test "module is loaded" do
    assert Code.ensure_loaded?(Alert)
  end

  test "components are exported" do
    assert function_exported?(Alert, :alert_pill, 1)
    assert function_exported?(Alert, :alert_strip, 1)
  end
end
