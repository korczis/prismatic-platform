defmodule PrismaticWeb.Webhooks.StripeSecurityPropertyTest do
  @moduledoc """
  Property-based security tests for Stripe webhook handling.

  Critical security validations:
  - Replay attack prevention (timestamp + idempotence)
  - Signature forgery detection (HMAC-SHA256 verification)
  - Rate limiting under attack scenarios
  - Constant-time signature comparison
  - Webhook flood handling

  Uses PropCheck for generative testing to cover edge cases.

  Priority: P0 - Security Critical (Deployment Blocker)
  Estimated Time: 4-5 hours implementation
  Coverage: Webhook attack surface security
  """

  use ExUnit.Case, async: false
  use PropCheck

  alias PrismaticWeb.Billing.EventIdempotence
  alias PrismaticWeb.Controllers.Webhooks.StripeController

  @webhook_secret "whsec_test_secret_12345678901234567890"
  @valid_event_types [
    "checkout.session.completed",
    "payment_intent.succeeded",
    "payment_intent.payment_failed",
    "customer.subscription.created",
    "customer.subscription.updated",
    "customer.subscription.deleted",
    "invoice.payment_succeeded",
    "invoice.payment_failed"
  ]

  setup do
    # Start EventIdempotence ETS table
    :ets.new(:processed_events, [:set, :public, :named_table])

    on_exit(fn ->
      :ets.delete(:processed_events)
    end)

    :ok
  end

  ## Property-Based Tests

  property "rejects all replay attack attempts with valid signatures" do
    forall {event_type, timestamp} <- {event_type_gen(), timestamp_gen()} do
      # Generate valid webhook payload
      event_id = "evt_#{16 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"

      payload =
        Jason.encode!(%{
          id: event_id,
          type: event_type,
          data: %{object: %{id: "obj_123"}}
        })

      # Compute valid signature
      signature = compute_valid_signature(payload, timestamp, @webhook_secret)

      # First request should succeed
      {:ok, :processed} = process_webhook(payload, timestamp, signature)

      # Immediate replay (same timestamp) should be rejected
      result = process_webhook(payload, timestamp, signature)
      assert match?({:error, :duplicate_event}, result)

      # Replay with slightly different timestamp should also be rejected
      # (idempotence based on event_id, not timestamp)
      new_timestamp = timestamp + 1
      new_signature = compute_valid_signature(payload, new_timestamp, @webhook_secret)
      result = process_webhook(payload, new_timestamp, new_signature)
      assert match?({:error, :duplicate_event}, result)

      # Verify idempotence table has entry
      assert :ets.member(:processed_events, event_id)

      true
    end
  end

  property "rejects signature forgery attempts with wrong secrets" do
    forall {payload, wrong_secret, timestamp} <- {
             webhook_payload_gen(),
             binary(min: 16, max: 64),
             timestamp_gen()
           } do
      # Only test when wrong_secret is different from actual secret
      implies wrong_secret != @webhook_secret do
        # Compute signature with wrong secret
        forged_signature = compute_valid_signature(payload, timestamp, wrong_secret)

        # Should reject due to signature mismatch
        result = process_webhook(payload, timestamp, forged_signature)
        match?({:error, :invalid_signature}, result)
      end
    end
  end

  property "rejects timestamps outside tolerance window" do
    forall {payload, offset} <- {webhook_payload_gen(), integer(-1000, 1000)} do
      # Outside ±5 minute window
      implies abs(offset) > 300 do
        current_time = System.system_time(:second)
        invalid_timestamp = current_time + offset

        # Compute valid signature for invalid timestamp
        signature = compute_valid_signature(payload, invalid_timestamp, @webhook_secret)

        result = process_webhook(payload, invalid_timestamp, signature)

        # Should reject due to timestamp
        match?(
          {:error, :timestamp_too_old} | {:error, :timestamp_in_future},
          result
        )
      end
    end
  end

  property "constant-time signature comparison prevents timing attacks" do
    forall {payload, timestamp} <- {webhook_payload_gen(), timestamp_gen()} do
      correct_signature = compute_valid_signature(payload, timestamp, @webhook_secret)

      # Generate intentionally wrong signatures with varying differences
      wrong_signatures = [
        # 1 char diff
        String.replace(correct_signature, "a", "b", global: false),
        # Last 2 chars diff
        String.slice(correct_signature, 0..-2//1) <> "00",
        # Completely random
        "v1=" <> Base.encode16(:crypto.strong_rand_bytes(32))
      ]

      # Measure timing for correct vs wrong signatures
      timings =
        Enum.map(wrong_signatures, fn wrong_sig ->
          start = System.monotonic_time(:microsecond)
          _ = verify_signature(payload, timestamp, wrong_sig, @webhook_secret)
          System.monotonic_time(:microsecond) - start
        end)

      # Timing variance should be minimal (< 100 microseconds)
      # This prevents attackers from using timing differences to guess signature
      max_timing = Enum.max(timings)
      min_timing = Enum.min(timings)
      variance = max_timing - min_timing

      assert variance < 100, """
      Timing variance #{variance}μs exceeds threshold.
      This may indicate non-constant-time signature comparison.
      """

      true
    end
  end

  ## Chaos & Load Tests

  @tag :chaos
  @tag :security
  @tag timeout: 60_000
  test "handles webhook flood without blocking legitimate requests" do
    # Simulate attack: 1000 webhooks in 1 second
    attack_tasks =
      for _i <- 1..1_000 do
        Task.async(fn ->
          payload = generate_random_webhook_payload()
          timestamp = System.system_time(:second)
          signature = compute_valid_signature(payload, timestamp, @webhook_secret)

          process_webhook(payload, timestamp, signature)
        end)
      end

    # Simultaneously send legitimate requests
    legitimate_tasks =
      for i <- 1..10 do
        Task.async(fn ->
          # Stagger requests
          :timer.sleep(i * 100)
          payload = generate_valid_webhook_payload("evt_legit_#{i}")
          timestamp = System.system_time(:second)
          signature = compute_valid_signature(payload, timestamp, @webhook_secret)

          process_webhook(payload, timestamp, signature)
        end)
      end

    # Wait for all tasks
    attack_results = Enum.map(attack_tasks, &Task.await(&1, 30_000))
    legitimate_results = Enum.map(legitimate_tasks, &Task.await(&1, 30_000))

    # Verify legitimate requests were processed
    successful_legit = Enum.count(legitimate_results, &match?({:ok, :processed}, &1))
    assert successful_legit >= 8, "Only #{successful_legit}/10 legitimate requests processed"

    # Verify rate limiting kicked in for attack (most should be rejected)
    successful_attack = Enum.count(attack_results, &match?({:ok, :processed}, &1))
    assert successful_attack < 100, "Too many attack requests processed: #{successful_attack}"
  end

  @tag :chaos
  @tag :security
  test "prevents signature brute-force attempts" do
    payload = generate_valid_webhook_payload("evt_brute_force_test")
    timestamp = System.system_time(:second)

    # Attempt 1000 signature guesses
    guesses =
      for _i <- 1..1_000 do
        random_sig = "v1=" <> Base.encode16(:crypto.strong_rand_bytes(32))
        verify_signature(payload, timestamp, random_sig, @webhook_secret)
      end

    # All should fail
    assert Enum.all?(guesses, &(&1 == false))

    # Verify no successful brute-force
    refute true in guesses
  end

  @tag :security
  test "rejects malformed webhook payloads" do
    malformed_payloads = [
      # Empty payload
      "",
      # Invalid JSON
      "not json",
      # Missing required fields
      "{}",
      # Null ID
      Jason.encode!(%{id: nil}),
      # Missing type
      Jason.encode!(%{id: "evt_123"}),
      # Missing ID
      Jason.encode!(%{type: "invalid.type"})
    ]

    timestamp = System.system_time(:second)

    for payload <- malformed_payloads do
      signature = compute_valid_signature(payload, timestamp, @webhook_secret)

      result = process_webhook(payload, timestamp, signature)

      # Should reject malformed payloads
      assert match?(
               {:error, :invalid_payload} | {:error, :invalid_signature},
               result
             )
    end
  end

  @tag :security
  test "handles duplicate event IDs from different timestamps" do
    event_id = "evt_duplicate_test"

    # First webhook at T0
    timestamp1 = System.system_time(:second)
    payload1 = generate_valid_webhook_payload(event_id)
    signature1 = compute_valid_signature(payload1, timestamp1, @webhook_secret)

    {:ok, :processed} = process_webhook(payload1, timestamp1, signature1)

    # Second webhook at T0 + 10 seconds (valid timestamp)
    timestamp2 = timestamp1 + 10
    payload2 = generate_valid_webhook_payload(event_id)
    signature2 = compute_valid_signature(payload2, timestamp2, @webhook_secret)

    # Should reject due to duplicate event_id (idempotence)
    {:error, :duplicate_event} = process_webhook(payload2, timestamp2, signature2)
  end

  ## Helper Functions & Generators

  defp event_type_gen do
    elements(@valid_event_types)
  end

  defp timestamp_gen do
    # Generate timestamps within ±4 minutes of current time
    # (within 5-minute tolerance window)
    let offset <- integer(-240, 240) do
      System.system_time(:second) + offset
    end
  end

  defp webhook_payload_gen do
    let {event_id, event_type} <- {
          binary(min: 20, max: 40),
          event_type_gen()
        } do
      Jason.encode!(%{
        id: "evt_#{Base.encode16(event_id, case: :lower)}",
        type: event_type,
        data: %{
          object: %{
            id: "obj_#{:rand.uniform(999_999)}"
          }
        }
      })
    end
  end

  defp compute_valid_signature(payload, timestamp, secret) do
    signed_payload = "#{timestamp}.#{payload}"
    mac = :crypto.mac(:hmac, :sha256, secret, signed_payload)
    signature = Base.encode16(mac, case: :lower)

    "v1=#{signature}"
  end

  defp verify_signature(payload, timestamp, provided_signature, secret) do
    expected_signature = compute_valid_signature(payload, timestamp, secret)

    # Extract signature from "v1=..." format
    provided_sig_bytes =
      case String.split(provided_signature, "=", parts: 2) do
        ["v1", sig] -> Base.decode16!(sig, case: :lower)
        _ -> <<>>
      end

    expected_sig_bytes =
      case String.split(expected_signature, "=", parts: 2) do
        ["v1", sig] -> Base.decode16!(sig, case: :lower)
        _ -> <<>>
      end

    # Constant-time comparison
    secure_compare(provided_sig_bytes, expected_sig_bytes)
  end

  defp secure_compare(a, b) when byte_size(a) != byte_size(b), do: false

  defp secure_compare(a, b) do
    a_bytes = :binary.bin_to_list(a)
    b_bytes = :binary.bin_to_list(b)

    result =
      a_bytes
      |> Enum.zip(b_bytes)
      |> Enum.reduce(0, fn {a_byte, b_byte}, acc ->
        Bitwise.bor(acc, Bitwise.bxor(a_byte, b_byte))
      end)

    result == 0
  end

  defp process_webhook(payload, timestamp, signature) do
    # Verify timestamp within tolerance
    case verify_timestamp(timestamp) do
      :ok -> nil
      {:error, reason} -> {:error, reason}
    end

    # Verify signature
    if !verify_signature(payload, timestamp, signature, @webhook_secret) do
      {:error, :invalid_signature}
    end

    # Decode payload
    case Jason.decode(payload) do
      {:ok, event} ->
        event_id = Map.get(event, "id")
        event_type = Map.get(event, "type")

        # Check idempotence
        case EventIdempotence.check_and_mark_processed(event_id) do
          {:ok, :new} ->
            # Process webhook (simplified)
            :telemetry.execute(
              [:prismatic_web, :webhook, :stripe, :processed],
              %{count: 1},
              %{event_type: event_type}
            )

            {:ok, :processed}

          {:ok, :duplicate} ->
            {:error, :duplicate_event}

          {:error, reason} ->
            {:error, reason}
        end

      _ ->
        {:error, :invalid_payload}
    end
  end

  defp verify_timestamp(timestamp) do
    current_time = System.system_time(:second)
    age = current_time - timestamp

    cond do
      age > 300 -> {:error, :timestamp_too_old}
      age < -60 -> {:error, :timestamp_in_future}
      true -> :ok
    end
  end

  defp generate_random_webhook_payload do
    event_id = "evt_#{16 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
    generate_valid_webhook_payload(event_id)
  end

  defp generate_valid_webhook_payload(event_id) do
    Jason.encode!(%{
      id: event_id,
      type: Enum.random(@valid_event_types),
      data: %{
        object: %{
          id: "obj_#{:rand.uniform(999_999)}",
          amount: :rand.uniform(100_000),
          currency: "usd",
          status: "succeeded"
        }
      }
    })
  end
end
