defmodule Sparkline.Billing.SubscriptionRepositoryTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Sparkline.Billing.SubscriptionRepository)
  end
end
