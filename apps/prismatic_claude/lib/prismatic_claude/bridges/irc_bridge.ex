defmodule PrismaticClaude.Bridges.IRCBridge do
  @moduledoc """
  IRC bridge for society orchestration with guardrails and anti-loop protection.

  Features:
  - Outbound summaries of society launches and results
  - Inbound !mendel command processing with permission checking
  - Anti-loop token generation and verification
  - Policy-based message filtering and rate limiting
  - Real-time status updates with formatted output

  Guardrails:
  - Only sends summaries, never full content
  - Commands require authorized users/channels
  - Anti-loop tokens prevent command recursion
  - Rate limiting prevents spam and abuse
  - Policy validation for all communications

  Integration with society orchestration allows automated
  notifications and remote monitoring capabilities.
  """

  use GenServer
  require Logger

  alias PrismaticClaude.Societies.Audit
  alias PrismaticClaude.Guardrails

  @default_rate_limit_window 60_000  # 1 minute
  @default_rate_limit_count 10
  @anti_loop_token_ttl 300_000  # 5 minutes

  # Client API

  @doc """
  Send society launch summary to configured IRC channels.

  Only sends high-level summary information, never full content.
  Includes anti-loop token to prevent command recursion.

  ## Examples

      iex> IRCBridge.send_society_summary(%{
      ...>   society_id: "lamas",
      ...>   status: "launched",
      ...>   agents_count: 3,
      ...>   session_id: "session_123"
      ...> })
      :ok
  """
  @spec send_society_summary(map()) :: :ok | {:error, term()}
  def send_society_summary(summary) do
    GenServer.cast(__MODULE__, {:send_summary, summary})
  end

  @doc """
  Process inbound IRC command with authorization and guardrails.

  Supported commands:
  - !mendel status <session_id>
  - !mendel cancel <session_id>
  - !mendel list active
  - !mendel help

  ## Examples

      iex> IRCBridge.process_inbound_command("!mendel status session_123", %{
      ...>   channel: "#ops",
      ...>   user: "admin",
      ...>   timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      ...> })
      {:ok, "Society session_123: Running (3/5 agents completed)"}

      iex> IRCBridge.process_inbound_command("!mendel unauthorized", %{
      ...>   channel: "#random",
      ...>   user: "guest"
      ...> })
      {:error, :unauthorized}
  """
  @spec process_inbound_command(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def process_inbound_command(command, context) do
    GenServer.call(__MODULE__, {:process_command, command, context}, 30_000)
  end

  @doc """
  Generate anti-loop token for embedding in IRC messages.

  Tokens are time-limited and session-specific to prevent
  command loops when IRC bots forward messages.

  ## Examples

      iex> IRCBridge.generate_anti_loop_token("session_123")
      "ARCHER-A1B2C3D4"
  """
  @spec generate_anti_loop_token(String.t()) :: String.t()
  def generate_anti_loop_token(session_id) do
    GenServer.call(__MODULE__, {:generate_token, session_id}, 30_000)
  end

  @doc """
  Verify anti-loop token validity.

  ## Examples

      iex> IRCBridge.verify_anti_loop_token("ARCHER-A1B2C3D4", "session_123")
      {:ok, :valid}

      iex> IRCBridge.verify_anti_loop_token("EXPIRED-TOKEN", "session_123")
      {:error, :expired}
  """
  @spec verify_anti_loop_token(String.t(), String.t()) :: {:ok, :valid} | {:error, term()}
  def verify_anti_loop_token(token, session_id) do
    GenServer.call(__MODULE__, {:verify_token, token, session_id}, 30_000)
  end

  @doc """
  Update IRC bridge configuration and policies.

  ## Configuration Options

  - `:enabled` - Enable/disable IRC bridge
  - `:channels` - List of authorized channels
  - `:users` - List of authorized users
  - `:rate_limit` - Rate limiting configuration
  - `:summary_template` - Message formatting template

  ## Examples

      iex> IRCBridge.update_config(%{
      ...>   enabled: true,
      ...>   channels: ["#ops", "#monitoring"],
      ...>   users: ["admin", "operator"],
      ...>   rate_limit: %{window: 60000, count: 10}
      ...> })
      :ok
  """
  @spec update_config(map()) :: :ok | {:error, term()}
  def update_config(config) do
    GenServer.call(__MODULE__, {:update_config, config}, 30_000)
  end

  # GenServer Implementation

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

    iex> PrismaticClaude.Bridges.IRCBridge.start_link(arg_1)
    result

    iex> PrismaticClaude.Bridges.IRCBridge.start_link(arg_2)
    result

    iex> PrismaticClaude.Bridges.IRCBridge.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticClaude.Bridges.IRCBridge.init([])
    result

    iex> PrismaticClaude.Bridges.IRCBridge.init([])
    result

    iex> PrismaticClaude.Bridges.IRCBridge.init([])
    result
  """
  def init(_opts) do
    # Load configuration from policies
    config = load_irc_policy()

    # Subscribe to society events if enabled
    if config.enabled do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies")
    end

    state = %{
      config: config,
      rate_limiter: %{},
      anti_loop_tokens: %{},
      message_history: []
    }

    {:ok, state}
  end

  @impl true
  def handle_cast({:send_summary, summary}, state) do
    if state.config.enabled do
      case send_irc_summary(summary, state) do
        :ok ->
          # Record audit event
          Audit.record_event(summary.session_id, "irc.summary.sent", %{
            society: summary.society_id,
            channels: state.config.channels,
            message_size: estimate_message_size(summary)
          })

          # Emit telemetry
          :telemetry.execute([:irc, :relay, :sent], %{bytes: estimate_message_size(summary)}, %{
            room: hd(state.config.channels),
            topic: "society_summary"
          })

        {:error, reason} ->
          Logger.error("Failed to send IRC summary: #{inspect(reason)}")
      end
    end

    {:noreply, state}
  end

  @impl true
  def handle_call({:process_command, command, context}, _from, state) do
    result =
      with {:allow, _} <- Guardrails.check_irc(:subscribe, %{channel: context.channel, message: command}),
           :ok <- check_authorization(context, state.config),
           :ok <- check_rate_limit(context, state),
           {:ok, parsed_command} <- parse_mendel_command(command),
           :ok <- validate_anti_loop_token(parsed_command, context),
           {:ok, response} <- execute_command(parsed_command, context) do
        # Record successful command execution
        Audit.record_event("irc_command", "irc.command.executed", %{
          command: command,
          user: context.user,
          channel: context.channel,
          success: true
        })

        {:ok, response}
      else
        {:deny, reason} ->
          # Guardrails denied
          Audit.record_event("irc_command", "irc.command.guardrails_denied", %{
            command: command,
            user: context.user,
            channel: context.channel,
            reason: reason
          })

          {:error, {:guardrails_denied, reason}}

        {:error, reason} ->
          # Record failed command attempt
          Audit.record_event("irc_command", "irc.command.failed", %{
            command: command,
            user: context.user,
            channel: context.channel,
            reason: reason
          })

          {:error, reason}
      end

    # Update rate limiter
    updated_state = update_rate_limiter(state, context)

    {:reply, result, updated_state}
  end

  @impl true
  def handle_call({:generate_token, session_id}, _from, state) do
    token = generate_token(session_id)
    expires_at = DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), @anti_loop_token_ttl, :millisecond)

    token_data = %{
      session_id: session_id,
      expires_at: expires_at,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    updated_tokens = Map.put(state.anti_loop_tokens, token, token_data)
    updated_state = %{state | anti_loop_tokens: updated_tokens}

    {:reply, token, updated_state}
  end

  @impl true
  def handle_call({:verify_token, token, session_id}, _from, state) do
    result =
      case Map.get(state.anti_loop_tokens, token) do
        nil ->
          {:error, :not_found}

        token_data ->
          cond do
            token_data.session_id != session_id ->
              {:error, :session_mismatch}

            DateTime.compare(DateTime.utc_now() |> DateTime.truncate(:second), token_data.expires_at) == :gt ->
              {:error, :expired}

            true ->
              {:ok, :valid}
          end
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:update_config, new_config}, _from, state) do
    updated_config = Map.merge(state.config, new_config)

    # Persist configuration
    persist_irc_config(updated_config)

    # Update subscriptions if enabled status changed
    if state.config.enabled != updated_config.enabled do
      if updated_config.enabled do
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies")
      else
        Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "societies")
      end
    end

    updated_state = %{state | config: updated_config}

    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_info({:society_progress, progress}, state) do
    if state.config.enabled and should_send_progress_update?(progress, state) do
      summary = %{
        type: "progress_update",
        society_id: progress.society_id || "unknown",
        session_id: progress.session_id,
        completed: progress.completed,
        total: progress.total,
        status: progress.status
      }

      send_irc_summary(summary, state)
    end

    {:noreply, state}
  end

  @impl true
  def handle_info({:society_launch_completed, result}, state) do
    if state.config.enabled do
      summary = %{
        type: "launch_completed",
        society_id: result.society_id,
        session_id: result.session_id,
        duration_ms: result.duration_ms,
        runs_total: result.runs_total,
        status: "completed"
      }

      send_irc_summary(summary, state)
    end

    {:noreply, state}
  end

  # Periodic cleanup of expired tokens
  @impl true
  @spec handle_info(term(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PrismaticClaude.Bridges.IRCBridge.handle_info(arg_1, %{})
    result

    iex> PrismaticClaude.Bridges.IRCBridge.handle_info(arg_2, %{})
    result

    iex> PrismaticClaude.Bridges.IRCBridge.handle_info(arg_3, %{})
    result
  """
  def handle_info(:cleanup_tokens, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    cleaned_tokens = Enum.reject(state.anti_loop_tokens, fn {_token, data} ->
      DateTime.compare(now, data.expires_at) == :gt
    end) |> Enum.into(%{})

    # Schedule next cleanup
    Process.send_after(self(), :cleanup_tokens, 60_000)

    {:noreply, %{state | anti_loop_tokens: cleaned_tokens}}
  end

  # Private Implementation

  defp load_irc_policy do
    policy_path = ".claude/policies/irc_policy.yaml"

    default_policy = %{
      enabled: false,
      channels: ["#prismatic-ops"],
      users: ["admin", "operator"],
      rate_limit: %{
        window: @default_rate_limit_window,
        count: @default_rate_limit_count
      },
      summary_template: "[PRISMATIC] Society {{society_id}}: {{status}} - {{details}}",
      authorized_commands: ["status", "cancel", "list", "help"]
    }

    # Try to load from file system
    case File.read(policy_path) do
      {:ok, yaml_content} ->
        case parse_yaml_policy(yaml_content) do
          {:ok, policy} ->
            Logger.info("IRC Bridge: Loaded policy from #{policy_path}")
            Map.merge(default_policy, policy)

          {:error, reason} ->
            Logger.warning("IRC Bridge: Failed to parse policy YAML: #{inspect(reason)}, using defaults")
            default_policy
        end

      {:error, :enoent} ->
        Logger.debug("IRC Bridge: No policy file found at #{policy_path}, using defaults")
        default_policy

      {:error, reason} ->
        Logger.warning("IRC Bridge: Failed to read policy file: #{inspect(reason)}, using defaults")
        default_policy
    end
  end

  defp parse_yaml_policy(yaml_content) do
    # Simple JSON-like YAML parsing (subset)
    # For production, would use a proper YAML parser like :yamerl
    # For now, support JSON format as fallback
    case Jason.decode(yaml_content) do
      {:ok, parsed} ->
        policy = %{
          enabled: Map.get(parsed, "enabled", false),
          channels: Map.get(parsed, "channels", ["#prismatic-ops"]),
          users: Map.get(parsed, "users", ["admin"]),
          rate_limit: parse_rate_limit(Map.get(parsed, "rate_limit", %{})),
          summary_template: Map.get(parsed, "summary_template", "[PRISMATIC] {{society_id}}: {{status}}"),
          authorized_commands: Map.get(parsed, "authorized_commands", ["status", "help"])
        }
        {:ok, policy}

      {:error, _} ->
        # YAML parsing would go here with proper YAML parser
        {:error, :yaml_parsing_not_implemented}
    end
  end

  defp parse_rate_limit(rate_limit_config) when is_map(rate_limit_config) do
    %{
      window: Map.get(rate_limit_config, "window", @default_rate_limit_window),
      count: Map.get(rate_limit_config, "count", @default_rate_limit_count)
    }
  end

  defp parse_rate_limit(_), do: %{window: @default_rate_limit_window, count: @default_rate_limit_count}

  defp send_irc_summary(summary, state) do
    message = format_summary_message(summary, state.config.summary_template)

    # Add anti-loop token if this is a society operation
    message_with_token =
      if Map.get(summary, :session_id) do
        token = generate_token(summary.session_id)
        "#{message} [Token: #{token}]"
      else
        message
      end

    # Check guardrails before sending
    channel = hd(state.config.channels)
    case Guardrails.check_irc(:publish, %{channel: channel, message: message_with_token}) do
      {:allow, _reason} ->
        # Send to all configured channels
        send_results = Enum.map(state.config.channels, fn target_channel ->
          send_irc_message(target_channel, message_with_token, state)
        end)

        # Check if all sends succeeded
        if Enum.all?(send_results, fn result -> result == :ok end) do
          Logger.info("IRC Bridge: Sent to #{length(state.config.channels)} channels")
          :ok
        else
          failed = Enum.count(send_results, fn result -> result != :ok end)
          Logger.warning("IRC Bridge: #{failed} channel sends failed")
          {:error, {:partial_send_failure, failed}}
        end

      {:deny, reason} ->
        Logger.warning("IRC Bridge: Message blocked by guardrails: #{reason}")
        {:error, {:guardrails_denied, reason}}
    end
  end

  defp send_irc_message(channel, message, state) do
    # IRC message sending implementation
    # In production, this would use an IRC client library like ExIRC
    # For now, we'll emit telemetry and log the message

    # Emit telemetry for monitoring
    :telemetry.execute([:irc_bridge, :message, :sent], %{
      message_size: byte_size(message)
    }, %{
      channel: channel,
      bridge_id: state.bridge_id
    })

    # In production, would send via IRC client:
    # case ExIRC.Client.msg(state.irc_client, :privmsg, channel, message) do
    #   :ok -> :ok
    #   {:error, reason} -> {:error, reason}
    # end

    # For now, log the message (staging/development mode)
    Logger.info("IRC Bridge: [#{channel}] #{message}")
    :ok
  rescue
    error ->
      Logger.error("IRC Bridge: Failed to send message to #{channel}: #{inspect(error)}")
      {:error, {:send_failed, error}}
  end

  defp check_authorization(context, config) do
    authorized_channel = context.channel in config.channels
    authorized_user = context.user in config.users

    if authorized_channel and authorized_user do
      :ok
    else
      {:error, :unauthorized}
    end
  end

  defp check_rate_limit(context, state) do
    key = {context.user, context.channel}
    now = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(:millisecond)
    window = state.config.rate_limit.window
    limit = state.config.rate_limit.count

    case Map.get(state.rate_limiter, key) do
      nil ->
        :ok

      {first_request, count} ->
        if now - first_request < window do
          if count < limit do
            :ok
          else
            {:error, :rate_limited}
          end
        else
          :ok
        end
    end
  end

  defp parse_mendel_command("!mendel " <> rest) do
    case String.split(rest, " ", trim: true) do
      ["status", session_id] ->
        {:ok, %{action: :status, session_id: session_id}}

      ["cancel", session_id] ->
        {:ok, %{action: :cancel, session_id: session_id}}

      ["list", "active"] ->
        {:ok, %{action: :list_active}}

      ["help"] ->
        {:ok, %{action: :help}}

      _ ->
        {:error, :invalid_command}
    end
  end

  defp parse_mendel_command(_), do: {:error, :invalid_command}

  defp validate_anti_loop_token(parsed_command, context) do
    # Check if message contains anti-loop token to prevent loops
    case extract_anti_loop_token(Map.get(context, :raw_message) || "") do
      nil ->
        :ok

      token ->
        case verify_anti_loop_token(token, Map.get(parsed_command, :session_id) || "unknown") do
          {:ok, :valid} -> {:error, :anti_loop_detected}
          _ -> :ok
        end
    end
  end

  defp extract_anti_loop_token(message) do
    case Regex.run(~r/\[Token: (ARCHER-[A-F0-9]+)\]/, message) do
      [_, token] -> token
      _ -> nil
    end
  end

  defp execute_command(%{action: :status, session_id: session_id}, _context) do
    case PrismaticClaude.Societies.Orchestrator.get_status(session_id) do
      {:ok, status} ->
        response = format_status_response(status)
        {:ok, response}

      {:error, :not_found} ->
        {:ok, "Session #{session_id} not found"}
    end
  end

  defp execute_command(%{action: :cancel, session_id: session_id}, _context) do
    case PrismaticClaude.Societies.Orchestrator.cancel_session(session_id) do
      :ok ->
        {:ok, "Session #{session_id} cancelled"}

      {:error, reason} ->
        {:ok, "Failed to cancel #{session_id}: #{reason}"}
    end
  end

  defp execute_command(%{action: :list_active}, _context) do
    sessions = PrismaticClaude.Societies.Orchestrator.list_active_sessions()
    response = format_active_sessions_response(sessions)
    {:ok, response}
  end

  defp execute_command(%{action: :help}, _context) do
    help_text = """
    Mendel IRC Commands:
    !mendel status <session_id> - Get session status
    !mendel cancel <session_id> - Cancel active session
    !mendel list active - List all active sessions
    !mendel help - Show this help
    """

    {:ok, help_text}
  end

  defp generate_token(session_id) do
    # Create deterministic but unpredictable token
    hash_input = "#{session_id}#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(:millisecond)}#{:crypto.strong_rand_bytes(4)}"
    hash = :crypto.hash(:sha256, hash_input)
    token_suffix = hash |> binary_part(0, 4) |> Base.encode16()
    "ARCHER-#{token_suffix}"
  end

  defp update_rate_limiter(state, context) do
    key = {context.user, context.channel}
    now = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(:millisecond)
    window = state.config.rate_limit.window

    updated_limiter =
      case Map.get(state.rate_limiter, key) do
        nil ->
          Map.put(state.rate_limiter, key, {now, 1})

        {first_request, count} ->
          if now - first_request < window do
            Map.put(state.rate_limiter, key, {first_request, count + 1})
          else
            Map.put(state.rate_limiter, key, {now, 1})
          end
      end

    %{state | rate_limiter: updated_limiter}
  end

  defp should_send_progress_update?(progress, _state) do
    # Only send updates for significant progress milestones
    # to avoid spamming IRC channels
    case progress do
      %{completed: c, total: t} when c > 0 ->
        percent = trunc(c / t * 100)
        percent in [25, 50, 75, 100] or rem(c, 10) == 0

      _ ->
        false
    end
  end

  defp format_summary_message(summary, template) do
    case summary.type do
      "progress_update" ->
        percent = trunc(summary.completed / summary.total * 100)
        String.replace(template, "{{details}}", "Progress #{percent}% (#{summary.completed}/#{summary.total})")

      "launch_completed" ->
        String.replace(template, "{{details}}", "Completed in #{summary.duration_ms}ms (#{summary.runs_total} runs)")

      _ ->
        String.replace(template, "{{details}}", "Status: #{summary.status}")
    end
    |> String.replace("{{society_id}}", summary.society_id)
    |> String.replace("{{status}}", summary.status)
  end

  defp format_status_response(status) do
    "Society #{status.society_id}: #{status.status} - #{status.active_runs_count} active runs, #{status.completed_runs_count}/#{status.total_planned_runs} completed"
  end

  defp format_active_sessions_response(sessions) do
    if Enum.empty?(sessions) do
      "No active society sessions"
    else
      session_summaries = Enum.map(sessions, fn session ->
        "#{session.id} (#{session.society_id}): #{session.status} #{session.progress_percent}%"
      end)

      "Active sessions: " <> Enum.join(session_summaries, ", ")
    end
  end

  defp estimate_message_size(summary) do
    # Rough estimate of IRC message size
    summary
    |> inspect()
    |> String.length()
  end

  defp persist_irc_config(config) do
    # Persist IRC configuration to storage for durability
    scope = "irc_bridge"
    key = "config.json"

    config_data = %{
      enabled: config.enabled,
      channels: config.channels,
      users: config.users,
      rate_limit: config.rate_limit,
      summary_template: config.summary_template,
      authorized_commands: config.authorized_commands,
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    case Jason.encode(config_data) do
      {:ok, json} ->
        case PrismaticClaude.Storage.write(scope, key, json) do
          :ok ->
            Logger.info("IRC Bridge: Configuration persisted to storage")
            :ok

          {:error, reason} ->
            Logger.error("IRC Bridge: Failed to persist config: #{inspect(reason)}")
            {:error, reason}
        end

      {:error, reason} ->
        Logger.error("IRC Bridge: Failed to encode config: #{inspect(reason)}")
        {:error, {:encode_error, reason}}
    end
  end
end
