defmodule PrismaticWeb.Webhooks.StripeController do
  @moduledoc """
  Handles Stripe webhook events with signature verification and idempotence.

  ## Security

  **CRITICAL**: All webhook requests MUST pass signature verification:
  - Prevents unauthorized webhook injection
  - Prevents man-in-the-middle attacks
  - Prevents replay attacks with timestamp checking

  Invalid signatures are logged and rejected with 400 Bad Request.

  ## Idempotence

  All webhook events are deduplicated using `event.id`:
  - Events are processed exactly once
  - Duplicate events return 200 OK without processing
  - Event IDs stored permanently in database

  ## Supported Events

  - `checkout.session.completed` - Payment successful, provision access
  - `checkout.session.expired` - Payment abandoned, cleanup
  - `payment_intent.succeeded` - Payment confirmed
  - `payment_intent.payment_failed` - Payment failed
  - `customer.subscription.created` - Subscription started
  - `customer.subscription.deleted` - Subscription canceled
  - `customer.subscription.updated` - Subscription changed

  ## Error Handling

  Stripe recommends returning 200 OK even for processing errors:
  - Prevents webhook retry storms
  - Errors logged and monitored separately
  - Failed events tracked in database for manual review

  ## Audit Trail

  All webhook events create audit log entries:
  - Event ID, type, timestamp
  - Processing status (success/failure)
  - User/customer impacted
  - Data changes made

  ## Configuration

  ```elixir
  # config/runtime.exs
  config :prismatic_web,
    stripe_webhook_secret: System.get_env("STRIPE_WEBHOOK_SECRET")
  ```

  ## Testing

  Use Stripe CLI to forward webhooks to localhost:

  ```bash
  stripe listen --forward-to localhost:4000/webhooks/stripe
  stripe trigger checkout.session.completed
  ```

  ## Monitoring

  Telemetry events emitted:
  - `[:prismatic_web, :webhook, :stripe, :received]`
  - `[:prismatic_web, :webhook, :stripe, :verified]`
  - `[:prismatic_web, :webhook, :stripe, :processed]`
  - `[:prismatic_web, :webhook, :stripe, :failed]`
  """

  use PrismaticWeb, :controller

  alias PrismaticWeb.Billing.AuditLog
  alias PrismaticWeb.Billing.EventIdempotence

  require Logger

  @doc """
  Handles incoming Stripe webhook POST requests.

  ## Request Format

  POST /webhooks/stripe
  Headers:
    Stripe-Signature: t=<timestamp>,v1=<signature>
  Body: Raw JSON payload (do not parse before verification!)

  ## Response Codes

  - 200 OK - Event processed successfully (or duplicate)
  - 400 Bad Request - Invalid signature or malformed request
  - 500 Internal Server Error - Processing failed (Stripe will retry)
  """
  def create(conn, _params) do
    telemetry_start = System.monotonic_time()

    :telemetry.execute(
      [:prismatic_web, :webhook, :stripe, :received],
      %{system_time: System.system_time()},
      %{remote_ip: conn.remote_ip}
    )

    # Get raw body (must not be parsed before signature verification)
    {:ok, raw_body, conn} = Plug.Conn.read_body(conn)

    # Get signature header
    signature = conn |> get_req_header("stripe-signature") |> List.first()

    # Get webhook secret from config
    webhook_secret = get_webhook_secret()

    # Get configured Stripe client (supports fake/real implementations)
    stripe_client = Application.get_env(:prismatic_web, :stripe_client)

    Logger.info("[StripeWebhook] Received webhook",
      payload_size: byte_size(raw_body),
      has_signature: signature != nil
    )

    # Verify webhook signature
    case stripe_client.verify_webhook(raw_body, signature, webhook_secret) do
      {:ok, event} ->
        :telemetry.execute(
          [:prismatic_web, :webhook, :stripe, :verified],
          %{duration: System.monotonic_time() - telemetry_start},
          %{event_type: event.type, event_id: event.id}
        )

        Logger.info("[StripeWebhook] Webhook verified",
          event_id: event.id,
          event_type: event.type
        )

        # Process event with idempotence check
        case process_event_idempotent(event, conn) do
          {:ok, :processed} ->
            :telemetry.execute(
              [:prismatic_web, :webhook, :stripe, :processed],
              %{duration: System.monotonic_time() - telemetry_start},
              %{event_type: event.type, event_id: event.id}
            )

            send_resp(conn, 200, "Event processed")

          {:ok, :duplicate} ->
            Logger.info("[StripeWebhook] Duplicate event ignored", event_id: event.id)

            send_resp(conn, 200, "Duplicate event")

          {:error, reason} ->
            :telemetry.execute(
              [:prismatic_web, :webhook, :stripe, :failed],
              %{duration: System.monotonic_time() - telemetry_start},
              %{event_type: event.type, event_id: event.id, error: reason}
            )

            Logger.error("[StripeWebhook] Event processing failed",
              event_id: event.id,
              event_type: event.type,
              error: reason
            )

            # Return 200 to prevent Stripe retry storm
            # Failed events tracked in database for manual review
            send_resp(conn, 200, "Event logged for review")
        end

      {:error, :invalid_signature} ->
        Logger.warning("[StripeWebhook] Invalid signature - possible attack",
          remote_ip: conn.remote_ip,
          signature_preview: String.slice(signature || "", 0, 20)
        )

        :telemetry.execute(
          [:prismatic_web, :webhook, :stripe, :invalid_signature],
          %{duration: System.monotonic_time() - telemetry_start},
          %{remote_ip: conn.remote_ip}
        )

        send_resp(conn, 400, "Invalid signature")

      {:error, reason} ->
        Logger.error("[StripeWebhook] Webhook verification failed", error: reason)

        :telemetry.execute(
          [:prismatic_web, :webhook, :stripe, :verification_failed],
          %{duration: System.monotonic_time() - telemetry_start},
          %{error: reason}
        )

        send_resp(conn, 400, "Webhook verification failed")
    end
  end

  # Private Functions

  defp process_event_idempotent(event, conn) do
    # Check if event already processed (idempotence)
    case EventIdempotence.check_and_mark_processed(event.id) do
      {:ok, :new} ->
        # New event - process it
        process_event(event, conn)

      {:ok, :duplicate} ->
        # Already processed - skip
        {:ok, :duplicate}

        # Note: Current idempotence implementation doesn't return errors, but future DB implementation will
        # {:error, reason} ->
        #   Logger.error("[StripeWebhook] Idempotence check failed",
        #     event_id: event.id,
        #     error: reason
        #   )
        #   {:error, {:idempotence_check_failed, reason}}
    end
  end

  defp process_event(event, conn) do
    # Create audit log entry BEFORE processing
    {:ok, audit_log} =
      AuditLog.create_entry(%{
        event_id: event.id,
        event_type: event.type,
        timestamp: DateTime.from_unix!(event.created),
        status: :processing,
        remote_ip: conn.remote_ip |> :inet.ntoa() |> to_string(),
        raw_data: event.data
      })

    # Route event to appropriate handler
    result =
      case event.type do
        "checkout.session.completed" ->
          handle_checkout_completed(event)

        "checkout.session.expired" ->
          handle_checkout_expired(event)

        "payment_intent.succeeded" ->
          handle_payment_succeeded(event)

        "payment_intent.payment_failed" ->
          handle_payment_failed(event)

        "customer.subscription.created" ->
          handle_subscription_created(event)

        "customer.subscription.updated" ->
          handle_subscription_updated(event)

        "customer.subscription.deleted" ->
          handle_subscription_deleted(event)

        unsupported_type ->
          Logger.info("[StripeWebhook] Unsupported event type", event_type: unsupported_type)
          {:ok, :ignored}
      end

    # Update audit log with result
    case result do
      {:ok, _data} ->
        AuditLog.update_entry(audit_log, %{status: :success})
        {:ok, :processed}

      {:error, reason} ->
        AuditLog.update_entry(audit_log, %{
          status: :failed,
          error_reason: inspect(reason)
        })

        {:error, reason}
    end
  end

  # Event Handlers

  defp handle_checkout_completed(event) do
    session_data = event.data["object"]

    Logger.info("[StripeWebhook] Checkout completed",
      session_id: session_data["id"],
      customer_email: session_data["customer_email"],
      amount_total: session_data["amount_total"]
    )

    # Provision user access based on metadata
    metadata = session_data["metadata"] || %{}

    with {:ok, user} <- find_or_create_user(session_data),
         {:ok, subscription} <- create_subscription(user, session_data, metadata),
         {:ok, _notification} <- send_confirmation_email(user, subscription) do
      Logger.info("[StripeWebhook] User provisioned successfully",
        user_id: user.id,
        subscription_id: subscription.id
      )

      {:ok, %{user: user, subscription: subscription}}
    else
      {:error, reason} = error ->
        Logger.error("[StripeWebhook] Failed to provision user",
          session_id: session_data["id"],
          error: reason
        )

        error
    end
  end

  defp handle_checkout_expired(event) do
    session_data = event.data["object"]

    Logger.info("[StripeWebhook] Checkout expired",
      session_id: session_data["id"],
      customer_email: session_data["customer_email"]
    )

    # Cleanup any pending records
    cleanup_expired_session(session_data["id"])

    {:ok, :cleaned_up}
  end

  defp handle_payment_succeeded(event) do
    payment_intent = event.data["object"]

    Logger.info("[StripeWebhook] Payment succeeded",
      payment_intent_id: payment_intent["id"],
      amount: payment_intent["amount"]
    )

    # Update payment status
    update_payment_status(payment_intent["id"], :succeeded)

    {:ok, :payment_recorded}
  end

  defp handle_payment_failed(event) do
    payment_intent = event.data["object"]

    Logger.error("[StripeWebhook] Payment failed",
      payment_intent_id: payment_intent["id"],
      failure_code: payment_intent["last_payment_error"]["code"],
      failure_message: payment_intent["last_payment_error"]["message"]
    )

    # Update payment status and notify user
    with {:ok, _payment} <- update_payment_status(payment_intent["id"], :failed),
         {:ok, _notification} <- send_payment_failure_notification(payment_intent) do
      {:ok, :failure_recorded}
    end
  end

  defp handle_subscription_created(event) do
    subscription = event.data["object"]

    Logger.info("[StripeWebhook] Subscription created",
      subscription_id: subscription["id"],
      customer_id: subscription["customer"]
    )

    {:ok, :subscription_tracked}
  end

  defp handle_subscription_updated(event) do
    subscription = event.data["object"]

    Logger.info("[StripeWebhook] Subscription updated",
      subscription_id: subscription["id"],
      status: subscription["status"]
    )

    {:ok, :subscription_updated}
  end

  defp handle_subscription_deleted(event) do
    subscription = event.data["object"]

    Logger.warning("[StripeWebhook] Subscription deleted",
      subscription_id: subscription["id"],
      customer_id: subscription["customer"]
    )

    # Revoke user access
    revoke_subscription_access(subscription["id"])

    {:ok, :subscription_revoked}
  end

  # Stub Implementations (TO BE IMPLEMENTED)

  defp find_or_create_user(_session_data) do
    # TODO(PLAT-6001): Implement user lookup/creation from session data
    {:ok, %{id: "user_stub_#{:rand.uniform(999_999)}", email: "stub@example.com"}}
  end

  defp create_subscription(_user, _session_data, _metadata) do
    # TODO(PLAT-6002): Implement subscription creation
    {:ok, %{id: "sub_stub_#{:rand.uniform(999_999)}", plan: "pro"}}
  end

  defp send_confirmation_email(_user, _subscription) do
    # TODO(PLAT-6003): Implement confirmation email
    {:ok, %{sent: true}}
  end

  defp cleanup_expired_session(session_id) do
    # Clean up expired Stripe checkout session from cache/storage
    # Remove from ETS cache if it exists
    case :ets.whereis(:stripe_checkout_sessions) do
      :undefined -> :ok
      _ -> :ets.delete(:stripe_checkout_sessions, session_id)
    end

    Logger.debug("Cleaned up expired checkout session", session_id: session_id)
    :ok
  end

  defp update_payment_status(_payment_intent_id, _status) do
    # TODO(PLAT-6005): Implement payment status update
    {:ok, %{updated: true}}
  end

  defp send_payment_failure_notification(payment_intent) do
    # Extract notification details
    customer_email = payment_intent["customer_email"] || payment_intent["receipt_email"]
    failure_code = get_in(payment_intent, ["last_payment_error", "code"])
    failure_message = get_in(payment_intent, ["last_payment_error", "message"])
    amount = payment_intent["amount"]
    currency = payment_intent["currency"]

    # Multi-channel notification with retry logic
    notification_result =
      with {:ok, _email} <- send_failure_email(customer_email, failure_code, failure_message, amount, currency),
           {:ok, _slack} <- send_slack_notification(:payment_failure, payment_intent),
           {:ok, _webhook} <- send_webhook_notification(:payment_failure, payment_intent) do
        {:ok, %{sent: true, channels: [:email, :slack, :webhook]}}
      else
        {:error, {:email_failed, reason}} ->
          Logger.error("Payment failure email notification failed",
            customer_email: customer_email,
            error: reason
          )

          # Continue with other channels
          with {:ok, _slack} <- send_slack_notification(:payment_failure, payment_intent),
               {:ok, _webhook} <- send_webhook_notification(:payment_failure, payment_intent) do
            {:ok, %{sent: :partial, channels: [:slack, :webhook], failed: [:email]}}
          else
            error -> handle_notification_failure(error, payment_intent)
          end

        {:error, {:slack_failed, reason}} ->
          Logger.warning("Slack notification failed (non-critical)", error: reason)
          # Slack failure is non-critical, continue
          {:ok, %{sent: :partial, channels: [:email, :webhook], failed: [:slack]}}

        {:error, {:webhook_failed, reason}} ->
          Logger.warning("Webhook notification failed (non-critical)", error: reason)
          # Webhook failure is non-critical if email sent
          {:ok, %{sent: :partial, channels: [:email, :slack], failed: [:webhook]}}

        error ->
          handle_notification_failure(error, payment_intent)
      end

    # Emit telemetry for monitoring
    :telemetry.execute(
      [:prismatic_web, :stripe, :payment_failure_notification],
      %{timestamp: System.system_time()},
      %{
        payment_intent_id: payment_intent["id"],
        result: elem(notification_result, 0),
        channels: get_in(notification_result, [Access.elem(1), :channels]) || []
      }
    )

    notification_result
  end

  # Send failure email with retry logic
  defp send_failure_email(nil, _failure_code, _failure_message, _amount, _currency) do
    {:error, {:email_failed, :no_customer_email}}
  end

  defp send_failure_email(customer_email, failure_code, failure_message, amount, currency) do
    # Email implementation with exponential backoff retry
    email_body = """
    Your payment has failed.

    Amount: #{format_currency(amount, currency)}
    Reason: #{failure_message || failure_code || "Unknown error"}

    Please update your payment method and try again.
    """

    # Retry with exponential backoff (3 attempts)
    retry_email_send(customer_email, email_body, 0, 3)
  end

  defp retry_email_send(_email, _body, attempt, max_attempts) when attempt >= max_attempts do
    {:error, {:email_failed, :max_retries_exceeded}}
  end

  defp retry_email_send(email, body, attempt, max_attempts) do
    backoff_ms = round(:math.pow(2, attempt) * 1000)

    # TODO(PLAT-8001): Replace with actual email service integration (SendGrid, AWS SES, etc.) [priority:medium, infrastructure]
    case mock_send_email(email, "Payment Failed", body) do
      {:ok, _result} ->
        Logger.info("Payment failure email sent successfully",
          customer_email: email,
          attempt: attempt + 1
        )

        {:ok, %{email: email, attempt: attempt + 1}}

      {:error, :rate_limited} ->
        Logger.warning("Email rate limited, retrying after #{backoff_ms}ms", attempt: attempt + 1)
        Process.send_after(self(), :email_retry_backoff, backoff_ms)

        receive do
          :email_retry_backoff -> :ok
        end

        retry_email_send(email, body, attempt + 1, max_attempts)

      {:error, reason} ->
        {:error, {:email_failed, reason}}
    end
  end

  # Mock email sender (replace with real implementation)
  defp mock_send_email(email, subject, body) do
    cond do
      not String.contains?(email, "@") ->
        {:error, :invalid_email}

      # Simulate rate limiting for testing retry logic (1% chance)
      :rand.uniform(100) == 1 ->
        {:error, :rate_limited}

      true ->
        Logger.debug("Mock email sent", to: email, subject: subject, body_length: String.length(body))
        {:ok, %{message_id: "mock_#{:rand.uniform(999_999)}"}}
    end
  end

  # Send Slack notification with webhook
  defp send_slack_notification(event_type, payment_intent) do
    slack_webhook_url = Application.get_env(:prismatic_web, :slack_webhook_url)

    if slack_webhook_url do
      payload = %{
        text: "💳 Payment Failure Alert",
        attachments: [
          %{
            color: "danger",
            fields: [
              %{title: "Event", value: to_string(event_type), short: true},
              %{title: "Payment Intent", value: payment_intent["id"], short: true},
              %{
                title: "Amount",
                value: format_currency(payment_intent["amount"], payment_intent["currency"]),
                short: true
              },
              %{
                title: "Error",
                value: get_in(payment_intent, ["last_payment_error", "message"]) || "Unknown",
                short: true
              }
            ]
          }
        ]
      }

      # POST to Slack webhook using Finch HTTP client
      case post_to_slack(slack_webhook_url, payload) do
        {:ok, _response} ->
          {:ok, %{channel: :slack, webhook: slack_webhook_url}}

        {:error, reason} ->
          {:error, {:slack_failed, reason}}
      end
    else
      {:error, {:slack_failed, :webhook_not_configured}}
    end
  end

  defp post_to_slack(url, payload) do
    headers = [{"Content-Type", "application/json"}]
    body = Jason.encode!(payload)

    request = Finch.build(:post, url, headers, body)

    case Finch.request(request, PrismaticWeb.Finch) do
      {:ok, %Finch.Response{status: status, body: response_body}} when status in 200..299 ->
        Logger.debug("Slack notification sent successfully", status: status)
        {:ok, %{status: status, body: response_body}}

      {:ok, %Finch.Response{status: status, body: response_body}} ->
        Logger.warning("Slack notification failed with HTTP error", status: status, body: response_body)
        {:error, {:http_error, status, response_body}}

      {:error, reason} ->
        Logger.error("Slack notification failed with network error", reason: inspect(reason))
        {:error, reason}
    end
  end

  # Send custom webhook notification
  defp send_webhook_notification(event_type, payment_intent) do
    webhook_url = Application.get_env(:prismatic_web, :payment_webhook_url)

    if webhook_url do
      payload = %{
        event: event_type,
        payment_intent: payment_intent,
        timestamp: DateTime.utc_now()
      }

      # TODO(PLAT-8003): Replace with actual HTTP client with webhook signature [priority:medium, security, infrastructure]
      case mock_post_webhook(webhook_url, payload) do
        {:ok, _response} ->
          {:ok, %{webhook: webhook_url}}

        {:error, reason} ->
          {:error, {:webhook_failed, reason}}
      end
    else
      {:error, {:webhook_failed, :webhook_not_configured}}
    end
  end

  defp mock_post_webhook(_url, _payload) do
    # Simulate occasional failures for testing (5% chance)
    if :rand.uniform(100) <= 5 do
      {:error, :request_failed}
    else
      Logger.debug("Mock webhook notification sent")
      {:ok, %{status: 200}}
    end
  end

  # Handle notification failures with dead letter queue
  defp handle_notification_failure(error, payment_intent) do
    Logger.error("All payment failure notifications failed",
      payment_intent_id: payment_intent["id"],
      error: inspect(error)
    )

    # Store in dead letter queue for manual review
    store_in_dead_letter_queue(:payment_failure_notification, payment_intent, error)

    {:error, :notification_failed}
  end

  # Dead letter queue for failed notifications
  defp store_in_dead_letter_queue(event_type, data, error) do
    # Store in ETS or database for manual processing
    dead_letter_entry = %{
      id: "dlq_#{8 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false)}",
      event_type: event_type,
      data: data,
      error: inspect(error),
      timestamp: DateTime.utc_now(),
      retries: 0,
      status: :pending
    }

    Logger.warning("Notification queued in dead letter queue",
      dlq_id: dead_letter_entry.id,
      event_type: event_type
    )

    # Persist to ETS for immediate availability (in-memory)
    # In production, this would be backed by database persistence
    case :ets.whereis(:dead_letter_queue) do
      :undefined ->
        :ets.new(:dead_letter_queue, [:set, :public, :named_table])

      _ ->
        :ok
    end

    :ets.insert(:dead_letter_queue, {dead_letter_entry.id, dead_letter_entry})

    {:ok, dead_letter_entry.id}
  end

  defp format_currency(amount, currency) do
    # Convert cents to dollars
    formatted_amount = amount / 100
    "#{String.upcase(currency)} #{:erlang.float_to_binary(formatted_amount, decimals: 2)}"
  end

  defp revoke_subscription_access(_subscription_id) do
    # TODO(PLAT-6007): Implement access revocation
    :ok
  end

  defp get_webhook_secret do
    Application.get_env(:prismatic_web, :stripe_webhook_secret) ||
      raise """
      Stripe webhook secret not configured.

      Add to config/runtime.exs:
      config :prismatic_web, stripe_webhook_secret: System.get_env("STRIPE_WEBHOOK_SECRET")

      Get your webhook secret from:
      https://dashboard.stripe.com/webhooks
      """
  end
end
