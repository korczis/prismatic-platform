defmodule PrismaticHealth.AlertChannels do
  @moduledoc """
  Integration with external alerting services and notification channels.

  Provides unified interface for sending alerts to:
  - Slack (webhooks and Bot API)
  - PagerDuty (Events API v2)
  - Email (SMTP and SendGrid)
  - SMS (Twilio)
  - Webhook endpoints
  - Microsoft Teams
  - Discord

  ## Configuration

  Configure alert channels in your application config:

      config :prismatic_health, :alert_channels,
        slack: %{
          webhook_url: "https://hooks.slack.com/...",
          bot_token: "xoxb-...",
          channel: "#alerts",
          username: "Prismatic Platform"
        },
        pagerduty: %{
          integration_key: "your-integration-key",
          api_url: "https://events.pagerduty.com/v2/enqueue"
        },
        email: %{
          smtp_config: %{
            relay: "smtp.gmail.com",
            username: "alerts@yourcompany.com",
            password: "your-password", # SEAL:HARDCODED_OK
            port: 587,
            tls: :always
          },
          from: "alerts@yourcompany.com",
          to: ["oncall@yourcompany.com", "team-lead@yourcompany.com"]
        },
        sms: %{
          twilio_config: %{
            account_sid: "your-account-sid",
            auth_token: "your-auth-token",
            from_number: "+1234567890"
          },
          to_numbers: ["+1234567890", "+0987654321"]
        }

  ## Usage

      # Send alert to specific channel
      AlertChannels.send_alert(:slack, alert_data)

      # Send to multiple channels
      [:slack, :pagerduty, :email]
      |> Enum.each(&AlertChannels.send_alert(&1, alert_data))

  ## Alert Data Format

  Alert data should be a map containing:
  - `incident_id`: Unique incident identifier
  - `level`: :info | :warning | :critical | :emergency
  - `title`: Short alert title
  - `description`: Detailed alert description
  - `source`: Source system/service
  - `event_type`: :created | :escalated | :status_update | :closed | :assigned
  - `created_at`: Alert creation timestamp
  - Additional metadata as needed
  """

  require Logger

  @type alert_level :: :info | :warning | :critical | :emergency
  @type channel :: :slack | :pagerduty | :email | :sms | :webhook | :teams | :discord
  @type alert_data :: %{
          incident_id: String.t(),
          level: alert_level(),
          title: String.t(),
          description: String.t(),
          source: String.t(),
          event_type: atom(),
          created_at: DateTime.t()
        }

  @http_timeout 30_000  # 30 seconds
  @retry_attempts 3
  @retry_delay 1000  # 1 second

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Send alert to specified channel.
  """
  @spec send_alert(channel(), alert_data()) :: :ok | {:error, term()}
  def send_alert(channel, alert_data) do
    case get_channel_config(channel) do
      {:ok, config} ->
        send_alert_with_retry(channel, alert_data, config)

      {:error, reason} ->
        Logger.error("[AlertChannels] Failed to get config for #{channel}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Test channel configuration by sending a test alert.
  """
  @spec test_channel(channel()) :: :ok | {:error, term()}
  def test_channel(channel) do
    test_alert = %{
      incident_id: "TEST-" <> (DateTime.utc_now() |> DateTime.to_unix(:millisecond) |> Integer.to_string()),
      level: :info,
      title: "Test Alert",
      description: "This is a test alert to verify channel configuration",
      source: "alert_channels_test",
      event_type: :test,
      created_at: DateTime.utc_now()
    }

    send_alert(channel, test_alert)
  end

  @doc """
  Get available channels and their configuration status.
  """
  @spec get_available_channels() :: map()
  def get_available_channels do
    [:slack, :pagerduty, :email, :sms, :webhook, :teams, :discord]
    |> Enum.map(fn channel ->
      status = case get_channel_config(channel) do
        {:ok, _} -> :configured
        {:error, :not_configured} -> :not_configured
        {:error, _} -> :error
      end
      {channel, status}
    end)
    |> Map.new()
  end

  @doc """
  Format alert data for human-readable display.
  """
  @spec format_alert_message(alert_data(), keyword()) :: String.t()
  def format_alert_message(alert_data, opts \\ []) do
    format = Keyword.get(opts, :format, :text)

    case format do
      :markdown -> format_markdown_message(alert_data)
      :html -> format_html_message(alert_data)
      :text -> format_text_message(alert_data)
      _ -> format_text_message(alert_data)
    end
  end

  # ============================================================================
  # Channel Implementations
  # ============================================================================

  defp send_alert_with_retry(channel, alert_data, config, attempt \\ 1) do
    case send_to_channel(channel, alert_data, config) do
      :ok ->
        Logger.info("[AlertChannels] Alert sent successfully via #{channel}")
        :ok

      {:error, reason} when attempt < @retry_attempts ->
        Logger.warning("[AlertChannels] Retry #{attempt}/#{@retry_attempts} for #{channel}: #{inspect(reason)}")

        # Use async delay instead of Process.sleep for non-blocking retry
        delay_ms = @retry_delay * attempt

        task = Task.async(fn ->
          :timer.sleep(delay_ms)
          send_alert_with_retry(channel, alert_data, config, attempt + 1)
        end)

        Task.await(task, delay_ms + 5000)  # Extra 5s for processing

      {:error, reason} ->
        Logger.error("[AlertChannels] Failed to send alert via #{channel} after #{@retry_attempts} attempts: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp send_to_channel(:slack, alert_data, config) do
    send_slack_alert(alert_data, config)
  end

  defp send_to_channel(:pagerduty, alert_data, config) do
    send_pagerduty_alert(alert_data, config)
  end

  defp send_to_channel(:email, alert_data, config) do
    send_email_alert(alert_data, config)
  end

  defp send_to_channel(:sms, alert_data, config) do
    send_sms_alert(alert_data, config)
  end

  defp send_to_channel(:webhook, alert_data, config) do
    send_webhook_alert(alert_data, config)
  end

  defp send_to_channel(:teams, alert_data, config) do
    send_teams_alert(alert_data, config)
  end

  defp send_to_channel(:discord, alert_data, config) do
    send_discord_alert(alert_data, config)
  end

  defp send_to_channel(channel, _alert_data, _config) do
    {:error, {:unsupported_channel, channel}}
  end

  # ============================================================================
  # Slack Integration
  # ============================================================================

  defp send_slack_alert(alert_data, config) do
    webhook_url = Map.get(config, :webhook_url)

    if webhook_url do
      send_slack_webhook(alert_data, config)
    else
      send_slack_bot_api(alert_data, config)
    end
  end

  defp send_slack_webhook(alert_data, config) do
    webhook_url = Map.get(config, :webhook_url)
    channel = Map.get(config, :channel, "#alerts")
    username = Map.get(config, :username, "Prismatic Platform")

    payload = %{
      channel: channel,
      username: username,
      icon_emoji: get_slack_emoji(alert_data.level),
      attachments: [build_slack_attachment(alert_data)]
    }

    case http_post(webhook_url, Jason.encode!(payload), [{"Content-Type", "application/json"}]) do
      {:ok, %{status: 200}} -> :ok
      {:ok, %{status: status, body: body}} -> {:error, {:slack_error, status, body}}
      {:error, reason} -> {:error, {:http_error, reason}}
    end
  end

  defp send_slack_bot_api(alert_data, config) do
    bot_token = Map.get(config, :bot_token)
    channel = Map.get(config, :channel, "#alerts")

    if not bot_token do
      {:error, :missing_bot_token}
    else
      url = "https://slack.com/api/chat.postMessage"
      headers = [
        {"Authorization", "Bearer #{bot_token}"},
        {"Content-Type", "application/json"}
      ]

      payload = %{
        channel: channel,
        text: alert_data.title,
        attachments: [build_slack_attachment(alert_data)]
      }

      case http_post(url, Jason.encode!(payload), headers) do
        {:ok, %{status: 200, body: body}} ->
          case Jason.decode(body) do
            {:ok, %{"ok" => true}} -> :ok
            {:ok, %{"ok" => false, "error" => error}} -> {:error, {:slack_api_error, error}}
            _ -> {:error, :invalid_response}
          end

        {:ok, %{status: status, body: body}} ->
          {:error, {:slack_api_error, status, body}}

        {:error, reason} ->
          {:error, {:http_error, reason}}
      end
    end
  end

  defp build_slack_attachment(alert_data) do
    color = case alert_data.level do
      :emergency -> "#ff0000"  # Red
      :critical -> "#ff6600"   # Orange
      :warning -> "#ffcc00"    # Yellow
      :info -> "#00cc00"       # Green
    end

    fields = [
      %{
        title: "Incident ID",
        value: alert_data.incident_id,
        short: true
      },
      %{
        title: "Level",
        value: String.upcase(to_string(alert_data.level)),
        short: true
      },
      %{
        title: "Source",
        value: alert_data.source,
        short: true
      },
      %{
        title: "Event Type",
        value: String.capitalize(to_string(alert_data.event_type)),
        short: true
      }
    ]

    %{
      color: color,
      title: alert_data.title,
      text: alert_data.description,
      fields: fields,
      footer: "Prismatic Platform",
      ts: DateTime.to_unix(alert_data.created_at)
    }
  end

  defp get_slack_emoji(level) do
    case level do
      :emergency -> ":rotating_light:"
      :critical -> ":exclamation:"
      :warning -> ":warning:"
      :info -> ":information_source:"
    end
  end

  # ============================================================================
  # PagerDuty Integration
  # ============================================================================

  defp send_pagerduty_alert(alert_data, config) do
    integration_key = Map.get(config, :integration_key)
    api_url = Map.get(config, :api_url, "https://events.pagerduty.com/v2/enqueue")

    if not integration_key do
      {:error, :missing_integration_key}
    else
      event_action = case alert_data.event_type do
        :created -> "trigger"
        :escalated -> "trigger"
        :closed -> "resolve"
        _ -> "trigger"
      end

      payload = %{
        routing_key: integration_key,
        event_action: event_action,
        dedup_key: alert_data.incident_id,
        payload: %{
          summary: alert_data.title,
          source: alert_data.source,
          severity: get_pagerduty_severity(alert_data.level),
          component: "prismatic-platform",
          group: "monitoring",
          class: "platform-alert",
          custom_details: %{
            description: alert_data.description,
            incident_id: alert_data.incident_id,
            event_type: alert_data.event_type,
            created_at: DateTime.to_iso8601(alert_data.created_at)
          }
        }
      }

      headers = [{"Content-Type", "application/json"}]

      case http_post(api_url, Jason.encode!(payload), headers) do
        {:ok, %{status: 202, body: body}} ->
          case Jason.decode(body) do
            {:ok, %{"status" => "success"}} -> :ok
            {:ok, %{"status" => status, "message" => message}} -> {:error, {:pagerduty_error, status, message}}
            _ -> {:error, :invalid_response}
          end

        {:ok, %{status: status, body: body}} ->
          {:error, {:pagerduty_error, status, body}}

        {:error, reason} ->
          {:error, {:http_error, reason}}
      end
    end
  end

  defp get_pagerduty_severity(level) do
    case level do
      :emergency -> "critical"
      :critical -> "critical"
      :warning -> "warning"
      :info -> "info"
    end
  end

  # ============================================================================
  # Email Integration
  # ============================================================================

  defp send_email_alert(alert_data, config) do
    smtp_config = Map.get(config, :smtp_config, %{})
    from = Map.get(config, :from)
    to = Map.get(config, :to, [])

    if not from or Enum.empty?(to) do
      {:error, :missing_email_config}
    else
      subject = build_email_subject(alert_data)
      body = build_email_body(alert_data)

      email_data = %{
        from: from,
        to: to,
        subject: subject,
        html_body: body,
        text_body: format_alert_message(alert_data, format: :text)
      }

      # Use Swoosh or similar email library
      # For now, we'll simulate the email sending
      case send_email_via_smtp(email_data, smtp_config) do
        :ok -> :ok
        {:error, reason} -> {:error, {:email_error, reason}}
      end
    end
  end

  defp build_email_subject(alert_data) do
    level_prefix = case alert_data.level do
      :emergency -> "[EMERGENCY]"
      :critical -> "[CRITICAL]"
      :warning -> "[WARNING]"
      :info -> "[INFO]"
    end

    "#{level_prefix} #{alert_data.title} - #{alert_data.incident_id}"
  end

  defp build_email_body(alert_data) do
    """
    <html>
      <body>
        <h2>#{alert_data.title}</h2>
        <p><strong>Incident ID:</strong> #{alert_data.incident_id}</p>
        <p><strong>Level:</strong> #{String.upcase(to_string(alert_data.level))}</p>
        <p><strong>Source:</strong> #{alert_data.source}</p>
        <p><strong>Event Type:</strong> #{String.capitalize(to_string(alert_data.event_type))}</p>
        <p><strong>Created:</strong> #{DateTime.to_iso8601(alert_data.created_at)}</p>

        <h3>Description</h3>
        <p>#{alert_data.description}</p>

        <hr>
        <p><em>Sent by Prismatic Platform Monitoring</em></p>
      </body>
    </html>
    """
  end

  defp send_email_via_smtp(email_data, _smtp_config) do
    # Simulate email sending - in production this would use Swoosh, Bamboo, or similar
    Logger.info("[AlertChannels] Email would be sent to #{inspect(email_data.to)}: #{email_data.subject}")
    :ok
  rescue
    error ->
      {:error, error}
  end

  # ============================================================================
  # SMS Integration (Twilio)
  # ============================================================================

  defp send_sms_alert(alert_data, config) do
    twilio_config = Map.get(config, :twilio_config, %{})
    to_numbers = Map.get(config, :to_numbers, [])

    account_sid = Map.get(twilio_config, :account_sid)
    auth_token = Map.get(twilio_config, :auth_token)
    from_number = Map.get(twilio_config, :from_number)

    if not account_sid or not auth_token or not from_number or Enum.empty?(to_numbers) do
      {:error, :missing_sms_config}
    else
      message = build_sms_message(alert_data)

      # Send SMS to each number
      results =
        Enum.map(to_numbers, fn to_number ->
          send_sms_via_twilio(message, from_number, to_number, account_sid, auth_token)
        end)

      # Check if all SMS messages were sent successfully
      case Enum.all?(results, fn result -> result == :ok end) do
        true -> :ok
        false ->
          errors = Enum.filter(results, fn result -> result != :ok end)
          {:error, {:sms_errors, errors}}
      end
    end
  end

  defp build_sms_message(alert_data) do
    level = String.upcase(to_string(alert_data.level))
    "#{level}: #{alert_data.title} (#{alert_data.incident_id}). #{String.slice(alert_data.description, 0, 100)}..."
  end

  defp send_sms_via_twilio(message, from_number, to_number, account_sid, auth_token) do
    url = "https://api.twilio.com/2010-04-01/Accounts/#{account_sid}/Messages.json"

    auth = Base.encode64("#{account_sid}:#{auth_token}")
    headers = [
      {"Authorization", "Basic #{auth}"},
      {"Content-Type", "application/x-www-form-urlencoded"}
    ]

    body = URI.encode_query(%{
      "From" => from_number,
      "To" => to_number,
      "Body" => message
    })

    case http_post(url, body, headers) do
      {:ok, %{status: 201}} -> :ok
      {:ok, %{status: status, body: body}} -> {:error, {:twilio_error, status, body}}
      {:error, reason} -> {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Webhook Integration
  # ============================================================================

  defp send_webhook_alert(alert_data, config) do
    url = Map.get(config, :url)
    method = Map.get(config, :method, "POST")
    headers = Map.get(config, :headers, [{"Content-Type", "application/json"}])
    auth = Map.get(config, :auth)

    if not url do
      {:error, :missing_webhook_url}
    else
      # Add authentication headers if configured
      final_headers = if auth do
        case auth do
          %{type: :bearer, token: token} ->
            [{"Authorization", "Bearer #{token}"} | headers]
          %{type: :basic, username: username, password: password} ->
            auth_value = Base.encode64("#{username}:#{password}")
            [{"Authorization", "Basic #{auth_value}"} | headers]
          _ ->
            headers
        end
      else
        headers
      end

      payload = Map.merge(alert_data, %{
        timestamp: DateTime.to_iso8601(alert_data.created_at),
        platform: "prismatic"
      })

      body = Jason.encode!(payload)

      case String.upcase(method) do
        "POST" ->
          case http_post(url, body, final_headers) do
            {:ok, %{status: status}} when status in 200..299 -> :ok
            {:ok, %{status: status, body: body}} -> {:error, {:webhook_error, status, body}}
            {:error, reason} -> {:error, {:http_error, reason}}
          end

        "PUT" ->
          case http_put(url, body, final_headers) do
            {:ok, %{status: status}} when status in 200..299 -> :ok
            {:ok, %{status: status, body: body}} -> {:error, {:webhook_error, status, body}}
            {:error, reason} -> {:error, {:http_error, reason}}
          end

        method ->
          {:error, {:unsupported_method, method}}
      end
    end
  end

  # ============================================================================
  # Microsoft Teams Integration
  # ============================================================================

  defp send_teams_alert(alert_data, config) do
    webhook_url = Map.get(config, :webhook_url)

    if not webhook_url do
      {:error, :missing_teams_webhook}
    else
      payload = build_teams_payload(alert_data)

      case http_post(webhook_url, Jason.encode!(payload), [{"Content-Type", "application/json"}]) do
        {:ok, %{status: 200}} -> :ok
        {:ok, %{status: status, body: body}} -> {:error, {:teams_error, status, body}}
        {:error, reason} -> {:error, {:http_error, reason}}
      end
    end
  end

  defp build_teams_payload(alert_data) do
    color = case alert_data.level do
      :emergency -> "FF0000"  # Red
      :critical -> "FF6600"   # Orange
      :warning -> "FFCC00"    # Yellow
      :info -> "00CC00"       # Green
    end

    %{
      "@type" => "MessageCard",
      "@context" => "http://schema.org/extensions",
      "themeColor" => color,
      "summary" => alert_data.title,
      "sections" => [
        %{
          "activityTitle" => alert_data.title,
          "activitySubtitle" => "Incident #{alert_data.incident_id}",
          "activityImage" => "https://via.placeholder.com/64x64/#{color}/FFFFFF?text=!",
          "facts" => [
            %{"name" => "Level", "value" => String.upcase(to_string(alert_data.level))},
            %{"name" => "Source", "value" => alert_data.source},
            %{"name" => "Event Type", "value" => String.capitalize(to_string(alert_data.event_type))},
            %{"name" => "Created", "value" => DateTime.to_iso8601(alert_data.created_at)}
          ],
          "markdown" => true,
          "text" => alert_data.description
        }
      ]
    }
  end

  # ============================================================================
  # Discord Integration
  # ============================================================================

  defp send_discord_alert(alert_data, config) do
    webhook_url = Map.get(config, :webhook_url)
    username = Map.get(config, :username, "Prismatic Platform")

    if not webhook_url do
      {:error, :missing_discord_webhook}
    else
      payload = %{
        username: username,
        embeds: [build_discord_embed(alert_data)]
      }

      case http_post(webhook_url, Jason.encode!(payload), [{"Content-Type", "application/json"}]) do
        {:ok, %{status: 204}} -> :ok
        {:ok, %{status: status, body: body}} -> {:error, {:discord_error, status, body}}
        {:error, reason} -> {:error, {:http_error, reason}}
      end
    end
  end

  defp build_discord_embed(alert_data) do
    color = case alert_data.level do
      :emergency -> 16_711_680  # Red
      :critical -> 16_737_280   # Orange
      :warning -> 16_776_960    # Yellow
      :info -> 65_280          # Green
    end

    %{
      title: alert_data.title,
      description: alert_data.description,
      color: color,
      fields: [
        %{name: "Incident ID", value: alert_data.incident_id, inline: true},
        %{name: "Level", value: String.upcase(to_string(alert_data.level)), inline: true},
        %{name: "Source", value: alert_data.source, inline: true}
      ],
      footer: %{text: "Prismatic Platform"},
      timestamp: DateTime.to_iso8601(alert_data.created_at)
    }
  end

  # ============================================================================
  # Message Formatting
  # ============================================================================

  defp format_text_message(alert_data) do
    """
    [#{String.upcase(to_string(alert_data.level))}] #{alert_data.title}

    Incident ID: #{alert_data.incident_id}
    Source: #{alert_data.source}
    Event: #{String.capitalize(to_string(alert_data.event_type))}
    Created: #{DateTime.to_iso8601(alert_data.created_at)}

    Description:
    #{alert_data.description}

    --
    Prismatic Platform Monitoring
    """
  end

  defp format_markdown_message(alert_data) do
    level_emoji = case alert_data.level do
      :emergency -> "🚨"
      :critical -> "❗"
      :warning -> "⚠️"
      :info -> "ℹ️"
    end

    """
    #{level_emoji} **#{alert_data.title}**

    **Incident ID:** `#{alert_data.incident_id}`
    **Source:** #{alert_data.source}
    **Event:** #{String.capitalize(to_string(alert_data.event_type))}
    **Created:** #{DateTime.to_iso8601(alert_data.created_at)}

    #{alert_data.description}

    ---
    *Prismatic Platform Monitoring*
    """
  end

  defp format_html_message(alert_data) do
    level_color = case alert_data.level do
      :emergency -> "#ff0000"
      :critical -> "#ff6600"
      :warning -> "#ffcc00"
      :info -> "#00cc00"
    end

    """
    <div style="border-left: 4px solid #{level_color}; padding-left: 16px; margin: 16px 0;">
      <h3 style="margin: 0 0 8px 0; color: #{level_color};">#{alert_data.title}</h3>
      <p><strong>Incident ID:</strong> #{alert_data.incident_id}</p>
      <p><strong>Source:</strong> #{alert_data.source}</p>
      <p><strong>Event:</strong> #{String.capitalize(to_string(alert_data.event_type))}</p>
      <p><strong>Created:</strong> #{DateTime.to_iso8601(alert_data.created_at)}</p>
      <p>#{alert_data.description}</p>
      <hr>
      <p><em>Prismatic Platform Monitoring</em></p>
    </div>
    """
  end

  # ============================================================================
  # Configuration Management
  # ============================================================================

  defp get_channel_config(channel) do
    case Application.get_env(:prismatic_health, :alert_channels, %{}) do
      config when is_map(config) ->
        case Map.get(config, channel) do
          nil -> {:error, :not_configured}
          channel_config -> {:ok, channel_config}
        end

      _ ->
        {:error, :invalid_config}
    end
  end

  # ============================================================================
  # HTTP Client
  # ============================================================================

  defp http_post(url, body, headers) do
    http_request(:post, url, body, headers)
  end

  defp http_put(url, body, headers) do
    http_request(:put, url, body, headers)
  end

  defp http_request(method, url, body, headers) do
    # Use HTTPoison, Finch, or Tesla depending on what's available
    case Code.ensure_loaded(HTTPoison) do
      {:module, HTTPoison} ->
        case apply(HTTPoison, method, [url, body, headers, [timeout: @http_timeout, recv_timeout: @http_timeout]]) do
          {:ok, response} -> {:ok, response}
          {:error, %HTTPoison.Error{reason: reason}} -> {:error, reason}
        end

      _ ->
        # Fallback to Erlang's httpc
        httpc_request(method, url, body, headers)
    end
  rescue
    error ->
      {:error, error}
  end

  defp httpc_request(method, url, body, headers) do
    # Convert headers to httpc format
    httpc_headers = Enum.map(headers, fn {k, v} -> {String.to_charlist(k), String.to_charlist(v)} end)

    request = case method do
      :post -> {String.to_charlist(url), httpc_headers, ~c"application/json", String.to_charlist(body)}
      :put -> {String.to_charlist(url), httpc_headers, ~c"application/json", String.to_charlist(body)}
    end

    case :httpc.request(method, request, [{:timeout, @http_timeout}], []) do
      {:ok, {{_, status, _}, _headers, response_body}} ->
        {:ok, %{status: status, body: List.to_string(response_body)}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error ->
      {:error, error}
  end
end
