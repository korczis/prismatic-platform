defmodule Prismatic.Mycelium.BootstrapTest do
  @moduledoc """
  Regression spec for `Prismatic.Mycelium.Bootstrap.ensure_telemetry_handlers/0`.

  ## What this test pins

  When `mix mycelialize` (and any other cold-start Mix task that calls
  `Mycelium.Bootstrap.ensure_started/0`) runs without the Phoenix application
  having booted, the `:telemetry` OTP application's named gen_server
  `:telemetry_handler_table` is not yet running. `:telemetry.attach/4` and
  `:telemetry.list_handlers/1` both delegate to that gen_server via
  `:gen_server.call/2`, which exits (not raises) with `:noproc` when the
  process is missing.

  Before this fix:
      ** (exit) exited in: :gen_server.call(:telemetry_handler_table,
            {:insert, :mycelium_propagation_start, ...})
          ** (EXIT) no process: the process is not alive

  The bug: the existing `rescue` clause caught exceptions but not `:exit`s,
  so the crash propagated out of the Mix task.

  The fix: (a) call `Application.ensure_all_started(:telemetry)` before the
  first attach, (b) add a `catch :exit, reason ->` clause as
  defense-in-depth.

  ## Why a unit test instead of a script

  Running the bug repro requires a fresh BEAM with `:telemetry` not started,
  which is hard to arrange inside an existing test suite (the test runner
  starts most apps eagerly). We assert the safety properties at the function
  level: the function never returns anything other than `:ok`, and re-entry
  is safe even when telemetry handlers are already attached.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Bootstrap

  describe "ensure_started/0 telemetry resilience" do
    test "always returns :ok regardless of telemetry app state" do
      # Sanity: in this test environment :telemetry is started, so the happy
      # path through ensure_telemetry_handlers/0 must succeed.
      assert :ok = Bootstrap.ensure_started()
    end

    test "is idempotent — can be called multiple times without raising or exiting" do
      # Second invocation hits the "already-attached" branch in
      # ensure_telemetry_handlers/0.  This proves the existing-handler check
      # works without producing duplicates that would crash :telemetry.attach.
      assert :ok = Bootstrap.ensure_started()
      assert :ok = Bootstrap.ensure_started()
      assert :ok = Bootstrap.ensure_started()
    end
  end

  describe "telemetry handler attachment idempotence" do
    test "re-attaching after handlers exist does not raise or exit" do
      # First call attaches handlers
      :ok = Bootstrap.ensure_started()

      # Second call must skip already-attached handlers (no
      # :already_exists error from :telemetry.attach).
      assert :ok = Bootstrap.ensure_started()

      # All four mycelium telemetry events should have at least one handler.
      events = [
        [:prismatic, :mycelium, :propagation, :start],
        [:prismatic, :mycelium, :propagation, :stop],
        [:prismatic, :mycelium, :evolution, :complete],
        [:prismatic, :mycelium, :health, :check]
      ]

      for event <- events do
        handlers = :telemetry.list_handlers(event)

        mycelium_handlers =
          Enum.filter(handlers, fn h ->
            h.id |> to_string() |> String.starts_with?("mycelium_")
          end)

        assert mycelium_handlers != [],
               "Expected at least one mycelium handler on event #{inspect(event)}, got: #{inspect(handlers)}"
      end
    end
  end
end
