defmodule PrismaticWeb.Live.Osint.InvestigationLiveTest do
  @moduledoc """
  Smoke tests for PrismaticWeb.Live.Osint.InvestigationLive.

  This LiveView module was hardened in B5 — mount/3 now uses
  connected?(socket) gate to defer heavy I/O until after WebSocket
  upgrade.
  """

  use ExUnit.Case, async: true

  test "LiveView module loads and exposes mount/3 callback" do
    assert Code.ensure_loaded?(PrismaticWeb.Live.Osint.InvestigationLive)
    assert function_exported?(PrismaticWeb.Live.Osint.InvestigationLive, :mount, 3)
  end
end
