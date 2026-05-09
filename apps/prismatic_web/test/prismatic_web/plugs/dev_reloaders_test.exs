defmodule PrismaticWeb.Plugs.DevReloadersTest do
  @moduledoc """
  Smoke tests for PrismaticWeb.Plugs.DevReloaders.

  Runtime wrapper plug that short-circuits CodeReloader / LiveReloader /
  CheckRepoStatus when DISABLE_DEV_RELOADERS=1. Used by `mix
  performance.check` to measure production-equivalent latency without
  the 215ms-per-request dev-reloader overhead.

  See B2 commit body for full diagnosis (Phoenix.CodeReloader.reload!
  warm p50 = 215ms, telemetry-blind because Plug.Telemetry mounts
  AFTER it in the pipeline).
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Plugs.DevReloaders

  test "plug module loads and exposes init/1 + call/2 callbacks" do
    assert Code.ensure_loaded?(DevReloaders)
    assert function_exported?(DevReloaders, :init, 1)
    assert function_exported?(DevReloaders, :call, 2)
  end

  test "init/1 accepts an empty options keyword list" do
    assert DevReloaders.init([]) == []
  end
end
