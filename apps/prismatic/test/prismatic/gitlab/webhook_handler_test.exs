# TACH:GENERATED - Test coverage for webhook_handler.ex
defmodule Prismatic.Gitlab.WebhookHandlerTest do
  use ExUnit.Case, async: true

  alias Prismatic.GitLab.WebhookHandler

  @moduletag :unit

  @push_payload %{"object_kind" => "push"}
  # extract_client_ip/1 runs unconditionally (before ip_validation_enabled is
  # consulted), so every request needs a parseable IP header regardless of
  # whether IP-range validation itself is enabled.
  @client_ip_header %{"x-forwarded-for" => "127.0.0.1"}

  describe "validate_webhook_signature/3" do
    test "uses constant-time comparison for webhook token" do
      # Regression test: timing attack fix (== → Plug.Crypto.secure_compare)
      # The handler must use Plug.Crypto.secure_compare/2, not ==
      source = File.read!("lib/prismatic/gitlab/webhook_handler.ex")
      assert source =~ "Plug.Crypto.secure_compare"
      refute source =~ ~r/received_token\s*==\s*state\.webhook_secret/
    end
  end

  # Regression test for P1 finding: "GitLab webhook handler accepts every
  # unsigned webhook". Root cause: when no webhook_secret was configured
  # (the default, since no caller ever passed one), validate_webhook_signature/3
  # unconditionally returned :ok, so ANY POST with any (or no) X-Gitlab-Token
  # header was processed as a genuine GitLab event. Fixed by failing CLOSED:
  # missing/blank secret now rejects every webhook instead of accepting it.
  describe "process_webhook/2 token verification (secret configured)" do
    setup do
      secret = "regression-secret-#{System.unique_integer([:positive])}"

      {:ok, pid} =
        WebhookHandler.start_link(webhook_secret: secret, ip_validation: false)

      on_exit(fn -> stop_if_alive(pid) end)

      %{secret: secret}
    end

    test "rejects a request with no X-Gitlab-Token header" do
      assert {:error, :missing_signature} =
               WebhookHandler.process_webhook(@push_payload, @client_ip_header)
    end

    test "rejects a request with the wrong token", %{secret: secret} do
      headers = Map.put(@client_ip_header, "x-gitlab-token", "wrong-" <> secret)

      assert {:error, :invalid_signature} =
               WebhookHandler.process_webhook(@push_payload, headers)
    end

    test "accepts a request with the correct token", %{secret: secret} do
      headers = Map.put(@client_ip_header, "x-gitlab-token", secret)

      assert {:ok, event} = WebhookHandler.process_webhook(@push_payload, headers)
      assert event.object_kind == "push"
    end
  end

  describe "process_webhook/2 fails closed when no secret is configured" do
    setup do
      {:ok, pid} = WebhookHandler.start_link(ip_validation: false)
      on_exit(fn -> stop_if_alive(pid) end)
      :ok
    end

    test "rejects a request even with no token when no secret is configured" do
      assert {:error, :webhook_secret_not_configured} =
               WebhookHandler.process_webhook(@push_payload, @client_ip_header)
    end

    test "rejects a request even if a token header happens to be present" do
      headers = Map.put(@client_ip_header, "x-gitlab-token", "anything-at-all")

      assert {:error, :webhook_secret_not_configured} =
               WebhookHandler.process_webhook(@push_payload, headers)
    end
  end

  describe "process_webhook/2 fails closed when configured secret is blank" do
    setup do
      {:ok, pid} = WebhookHandler.start_link(webhook_secret: "", ip_validation: false)
      on_exit(fn -> stop_if_alive(pid) end)
      :ok
    end

    test "rejects a request with an empty token against a blank secret" do
      headers = Map.put(@client_ip_header, "x-gitlab-token", "")

      assert {:error, :webhook_secret_not_configured} =
               WebhookHandler.process_webhook(@push_payload, headers)
    end
  end

  defp stop_if_alive(pid) do
    if Process.alive?(pid), do: GenServer.stop(pid)
  catch
    :exit, _ -> :ok
  end
end
