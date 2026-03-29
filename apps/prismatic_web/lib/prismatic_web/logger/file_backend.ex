defmodule PrismaticWeb.Logger.FileBackend do
  @moduledoc """
  Custom logger backend for writing errors and warnings to organized log files.

  This backend automatically categorizes logs into:
  - errors/ - Runtime errors and exceptions
  - warnings/ - Warning messages
  - crashes/ - GenServer crashes and process failures
  - compilation/ - Compilation warnings and errors

  Files are organized by date and type for easy parsing by .claude tooling.

  ## Configuration

      config :logger,
        backends: [:console, PrismaticWeb.Logger.FileBackend]

      config :logger, PrismaticWeb.Logger.FileBackend,
        path: "logs",
        level: :warning,
        format: "$time [$level] $metadata $message\n",
        metadata: [:application, :module, :function, :file, :line, :pid, :crash_reason]
  """

  @behaviour :gen_event

  defstruct [
    :path,
    :level,
    :format,
    :metadata,
    :io_device_error,
    :io_device_warning,
    :io_device_crash,
    :current_date
  ]

  ## GenEvent callbacks

  @impl true
  def init(__MODULE__) do
    config = Application.get_env(:logger, __MODULE__, [])
    init({__MODULE__, config})
  end

  @impl true
  def init({__MODULE__, config}) when is_list(config) do
    path = Keyword.get(config, :path, "logs")
    level = Keyword.get(config, :level, :warning)
    format = Logger.Formatter.compile(Keyword.get(config, :format))
    metadata = Keyword.get(config, :metadata, [])

    # Ensure log directory exists
    File.mkdir_p!(path)
    File.mkdir_p!(Path.join(path, "errors"))
    File.mkdir_p!(Path.join(path, "warnings"))
    File.mkdir_p!(Path.join(path, "crashes"))
    File.mkdir_p!(Path.join(path, "compilation"))

    state = %__MODULE__{
      path: path,
      level: level,
      format: format,
      metadata: metadata,
      current_date: Date.utc_today()
    }

    {:ok, open_files(state)}
  end

  @impl true
  def handle_call({:configure, options}, state) do
    {:ok, :ok, configure(options, state)}
  end

  @impl true
  @spec handle_event(tuple(), map()) :: {:ok, map()}
  def handle_event({level, _gl, {Logger, msg, ts, metadata}}, state) do
    if meet_level?(level, state.level) do
      state = check_date_rollover(state)
      write_log(level, msg, ts, metadata, state)
    end

    {:ok, state}
  end

  @spec handle_event(term(), term()) :: term()
  def handle_event(:flush, state) do
    flush_files(state)
    {:ok, state}
  end

  @spec handle_event(term(), term()) :: term()
  def handle_event(_, state) do
    {:ok, state}
  end

  @impl true
  def handle_info(_, state) do
    {:ok, state}
  end

  @spec code_change(term(), term(), term()) :: term()
  @impl true
  def code_change(_old_vsn, state, _extra) do
    {:ok, state}
  end

  @spec terminate(term(), term()) :: term()
  @impl true
  def terminate(_reason, state) do
    close_files(state)
    :ok
  end

  ## Private functions

  defp meet_level?(_lvl, nil), do: true

  defp meet_level?(lvl, min) do
    Logger.compare_levels(lvl, min) != :lt
  end

  defp configure(options, state) do
    level = Keyword.get(options, :level, state.level)
    format = Logger.Formatter.compile(Keyword.get(options, :format))
    metadata = Keyword.get(options, :metadata, state.metadata)

    %{state | level: level, format: format, metadata: metadata}
  end

  defp check_date_rollover(state) do
    today = Date.utc_today()

    if Date.after?(today, state.current_date) do
      # Date changed, close old files and open new ones
      close_files(state)
      state = %{state | current_date: today}
      open_files(state)
    else
      state
    end
  end

  defp open_files(state) do
    date_str = Date.to_iso8601(state.current_date)

    error_path = Path.join([state.path, "errors", "#{date_str}.log"])
    warning_path = Path.join([state.path, "warnings", "#{date_str}.log"])
    crash_path = Path.join([state.path, "crashes", "#{date_str}.log"])

    {:ok, error_device} = File.open(error_path, [:append, :utf8])
    {:ok, warning_device} = File.open(warning_path, [:append, :utf8])
    {:ok, crash_device} = File.open(crash_path, [:append, :utf8])

    %{
      state
      | io_device_error: error_device,
        io_device_warning: warning_device,
        io_device_crash: crash_device
    }
  end

  defp close_files(state) do
    if state.io_device_error, do: File.close(state.io_device_error)
    if state.io_device_warning, do: File.close(state.io_device_warning)
    if state.io_device_crash, do: File.close(state.io_device_crash)
  end

  defp flush_files(state) do
    if state.io_device_error, do: :file.sync(state.io_device_error)
    if state.io_device_warning, do: :file.sync(state.io_device_warning)
    if state.io_device_crash, do: :file.sync(state.io_device_crash)
  end

  defp write_log(level, msg, ts, metadata, state) do
    output = Logger.Formatter.format(state.format, level, msg, ts, take_metadata(metadata, state.metadata))

    device = get_device_for_log(level, metadata, state)

    if device do
      IO.write(device, output)

      # Write structured data for tooling
      write_structured_log(device, level, msg, metadata)
    end
  end

  defp get_device_for_log(level, metadata, state) do
    cond do
      # Check for crash-related metadata
      Keyword.has_key?(metadata, :crash_reason) or
        Keyword.has_key?(metadata, :initial_call) or
          String.contains?(to_string(Map.get(metadata, :module) || ""), "GenServer") ->
        state.io_device_crash

      # Error level logs
      level == :error ->
        state.io_device_error

      # Warning level logs
      level == :warning ->
        state.io_device_warning

      # Default to error device for anything else that made it through
      true ->
        state.io_device_error
    end
  end

  defp write_structured_log(device, level, msg, metadata) do
    structured =
      Jason.encode!(%{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
        level: level,
        message: IO.iodata_to_binary(msg),
        metadata: sanitize_metadata(metadata)
      })

    IO.write(device, "STRUCTURED: #{structured}\n")
  rescue
    _e in [RuntimeError, ArgumentError, Jason.EncodeError] -> :ok
  end

  defp sanitize_metadata(metadata) do
    Map.new(metadata, fn {k, v} -> {k, sanitize_value(v)} end)
  end

  defp sanitize_value(v) when is_binary(v), do: v
  defp sanitize_value(v) when is_atom(v), do: to_string(v)
  defp sanitize_value(v) when is_number(v), do: v
  defp sanitize_value(v) when is_list(v), do: inspect(v)
  defp sanitize_value(v), do: inspect(v)

  defp take_metadata(metadata, :all), do: metadata
  defp take_metadata(metadata, keys), do: Keyword.take(metadata, keys)
end
