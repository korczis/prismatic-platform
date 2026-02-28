defmodule Prismatic.Commands.InvestigateCommand do
  @moduledoc """
  Slash command `/investigate` for starting due diligence investigations from chat.

  ## Usage

      /investigate REDACTED s.r.o.
      /investigate ico:24138819
      /investigate {"name": "REDACTED s.r.o.", "ico": "24138819"}

  ## Behavior

  Starts a new investigation via `DueDiligenceSociety` and returns:
  - Investigation ID (shortened to first 8 chars for display)
  - Link to investigation page
  - Active providers
  - Estimated completion time

  ## Example Response

      Investigation started: #0f6a18ec
      View progress: /dd/0f6a18ec408d5b0d0c228bd4bc98203a
      Providers: StubBasicProfile
      ETA: ~1 minute

  ## Integration

  This command is designed to be called from:
  - Chat interfaces (IRC-style)
  - CLI tools
  - API endpoints
  - LiveView forms
  """

  alias Prismatic.Agents.Societies.DueDiligenceSociety

  @doc """
  Executes the `/investigate` command.

  ## Parameters

  - `subject` - String or map describing the investigation target
  - `opts` - Keyword list of options
    - `:format` - Response format (`:text` or `:json`), default `:text`
    - `:channel` - Chat channel for notifications (optional)

  ## Returns

  - `{:ok, response}` - Command executed successfully
  - `{:error, reason}` - Failed to start investigation

  ## Examples

      iex> execute("REDACTED s.r.o.")
      {:ok, "Investigation started: #0f6a18ec\\nView: /dd/0f6a18ec408d5b0d0c228bd4bc98203a"}

      iex> execute(%{name: "REDACTED s.r.o.", ico: "24138819"}, format: :json)
      {:ok, %{investigation_id: "0f6a18ec...", url: "/dd/0f6a18ec...", status: "running"}}
  """
  @spec execute(String.t() | map(), keyword()) :: {:ok, String.t() | map()} | {:error, term()}
  def execute(subject, opts \\ []) do
    format = Keyword.get(opts, :format, :text)

    case DueDiligenceSociety.start(subject) do
      {:ok, investigation_id} ->
        response = build_response(investigation_id, subject, format)
        maybe_notify_channel(investigation_id, opts)
        {:ok, response}

      {:error, _reason} = error ->
        error
    end
  end

  @doc """
  Parses command arguments from chat input.

  ## Examples

      iex> parse_args("/investigate REDACTED s.r.o.")
      {:ok, "REDACTED s.r.o."}

      iex> parse_args("/investigate ico:24138819")
      {:ok, %{ico: "24138819"}}

      iex> parse_args("/investigate {\\\"name\\\": \\\"REDACTED\\\"}")
      {:ok, %{"name" => "REDACTED"}}
  """
  @spec parse_args(String.t()) :: {:ok, String.t() | map()} | {:error, :invalid_args}
  def parse_args(command_string) do
    # Remove `/investigate` prefix and trim
    args =
      command_string
      |> String.replace(~r/^\/investigate\s*/i, "")
      |> String.trim()

    cond do
      # Empty args
      args == "" ->
        {:error, :invalid_args}

      # JSON object
      String.starts_with?(args, "{") ->
        case Jason.decode(args) do
          {:ok, map} -> {:ok, map}
          {:error, _} -> {:error, :invalid_args}
        end

      # Key-value format (ico:12345)
      String.contains?(args, ":") && !String.contains?(args, " ") ->
        parse_key_value(args)

      # Plain string
      true ->
        {:ok, args}
    end
  end

  # Private functions

  defp parse_key_value(args) do
    case String.split(args, ":", parts: 2) do
      [key, value] when key in ["ico", "name", "country"] ->
        # SECURITY: Map string to whitelisted atom to prevent atom table exhaustion
        key_atom =
          case key do
            "ico" -> :ico
            "name" -> :name
            "country" -> :country
          end

        {:ok, %{key_atom => value}}

      _ ->
        {:error, :invalid_args}
    end
  end

  defp build_response(investigation_id, subject, :text) do
    short_id = String.slice(investigation_id, 0, 8)
    subject_display = format_subject(subject)

    """
    🔍 Investigation started: ##{short_id}
    📊 Subject: #{subject_display}
    🔗 View progress: /dd/#{investigation_id}
    ⚙️  Providers: StubBasicProfile
    ⏱️  ETA: ~1 minute
    """
    |> String.trim()
  end

  defp build_response(investigation_id, subject, :json) do
    %{
      investigation_id: investigation_id,
      subject: subject,
      url: "/dd/#{investigation_id}",
      status: "running",
      providers: ["stub_basic_profile"],
      eta_seconds: 60
    }
  end

  defp format_subject(subject) when is_binary(subject), do: subject
  defp format_subject(%{name: name}), do: name
  defp format_subject(%{"name" => name}), do: name
  defp format_subject(subject), do: inspect(subject)

  defp maybe_notify_channel(investigation_id, opts) do
    case Keyword.get(opts, :channel) do
      nil ->
        :ok

      channel ->
        # Broadcast to chat channel via PubSub
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "chat:#{channel}",
          {:investigation_started, investigation_id}
        )
    end
  end

  @doc """
  Returns command help text.
  """
  @spec help() :: String.t()
  def help do
    """
    `/investigate` - Start a due diligence investigation

    **Usage:**
      /investigate <subject>
      /investigate ico:<ico_number>
      /investigate {"name": "Company", "ico": "12345"}

    **Examples:**
      /investigate REDACTED s.r.o.
      /investigate ico:24138819
      /investigate {"name": "REDACTED s.r.o.", "ico": "24138819", "country": "CZ"}

    **Response:**
      - Investigation ID
      - Link to real-time progress page
      - Active OSINT providers
      - Estimated completion time

    **Notes:**
      - Investigations run asynchronously
      - Results appear in real-time via LiveView
      - Check /dd for investigation history
    """
  end
end
