defmodule Sparkline.Billing.PaymentIntentTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Sparkline.Billing.PaymentIntent)
  end
end
