defmodule Hawkeye.Billing.EnrichmentUsageTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Hawkeye.Billing.EnrichmentUsage)
  end
end
