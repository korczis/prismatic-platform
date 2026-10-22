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

    signature_alpha =
      :crypto.mac(:hmac, :sha256, secret_alpha, payload) |> Base.encode16(case: :lower)

    Application.put_env(:prismatic_cer, :webhook_hmac_secret, "regression-webhook-secret-beta")
    secret_beta = WebhookDelivery.__test_hmac_secret__()

    signature_beta =
      :crypto.mac(:hmac, :sha256, secret_beta, payload) |> Base.encode16(case: :lower)

    refute signature_alpha == signature_beta
  end

  test "raises outside dev/test when no secret is configured — the actual fail-closed guarantee" do
    assert_raise RuntimeError, ~r/:webhook_hmac_secret not configured/, fn ->
      WebhookDelivery.__test_missing_hmac_secret_fallback_raises__()
    end
  end

  describe "a delivery that cannot be signed is recorded, not abandoned" do
    # do_deliver/5 writes :pending, then signs. On the default async path it
    # runs in an UNLINKED Task, so a raise from hmac_secret/0 used to kill the
    # task after :pending was already stored: the delivery stayed :pending
    # forever, was never retried, and never appeared in list_dead_letters/0 —
    # the one failure mode in this module that left no trace.
    #
    # These run the sync path, which executes the identical do_deliver/5 body,
    # so they pin the behaviour without depending on task scheduling. They
    # reach the refusal branch by setting :allow_insecure_signing_fallback to
    # false, since Mix.env() is always :test here.

    setup do
      previous = Application.get_env(:prismatic_cer, :allow_insecure_signing_fallback)
      previous_secret = Application.get_env(:prismatic_cer, :webhook_hmac_secret)

      Application.put_env(:prismatic_cer, :allow_insecure_signing_fallback, false)
      Application.delete_env(:prismatic_cer, :webhook_hmac_secret)

      on_exit(fn ->
        if is_nil(previous) do
          Application.delete_env(:prismatic_cer, :allow_insecure_signing_fallback)
        else
          Application.put_env(:prismatic_cer, :allow_insecure_signing_fallback, previous)
        end

        if is_nil(previous_secret) do
          Application.delete_env(:prismatic_cer, :webhook_hmac_secret)
        else
          Application.put_env(:prismatic_cer, :webhook_hmac_secret, previous_secret)
        end
      end)

      :ok
    end

    test "returns a :failed result naming the signing failure, never :pending" do
      assert {:ok, result} =
               WebhookDelivery.deliver(
                 "https://webhook.invalid/cer",
                 %{event: "compliance_alert"},
                 sync: true
               )

      assert result.status == :failed
      refute result.status == :pending
      assert {:signing_failed, reason} = result.error
      assert reason =~ ":webhook_hmac_secret not configured"
    end

    test "the stored delivery status reflects the failure rather than staying pending" do
      assert {:ok, %{delivery_id: delivery_id}} =
               WebhookDelivery.deliver(
                 "https://webhook.invalid/cer",
                 %{event: "compliance_alert"},
                 sync: true
               )

      assert {:ok, stored} = WebhookDelivery.get_delivery_status(delivery_id)
      assert stored.status == :failed
    end

    test "the delivery lands in the dead letter queue so it can be retried later" do
      assert {:ok, %{delivery_id: delivery_id}} =
               WebhookDelivery.deliver(
                 "https://webhook.invalid/cer",
                 %{event: "compliance_alert"},
                 sync: true
               )

      assert Enum.any?(WebhookDelivery.list_dead_letters(), fn dead ->
               dead.delivery_id == delivery_id
             end),
             "signing failure must be recoverable, not silently dropped"
    end

    test "no unsignable delivery is left sitting in the pending list" do
      assert {:ok, %{delivery_id: delivery_id}} =
               WebhookDelivery.deliver(
                 "https://webhook.invalid/cer",
                 %{event: "compliance_alert"},
                 sync: true
               )

      refute Enum.any?(WebhookDelivery.list_pending_deliveries(), fn pending ->
               pending.delivery_id == delivery_id
             end)
    end
  end

  describe "the insecure-signing-fallback flag cannot weaken production" do
    # The flag exists only to make the refusal branch reachable from deliver/3
    # under `mix test`. An earlier revision of this fix let it win outright:
    #
    #   case Application.get_env(...) do
    #     value when is_boolean(value) -> value      # config beats environment
    #     _ -> mix_env_is_dev_or_test?()
    #   end
    #
    # With that form, `allow_insecure_signing_fallback: true` in production
    # selects missing_hmac_secret_fallback(true), which returns the in-tree
    # literal — reopening through a config knob the very hardcoded signing
    # secret that 0219c16e4c removed, inside the commit meant to fail closed.
    #
    # The guarantee is the `and` composition, and it is structural: Mix.env() is
    # always :test here, so the prod-plus-flag combination cannot be produced at
    # runtime in this suite. Asserting on the source is therefore the honest
    # instrument — it is stated as a source-level guard rather than dressed up
    # as a behavioural one, and it fails if anyone reverts to the `case` form.

    @module_source File.read!("lib/prismatic_cer/monitoring/webhook_delivery.ex")

    test "dev_or_test_env?/0 composes the flag with `and`, never as an override" do
      assert @module_source =~
               ~r/Application\.get_env\(:prismatic_cer, :allow_insecure_signing_fallback, true\)\s*and\s*\n?\s*mix_env_is_dev_or_test\?\(\)/,
             "the flag must be AND-combined with the environment check; an override form " <>
               "lets allow_insecure_signing_fallback: true select the insecure in-tree secret " <>
               "in production"
    end

    test "the flag being true does not bypass a configured secret" do
      previous = Application.get_env(:prismatic_cer, :allow_insecure_signing_fallback)
      Application.put_env(:prismatic_cer, :allow_insecure_signing_fallback, true)
      Application.put_env(:prismatic_cer, :webhook_hmac_secret, "configured-not-the-fallback")

      on_exit(fn ->
        if is_nil(previous) do
          Application.delete_env(:prismatic_cer, :allow_insecure_signing_fallback)
        else
          Application.put_env(:prismatic_cer, :allow_insecure_signing_fallback, previous)
        end
      end)

      assert WebhookDelivery.__test_hmac_secret__() == "configured-not-the-fallback"
    end
  end
end
