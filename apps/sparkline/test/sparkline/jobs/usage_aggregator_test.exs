defmodule Sparkline.Jobs.UsageAggregatorTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Sparkline.Jobs.UsageAggregator)
  end
end
