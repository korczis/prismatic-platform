defmodule PrismaticPlatform.MockServices.EmailMocks do
  @moduledoc """
  Email service mock adapters for E2E testing.

  Provides realistic mock responses for:
  - SMTP (direct mail transfer)
  - SendGrid (transactional email service)
  - Mailgun (email API service)

  ## Features

  - **Delivery confirmation** - Mock successful email delivery
  - **Bounce/complaint simulation** - Test error handling
  - **Rate limiting** - Simulate API rate limits
  - **Webhook events** - Mock webhook callbacks

  ## Usage

  ```elixir
  # Configure SMTP mock
  EmailMocks.configure_smtp(
    scenario: :success,
    delivery_status: :delivered
  )

  # Send email (via Swoosh)
  {:ok, response} = EmailMocks.smtp_send(email)

  # Verify email was sent
  assert EmailMocks.smtp_requests() |> length() == 1
  ```
  """

  alias PrismaticPlatform.MockServices

  ## SMTP Mocks

  @doc """
  Configures SMTP mock.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency
  - `:delivery_status` - Delivery status (`:delivered`, `:bounced`, `:deferred`)
  """
  def configure_smtp(opts \\ []) do
    scenario = Keyword.get(opts, :scenario, :success)
    latency_ms = Keyword.get(opts, :latency_ms, 0)
    delivery_status = Keyword.get(opts, :delivery_status, :delivered)

    response_data = %{
      messageId: "<#{:rand.uniform(1_000_000)}@prismatic.local>",
      accepted: if(delivery_status == :delivered, do: ["recipient@example.com"], else: []),
      rejected: if(delivery_status == :bounced, do: ["recipient@example.com"], else: []),
      response: delivery_response(delivery_status)
    }

    MockServices.configure(:smtp,
      scenario: scenario,
      latency_ms: latency_ms,
      response_data: response_data,
      headers: [{"content-type", "application/json"}]
    )
  end

  @doc "Simulates SMTP send"
  def smtp_send(email, opts \\ []) do
    MockServices.request(:smtp, "/send", email, opts)
  end

  @doc "Gets all SMTP requests"
  def smtp_requests do
    MockServices.get_requests(:smtp)
  end

  ## SendGrid Mocks

  @doc """
  Configures SendGrid API mock.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency
  - `:delivery_status` - Delivery status
  """
  def configure_sendgrid(opts \\ []) do
    scenario = Keyword.get(opts, :scenario, :success)
    latency_ms = Keyword.get(opts, :latency_ms, 0)
    delivery_status = Keyword.get(opts, :delivery_status, :queued)

    response_data = %{
      message_id: "sendgrid-#{:rand.uniform(1_000_000)}",
      status: delivery_status,
      to: ["recipient@example.com"],
      batch_id: "batch-#{:rand.uniform(1000)}"
    }

    MockServices.configure(:sendgrid,
      scenario: scenario,
      latency_ms: latency_ms,
      response_data: response_data,
      headers: [
        {"content-type", "application/json"},
        {"x-message-id", "sendgrid-#{:rand.uniform(1_000_000)}"}
      ]
    )
  end

  @doc "Simulates SendGrid send"
  def sendgrid_send(email, opts \\ []) do
    MockServices.request(:sendgrid, "/v3/mail/send", email, opts)
  end

  @doc "Simulates SendGrid webhook event"
  def sendgrid_webhook_event(event_type, email_id, opts \\ []) do
    response_data = [
      %{
        email: "recipient@example.com",
        timestamp: System.system_time(:second),
        event: event_type,
        sg_message_id: email_id,
        category: ["test"],
        "smtp-id": "<#{:rand.uniform(1_000_000)}@sendgrid.net>"
      }
    ]

    MockServices.request(:sendgrid, "/webhook", response_data, opts)
  end

  @doc "Gets all SendGrid requests"
  def sendgrid_requests do
    MockServices.get_requests(:sendgrid)
  end

  ## Mailgun Mocks

  @doc """
  Configures Mailgun API mock.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency
  - `:delivery_status` - Delivery status
  """
  def configure_mailgun(opts \\ []) do
    scenario = Keyword.get(opts, :scenario, :success)
    latency_ms = Keyword.get(opts, :latency_ms, 0)

    response_data = %{
      id: "<#{:rand.uniform(1_000_000)}@prismatic.mailgun.org>",
      message: "Queued. Thank you."
    }

    MockServices.configure(:mailgun,
      scenario: scenario,
      latency_ms: latency_ms,
      response_data: response_data,
      headers: [{"content-type", "application/json"}]
    )
  end

  @doc "Simulates Mailgun send"
  def mailgun_send(email, opts \\ []) do
    MockServices.request(:mailgun, "/v3/messages", email, opts)
  end

  @doc "Simulates Mailgun webhook event"
  def mailgun_webhook_event(event_type, message_id, opts \\ []) do
    response_data = %{
      signature: %{
        timestamp: "#{System.system_time(:second)}",
        token: "token-#{:rand.uniform(1000)}",
        signature: "signature-#{:rand.uniform(1000)}"
      },
      "event-data": %{
        event: event_type,
        message: %{
          headers: %{
            "message-id" => message_id
          }
        },
        recipient: "recipient@example.com",
        timestamp: System.system_time(:second)
      }
    }

    MockServices.request(:mailgun, "/webhook", response_data, opts)
  end

  @doc "Gets all Mailgun requests"
  def mailgun_requests do
    MockServices.get_requests(:mailgun)
  end

  ## Bulk Configuration

  @doc """
  Configures all email service mocks with the same scenario.

  ## Examples

      EmailMocks.configure_all_email(scenario: :success)
  """
  def configure_all_email(opts \\ []) do
    configure_smtp(opts)
    configure_sendgrid(opts)
    configure_mailgun(opts)
  end

  @doc """
  Clears all email service request logs.
  """
  def clear_all_email_requests do
    MockServices.clear_requests(:smtp)
    MockServices.clear_requests(:sendgrid)
    MockServices.clear_requests(:mailgun)
  end

  ## Private Helpers

  defp delivery_response(:delivered) do
    "250 2.0.0 OK: queued as #{:rand.uniform(1_000_000)}"
  end

  defp delivery_response(:bounced) do
    "550 5.1.1 <recipient@example.com>: Recipient address rejected: User unknown"
  end

  defp delivery_response(:deferred) do
    "450 4.2.0 <recipient@example.com>: Recipient temporarily unavailable"
  end
end
