defmodule Sparkline.Billing.Providers.LemonSqueezyTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Sparkline.Billing.Providers.LemonSqueezy)
  end
end
