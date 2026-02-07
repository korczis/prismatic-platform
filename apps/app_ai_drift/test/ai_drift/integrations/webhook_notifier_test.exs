defmodule AppAiDrift.Integrations.WebhookNotifierTest do
  use AppAiDrift.DataCase, async: false
  import ExUnit.CaptureLog

  alias AppAiDrift.Integrations.WebhookNotifier
  alias AppAiDrift.Schemas.WebhookDelivery
  alias AppAiDrift.Repo

  setup do
    # Ensure WebhookNotifier is started with a unique name for this test
    name = :"test_webhook_#{System.unique_integer([:positive])}"

    case start_supervised({WebhookNotifier, name: name}) do
      {:ok, pid} ->
        {:ok, %{notifier: name, pid: pid}}

      {:error, {:already_started, _pid}} ->
        # Use the global one if it's already started
        {:ok, %{notifier: WebhookNotifier, pid: Process.whereis(WebhookNotifier)}}
    end
  end

  describe "send_notification/3" do
    @tag :integration
    test "successfully delivers webhook to mock endpoint", %{notifier: notifier} do
      # Use Bypass for HTTP mocking
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "POST", "/webhook", fn conn ->
        assert Plug.Conn.get_req_header(conn, "content-type") == ["application/json"]
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        assert Jason.decode!(body)["event"] == "test"

        Plug.Conn.resp(conn, 200, Jason.encode!(%{status: "ok"}))
      end)

      webhook_url = "http://localhost:#{bypass.port}/webhook"
      notification_data = %{event: "test", data: %{value: 123}}

      # Send notification
      assert {:ok, result} =
               WebhookNotifier.send_notification(
                 webhook_url,
                 notification_data
               )

      assert result.status == 200
      assert result.url == webhook_url
      assert result.delivery_id

      # Verify database persistence
      delivery = Repo.get!(WebhookDelivery, result.delivery_id)
      assert delivery.webhook_url == webhook_url
      assert delivery.status == "sent"
      assert delivery.response_code == 200
      assert delivery.attempts == 0
      assert delivery.delivered_at
    end

    @tag :integration
    test "handles HTTP error response and schedules retry", %{notifier: notifier} do
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "POST", "/webhook", fn conn ->
        Plug.Conn.resp(conn, 500, "Internal Server Error")
      end)

      webhook_url = "http://localhost:#{bypass.port}/webhook"
      notification_data = %{event: "error_test"}

      assert {:error, {:retrying, message}} =
               WebhookNotifier.send_notification(
                 webhook_url,
                 notification_data
               )

      assert message =~ "HTTP 500"

      # Check database record shows retry status
      [delivery] = Repo.all(WebhookDelivery)
      assert delivery.status == "retrying"
      assert delivery.attempts == 1
      assert delivery.last_error =~ "500"
      assert delivery.retry_after
    end

    test "marks as failed after max retries" do
      # Create a delivery that has already attempted max retries
      {:ok, delivery} =
        Repo.insert(
          WebhookDelivery.changeset(%WebhookDelivery{}, %{
            webhook_url: "http://localhost:9999/webhook",
            payload: %{test: "data"},
            status: "retrying",
            # Already at max
            attempts: 3
          })
        )

      # Simulate the final failure by updating the delivery
      updated_delivery = WebhookDelivery.failure_changeset(delivery, "Max retries exceeded")
      {:ok, final_delivery} = Repo.update(updated_delivery)

      assert final_delivery.status == "failed"
      assert final_delivery.attempts == 4
    end
  end

  describe "webhook management" do
    test "add and remove webhooks", %{notifier: notifier} do
      url1 = "http://example.com/webhook1"
      url2 = "http://example.com/webhook2"

      # Use the actual module if notifier is WebhookNotifier
      module =
        if is_atom(notifier) and notifier != WebhookNotifier do
          # It's a named GenServer, use the global module
          WebhookNotifier
        else
          notifier
        end

      assert :ok = GenServer.call(module, {:add_webhook, url1})
      assert :ok = GenServer.call(module, {:add_webhook, url2})
      assert {:ok, webhooks} = GenServer.call(module, :list_webhooks)
      assert url1 in webhooks
      assert url2 in webhooks

      assert :ok = GenServer.call(module, {:remove_webhook, url1})
      assert {:ok, webhooks} = GenServer.call(module, :list_webhooks)
      refute url1 in webhooks
      assert url2 in webhooks
    end

    test "prevents duplicate webhooks", %{notifier: notifier} do
      url = "http://example.com/webhook"

      module =
        if is_atom(notifier) and notifier != WebhookNotifier do
          WebhookNotifier
        else
          notifier
        end

      assert :ok = GenServer.call(module, {:add_webhook, url})
      # Adding again
      assert :ok = GenServer.call(module, {:add_webhook, url})
      assert {:ok, webhooks} = GenServer.call(module, :list_webhooks)

      # Should only appear once
      assert Enum.count(webhooks, &(&1 == url)) == 1
    end
  end

  describe "notify_drift/1" do
    @tag :integration
    test "sends notifications to all configured webhooks", %{notifier: notifier} do
      bypass1 = Bypass.open()
      bypass2 = Bypass.open()

      # Set up expectations
      Bypass.expect(bypass1, "POST", "/", fn conn ->
        Plug.Conn.resp(conn, 200, "OK")
      end)

      Bypass.expect(bypass2, "POST", "/", fn conn ->
        Plug.Conn.resp(conn, 200, "OK")
      end)

      module =
        if is_atom(notifier) and notifier != WebhookNotifier do
          WebhookNotifier
        else
          notifier
        end

      # Add multiple webhooks
      GenServer.call(module, {:add_webhook, "http://localhost:#{bypass1.port}/"})
      GenServer.call(module, {:add_webhook, "http://localhost:#{bypass2.port}/"})

      drift_event = %{
        type: "drift_detected",
        severity: "high",
        system_id: "test-system"
      }

      # This is async, so we capture logs to verify
      log =
        capture_log(fn ->
          GenServer.cast(module, {:notify, drift_event})
          # Wait a bit for async tasks
          Process.sleep(200)
        end)

      # Should have attempted to notify both webhooks
      assert log =~ "Successfully delivered webhook" or log =~ "Sending webhook"
    end
  end

  describe "retry mechanism" do
    test "records retry information correctly" do
      {:ok, delivery} =
        Repo.insert(
          WebhookDelivery.changeset(%WebhookDelivery{}, %{
            webhook_url: "http://retry.com/webhook",
            payload: %{test: "retry"},
            status: "retrying",
            attempts: 1
          })
        )

      # Update with retry after time
      retry_time = DateTime.add(DateTime.utc_now(), 2, :second)

      changeset =
        WebhookDelivery.changeset(delivery, %{
          retry_after: retry_time
        })

      {:ok, updated_delivery} = Repo.update(changeset)

      assert updated_delivery.status == "retrying"
      assert updated_delivery.retry_after
      assert DateTime.compare(updated_delivery.retry_after, DateTime.utc_now()) == :gt
    end
  end
end
