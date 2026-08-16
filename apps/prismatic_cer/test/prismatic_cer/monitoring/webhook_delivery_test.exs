defmodule PrismaticCer.Monitoring.WebhookDeliveryTest do
  @moduledoc """
  Regression coverage for the P0 fix to
  `PrismaticCer.Monitoring.WebhookDelivery`'s HMAC signing secret.

  Previously `@hmac_secret` was a bare hardcoded literal
  ("prismatic_cer_webhook_secret") shared by every deployment — reachable
  in prod. Outbound CER/NIS2 compliance-alert webhooks are HMAC-signed with
  this secret so customer endpoints can verify authenticity; a known
  literal let anyone with repo read access forge deliveries. These tests
  assert the secret is genuinely sourced from config, not a literal.
  """

  use ExUnit.Case, async: false

  alias PrismaticCer.Monitoring.WebhookDelivery

  setup do
    original = Application.get_env(:prismatic_cer, :webhook_hmac_secret)

    on_exit(fn ->
      case original do
        nil -> Application.delete_env(:prismatic_cer, :webhook_hmac_secret)
        secret -> Application.put_env(:prismatic_cer, :webhook_hmac_secret, secret)
      end
    end)

    :ok
  end

  test "hmac_secret/0 returns exactly what is configured, not a baked-in literal" do
    Application.put_env(:prismatic_cer, :webhook_hmac_secret, "regression-webhook-secret-alpha")
    assert WebhookDelivery.__test_hmac_secret__() == "regression-webhook-secret-alpha"

    Application.put_env(:prismatic_cer, :webhook_hmac_secret, "regression-webhook-secret-beta")
    assert WebhookDelivery.__test_hmac_secret__() == "regression-webhook-secret-beta"
  end

  test "an unset secret falls back to an insecure dev/test default, never the historical production literal" do
    Application.delete_env(:prismatic_cer, :webhook_hmac_secret)

    refute WebhookDelivery.__test_hmac_secret__() == "prismatic_cer_webhook_secret"
  end

  test "two different configured secrets produce different HMAC signatures for the same payload" do
    payload = Jason.encode!(%{"event" => "compliance_alert", "entity_id" => "regression-test"})

    Application.put_env(:prismatic_cer, :webhook_hmac_secret, "regression-webhook-secret-alpha")
    secret_alpha = WebhookDelivery.__test_hmac_secret__()
    signature_alpha = :crypto.mac(:hmac, :sha256, secret_alpha, payload) |> Base.encode16(case: :lower)

    Application.put_env(:prismatic_cer, :webhook_hmac_secret, "regression-webhook-secret-beta")
    secret_beta = WebhookDelivery.__test_hmac_secret__()
    signature_beta = :crypto.mac(:hmac, :sha256, secret_beta, payload) |> Base.encode16(case: :lower)

    refute signature_alpha == signature_beta
  end

  test "raises outside dev/test when no secret is configured — the actual fail-closed guarantee" do
    assert_raise RuntimeError, ~r/:webhook_hmac_secret not configured/, fn ->
      WebhookDelivery.__test_missing_hmac_secret_fallback_raises__()
    end
  end
end
