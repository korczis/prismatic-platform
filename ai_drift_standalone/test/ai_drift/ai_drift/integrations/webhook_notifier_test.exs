defmodule AiDrift.Integrations.WebhookNotifierTest do
  use ExUnit.Case

  alias AiDrift.Integrations.WebhookNotifier

  describe "start_link/1" do
    test "starts the GenServer successfully with unique name" do
      name = :"test_webhook_#{System.unique_integer([:positive])}"

      case WebhookNotifier.start_link(name: name) do
        {:ok, pid} ->
          assert Process.alive?(pid)
          GenServer.stop(pid)

        {:error, {:already_started, pid}} ->
          # GenServer already running from application supervisor
          assert Process.alive?(pid)
      end
    end
  end

  describe "init/1" do
    test "initializes with empty webhooks and pending lists" do
      assert {:ok, state} = WebhookNotifier.init([])

      assert state.webhooks == []
      assert state.pending == []
    end
  end

  describe "notify_drift/1" do
    test "accepts drift event notification without error" do
      name = :"test_webhook_notify_#{System.unique_integer([:positive])}"

      pid =
        case WebhookNotifier.start_link(name: name) do
          {:ok, p} -> p
          {:error, {:already_started, p}} -> p
        end

      drift_event = %{
        drift_type: :content,
        severity: :high,
        confidence: 0.95,
        timestamp: DateTime.utc_now()
      }

      # Should not raise
      assert :ok = GenServer.cast(pid, {:notify, drift_event})

      # Give it time to process
      Process.sleep(50)
      assert Process.alive?(pid)
    end
  end

  describe "handle_cast {:notify, event}" do
    test "processes notification and returns noreply" do
      state = %{webhooks: [], pending: []}
      event = %{type: :drift, severity: :medium}

      assert {:noreply, ^state} = WebhookNotifier.handle_cast({:notify, event}, state)
    end

    test "processes notification with configured webhooks" do
      state = %{webhooks: ["https://example.com/webhook"], pending: []}
      event = %{type: :drift, severity: :high, data: %{score: 0.95}}

      assert {:noreply, _new_state} = WebhookNotifier.handle_cast({:notify, event}, state)
    end
  end
end
