defmodule Prismatic.AnalyticsTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.Analytics)
  end
end
