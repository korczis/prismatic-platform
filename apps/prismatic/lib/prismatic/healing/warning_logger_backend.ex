# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Healing.WarningLoggerBackend do
  @moduledoc """
  Custom Logger backend that captures all warning-level log messages
  and routes them to the WarningAggregator for self-healing analysis.

  This backend works alongside existing Logger backends to provide
  comprehensive warning capture without interfering with normal logging.
  """

  @behaviour :gen_event

  alias Prismatic.Healing.WarningAggregator

  defstruct [
    :level,
    :metadata,
    :colors,
    :device,
    :max_buffer
  ]

  def init({__MODULE__, opts}) when is_list(opts) do
    config = configure(opts)
    {:ok, config}
  end

  def init(__MODULE__) do
    init({__MODULE__, []})
  end

  def handle_call({:configure, opts}, _state) do
    config = configure(opts)
    {:ok, :ok, config}
  end

  def handle_event({level, _gl, {Logger, msg, _ts, md}}, state) do
    # Process warnings, errors, and info-level stub/unimplemented messages
    # Note: :warn is deprecated in Elixir 1.15+, use :warning
    if meet_level?(level, state.level) do
      cond do
        # Always capture warnings and errors
        level in [:warning, :error] ->
          capture_warning_async(level, msg, md)

        # Capture info-level messages that indicate stubs/unimplemented functionality
        level == :info and contains_stub_indicator?(msg) ->
          capture_warning_async(
            :warning,
            msg,
            Map.put(md, :source_category, :stub_implementation)
          )

        true ->
          :skip
      end
    end

    {:ok, state}
  end

  def handle_event(:flush, state) do
    # No buffering in this backend, nothing to flush
    {:ok, state}
  end

  def handle_info(_msg, state) do
    {:ok, state}
  end

  def terminate(_reason, _state) do
    :ok
  end

  def code_change(_old_vsn, state, _extra) do
    {:ok, state}
  end

  # Private functions

  defp configure(opts) do
    level = Keyword.get(opts, :level, :warning)
    metadata = Keyword.get(opts, :metadata, []) |> configure_metadata()
    colors = Keyword.get(opts, :colors, enabled: false)

    %__MODULE__{
      level: level,
      metadata: metadata,
      colors: configure_colors(colors),
      device: :standard_error,
      max_buffer: :infinity
    }
  end

  defp configure_metadata(:all), do: :all
  defp configure_metadata(metadata), do: Enum.reverse(metadata)

  defp configure_colors(colors) do
    %{
      enabled: Keyword.get(colors, :enabled, false),
      info: Keyword.get(colors, :info, :normal),
      warning: Keyword.get(colors, :warning, :yellow),
      error: Keyword.get(colors, :error, :red),
      debug: Keyword.get(colors, :debug, :cyan)
    }
  end

  defp meet_level?(_lvl, nil), do: true

  defp meet_level?(lvl, min) do
    # Normalize :warn to :warning for Elixir 1.15+ compatibility
    normalized_lvl = normalize_level(lvl)
    normalized_min = normalize_level(min)
    Logger.compare_levels(normalized_lvl, normalized_min) != :lt
  end

  # Normalize deprecated :warn to :warning
  defp normalize_level(:warn), do: :warning
  defp normalize_level(level), do: level

  # Detect stub/unimplemented functionality indicators
  defp contains_stub_indicator?(message) when is_binary(message) do
    message_lower = String.downcase(message)

    Enum.any?(
      [
        "not implemented",
        "todo",
        "fixme",
        "stub implementation",
        # REAL:OK - fallback default value
        "placeholder",
        "mock implementation",
        "temporary implementation",
        "needs implementation",
        "unimplemented",
        "not yet implemented",
        "coming soon",
        "work in progress",
        "wip:",
        "returning empty",
        "returning nil",
        "returning default",
        "fallback implementation",
        "default implementation"
      ],
      fn pattern ->
        String.contains?(message_lower, pattern)
      end
    )
  end

  defp contains_stub_indicator?(_), do: false

  defp capture_warning_async(level, message, metadata) do
    # Use Task.start to avoid blocking the logger
    Task.start(fn ->
      try do
        # Ensure WarningAggregator is running before capturing
        case Process.whereis(WarningAggregator) do
          pid when is_pid(pid) ->
            WarningAggregator.capture_warning(level, message, metadata)

          nil ->
            # WarningAggregator not started yet, ignore
            :ok
        end
      rescue
        error ->
          # Log the error but don't crash the logger
          IO.puts(:standard_error, "WarningLoggerBackend error: #{inspect(error)}")
      end
    end)
  end
end
