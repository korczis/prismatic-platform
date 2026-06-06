defmodule PrismaticWeb.Plugs.DevReloaders do
  @moduledoc """
  Runtime wrapper around dev-only reloader plugs (Phoenix.CodeReloader,
  Phoenix.LiveReloader, Phoenix.Ecto.CheckRepoStatus).

  Why this exists: those three plugs are compiled into the endpoint
  pipeline by Phoenix when `code_reloading?` is true (dev only). They
  contribute the dominant per-request cost in dev mode — eprof
  measurement (2026-05-08, `tools/profile_plugs.exs`) shows
  `Phoenix.CodeReloader.reload!` alone adds ~215 ms per dispatch
  (synchronous `GenServer.call` walking the 32 698-LOC `:reloadable_apps`
  source tree on every request), plus ~8 ms from `CheckRepoStatus`
  (`Path.wildcard` over 104 migration files).

  In normal `iex -S mix phx.server` development we WANT these plugs
  active — that's how hot reload happens. But for benchmark / perf-check
  runs (which invoke `Phoenix.ConnTest.dispatch/4` to measure pure
  application render cost), this dev infrastructure is noise: it
  inflates measurements by 3–5× and obscures real application
  performance regressions.

  The `plug` macro adds plugs to the pipeline at COMPILE time, so a
  compile-time `unless System.get_env(...)` check is fixed at endpoint
  compile time and ignored at request time. This wrapper turns the
  decision into a runtime check — `mix performance.check` sets
  `DISABLE_DEV_RELOADERS=1` before `Mix.Task.run("app.start")`, and
  every dispatch then short-circuits these three plugs.

  Production safety: this module is only mounted inside the
  `if code_reloading?` block in `endpoint.ex`, which compiles to dead
  code in `:prod`. The wrapper has zero production footprint.

  Set `DISABLE_DEV_RELOADERS=1` to skip; unset/anything-else preserves
  full live-reload behaviour.
  """

  @behaviour Plug

  @impl true
  def init(_opts) do
    base_opts = %{
      code_reloader: Phoenix.CodeReloader.init(recompile_on_change: [:deps, :force_deps]),
      check_repo: Phoenix.Ecto.CheckRepoStatus.init(otp_app: :prismatic_web)
    }

    # Only initialize live_reloader if the module is available (dev environment)
    if Code.ensure_loaded?(Phoenix.LiveReloader) do
      Map.put(base_opts, :live_reloader, apply(Phoenix.LiveReloader, :init, [[]]))
    else
      Map.put(base_opts, :live_reloader, nil)
    end
  end

  @impl true
  def call(conn, opts) do
    if disabled?() do
      conn
    else
      conn
      |> Phoenix.CodeReloader.call(opts.code_reloader)
      |> maybe_call_live_reloader(opts.live_reloader)
      |> Phoenix.Ecto.CheckRepoStatus.call(opts.check_repo)
    end
  end

  defp maybe_call_live_reloader(conn, nil), do: conn

  defp maybe_call_live_reloader(conn, live_reloader_opts) do
    if Code.ensure_loaded?(Phoenix.LiveReloader) do
      apply(Phoenix.LiveReloader, :call, [conn, live_reloader_opts])
    else
      conn
    end
  end

  defp disabled? do
    System.get_env("DISABLE_DEV_RELOADERS") == "1"
  end
end
