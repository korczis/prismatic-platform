defmodule Sparkline.BillingTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Sparkline.Billing)
  end
end
