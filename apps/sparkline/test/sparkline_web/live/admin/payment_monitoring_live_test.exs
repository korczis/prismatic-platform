defmodule SparklineWeb.Admin.PaymentMonitoringLiveTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(SparklineWeb.Admin.PaymentMonitoringLive)
  end
end
