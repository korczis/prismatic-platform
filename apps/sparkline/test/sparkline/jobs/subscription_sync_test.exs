defmodule Sparkline.Jobs.SubscriptionSyncTest do
  @moduledoc """
  Tests for SubscriptionSync GenServer resilience.

  Regression: SubscriptionSync crashed on DBConnection.ConnectionError
  when Sparkline.Repo had no database available, taking down the process
  and flooding logs with nxdomain errors on restart.
  """
  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias Sparkline.Jobs.SubscriptionSync

  test "module loaded" do
    assert Code.ensure_loaded?(SubscriptionSync)
  end

  describe "handle_info(:sync, state) resilience" do
    test "GenServer survives :sync message without crashing" do
      # SubscriptionSync is started by the application supervisor.
      # If it's running, test that sending :sync doesn't crash it.
      # If it's not running (no DB in test), start our own instance.
      pid =
        case Process.whereis(SubscriptionSync) do
          nil ->
            {:ok, p} = SubscriptionSync.start_link([])
            p

          existing ->
            existing
        end

      assert Process.alive?(pid)

      log =
        capture_log(fn ->
          send(pid, :sync)
          Process.sleep(200)
        end)

      assert Process.alive?(pid),
             "SubscriptionSync crashed on :sync - regression: must handle DB errors gracefully. Log: #{log}"
    end
  end

  describe "sync_now/0 resilience" do
    test "sync_now does not crash the GenServer" do
      pid =
        case Process.whereis(SubscriptionSync) do
          nil ->
            {:ok, p} = SubscriptionSync.start_link([])
            p

          existing ->
            existing
        end

      log =
        capture_log(fn ->
          SubscriptionSync.sync_now()
          Process.sleep(200)
        end)

      assert Process.alive?(pid),
             "SubscriptionSync crashed on sync_now - regression: must handle DB errors. Log: #{log}"
    end
  end
end
