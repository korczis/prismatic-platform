defmodule PrismaticClaude.Guardrails do
  @moduledoc """
  Policy enforcement for IRC and MCP bridge operations.

  Provides allow/deny decisions based on operation type, content patterns,
  and configured policies to prevent unauthorized or dangerous operations.

  ## Usage

      iex> Guardrails.check_irc(:publish, %{channel: "#general", message: "Hello"})
      {:allow, "Message content is safe"}

      iex> Guardrails.check_mcp(:filesystem_write, %{path: "/etc/passwd"})
      {:deny, "Forbidden path: system configuration file"}

  ## Telemetry

  Emits:
  - `[:prismatic_claude, :guardrails, :violation]` - `%{channel: string, reason: string, artifact_ref: string}`
  """

  require Logger

  @type decision :: {:allow, String.t()} | {:deny, String.t()}
  @type operation :: atom()
  @type params :: map()

  # IRC Policy Rules
  @forbidden_irc_patterns [
    ~r/rm\s+-rf/i,
    ~r/sudo/i,
    ~r/password\s*[:=]/i,
    ~r/api[_-]?key\s*[:=]/i,
    ~r/secret\s*[:=]/i,
    ~r/token\s*[:=]/i
  ]

  @allowed_irc_channels [
    "#general",
    "#mycelium",
    "#mendel",
    "#experiments",
    "#notifications"
  ]

  # MCP Policy Rules
  @forbidden_mcp_paths [
    "/etc/",
    "/sys/",
    "/proc/",
    "~/.ssh/",
    "/root/"
  ]

  @forbidden_mcp_operations [
    :filesystem_delete,
    :system_shutdown,
    :network_scan,
    :credential_access
  ]

  @allowed_mcp_operations [
    :filesystem_read,
    :filesystem_list,
    :http_get,
    :search,
    :blackboard_read,
    :blackboard_write
  ]

  @doc """
  Checks if an IRC operation is allowed.

  ## Parameters

    * `operation` - The IRC operation type (`:publish`, `:subscribe`, `:kick`, etc.)
    * `params` - Operation parameters (channel, message, user, etc.)

  ## Returns

    * `{:allow, reason}` - Operation is permitted
    * `{:deny, reason}` - Operation is blocked
  """
  @spec check_irc(operation(), params()) :: decision()
  @doc """
  Checks irc given operation and given params.

    iex> PrismaticClaude.Guardrails.check_irc(arg_1, %{})
    result

    iex> PrismaticClaude.Guardrails.check_irc(arg_2, %{})
    result

    iex> PrismaticClaude.Guardrails.check_irc(arg_3, %{})
    result
  """
  def check_irc(operation, params) do
    with {:ok, _} <- check_irc_channel(params),
         {:ok, _} <- check_irc_content(params),
         {:ok, _} <- check_irc_operation(operation, params) do
      {:allow, "IRC operation permitted"}
    else
      {:error, reason} ->
        emit_violation("irc", reason, inspect(params))
        {:deny, reason}
    end
  end

  @doc """
  Checks if an MCP operation is allowed.

  ## Parameters

    * `operation` - The MCP operation type (`:filesystem_read`, `:http_get`, etc.)
    * `params` - Operation parameters (path, url, query, etc.)

  ## Returns

    * `{:allow, reason}` - Operation is permitted
    * `{:deny, reason}` - Operation is blocked
  """
  @spec check_mcp(operation(), params()) :: decision()
  @doc """
  Checks mcp given operation and given params.

    iex> PrismaticClaude.Guardrails.check_mcp(arg_1, %{})
    result

    iex> PrismaticClaude.Guardrails.check_mcp(arg_2, %{})
    result

    iex> PrismaticClaude.Guardrails.check_mcp(arg_3, %{})
    result
  """
  def check_mcp(operation, params) do
    with {:ok, _} <- check_mcp_operation(operation),
         {:ok, _} <- check_mcp_path(params),
         {:ok, _} <- check_mcp_params(params) do
      {:allow, "MCP operation permitted"}
    else
      {:error, reason} ->
        emit_violation("mcp", reason, inspect(params))
        {:deny, reason}
    end
  end

  # Private helpers - IRC

  defp check_irc_channel(%{channel: channel}) when is_binary(channel) do
    if channel in @allowed_irc_channels do
      {:ok, "Channel allowed"}
    else
      {:error, "Forbidden IRC channel: #{channel}"}
    end
  end

  defp check_irc_channel(_params), do: {:error, "IRC channel not specified"}

  defp check_irc_content(%{message: message}) when is_binary(message) do
    forbidden = Enum.find(@forbidden_irc_patterns, fn pattern ->
      Regex.match?(pattern, message)
    end)

    if forbidden do
      {:error, "Forbidden content pattern detected"}
    else
      {:ok, "Content safe"}
    end
  end

  defp check_irc_content(_params), do: {:ok, "No content to check"}

  defp check_irc_operation(:publish, _params), do: {:ok, "Publish allowed"}
  defp check_irc_operation(:subscribe, _params), do: {:ok, "Subscribe allowed"}

  defp check_irc_operation(:kick, _params),
    do: {:error, "IRC kick operation requires explicit approval"}

  defp check_irc_operation(:ban, _params),
    do: {:error, "IRC ban operation forbidden"}

  defp check_irc_operation(op, _params),
    do: {:error, "Unknown IRC operation: #{op}"}

  # Private helpers - MCP

  defp check_mcp_operation(operation) do
    cond do
      operation in @forbidden_mcp_operations ->
        {:error, "Forbidden MCP operation: #{operation}"}

      operation in @allowed_mcp_operations ->
        {:ok, "Operation allowed"}

      true ->
        {:error, "Unknown MCP operation: #{operation}"}
    end
  end

  defp check_mcp_path(%{path: path}) when is_binary(path) do
    forbidden = Enum.find(@forbidden_mcp_paths, fn forbidden_path ->
      String.starts_with?(path, forbidden_path)
    end)

    if forbidden do
      {:error, "Forbidden path: #{forbidden}"}
    else
      {:ok, "Path allowed"}
    end
  end

  defp check_mcp_path(_params), do: {:ok, "No path to check"}

  defp check_mcp_params(%{url: url}) when is_binary(url) do
    # Basic URL validation - no file:// or other dangerous schemes
    if String.starts_with?(url, ["http://", "https://"]) do
      {:ok, "URL scheme allowed"}
    else
      {:error, "Forbidden URL scheme"}
    end
  end

  defp check_mcp_params(_params), do: {:ok, "Params valid"}

  # Telemetry

  defp emit_violation(channel, reason, artifact_ref) do
    Logger.warning("[Guardrails] Violation: #{channel} - #{reason}")

    # Record to metrics aggregator
    channel_atom = if is_binary(channel), do: String.to_existing_atom(channel), else: channel
    PrismaticClaude.Telemetry.Metrics.record_violation(channel_atom, reason)

    :telemetry.execute(
      [:prismatic_claude, :guardrails, :violation],
      %{count: 1},
      %{
        channel: channel,
        reason: reason,
        artifact_ref: artifact_ref,
        timestamp: System.system_time(:second)
      }
    )
  end
end
