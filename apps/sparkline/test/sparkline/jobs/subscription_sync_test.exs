defmodule Sparkline.Jobs.SubscriptionSyncTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Sparkline.Jobs.SubscriptionSync)
  end
end
