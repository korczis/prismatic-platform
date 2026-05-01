defmodule PrismaticCer.Monitoring.RegistryPollerTest do
  @moduledoc """
  TACH structural mirror — behavioral coverage lives in
  `PrismaticCer.Monitoring.MonitoringSystemTest` (monitoring_system_test.exs)
  which exercises RegistryPoller polling, backoff, and change detection.
  """

  use ExUnit.Case, async: true

  test "module loads" do
    assert Code.ensure_loaded?(PrismaticCer.Monitoring.RegistryPoller)
  end
end
