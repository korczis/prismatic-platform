defmodule PrismaticNabla.L3Linguistic.StreamFilter do
  @moduledoc """
  Real-Time Stream Filter for Normative Language Prevention

  Provides streaming-compatible filtering for real-time text analysis,
  particularly useful for:

  1. LLM response streaming
  2. LiveView updates
  3. WebSocket messages
  4. API response streaming

  ## Architecture

  ```
  Text Stream --> Buffer --> Analyzer --> Rewriter --> Safe Output
       |            |           |            |            |
       v            v           v            v            v
  [Chunks]    [Context]   [Violations]  [Rewrites]   [Stream]
  ```

  ## Streaming Modes

  | Mode | Behavior | Latency | Safety |
  |------|----------|---------|--------|
  | :pass_through | Analyze only, emit original | Lowest | Low |
  | :warn | Analyze, emit with warnings | Low | Medium |
  | :reframe | Analyze and reframe | Medium | High |
  | :block | Block on violation | Highest | Highest |

  ## Buffer Strategy

  The filter maintains a sliding buffer to handle violations that
  span chunk boundaries. Default buffer size is 100 characters.

  ## Usage

      # Basic filtering
      stream
      |> StreamFilter.filter(mode: :reframe)
      |> Enum.to_list()

      # With custom handler
      stream
      |> StreamFilter.filter(
        mode: :warn,
        on_violation: fn v -> Logger.warning("Violation: \#{v.type}") end
      )

      # Integration with Phoenix LiveView
      def handle_info({:llm_chunk, chunk}, socket) do
        {safe_chunk, state} = StreamFilter.process_chunk(chunk, socket.assigns.filter_state)
        {:noreply, push_event(socket, "append", %{text: safe_chunk})}
      end
  """

  alias PrismaticNabla.L3Linguistic.{PatternMatcher, ConfidenceScorer, Rewriter}

  require Logger

  @type filter_mode :: :pass_through | :warn | :reframe | :block
  @type filter_state :: %{
          buffer: String.t(),
          buffer_offset: non_neg_integer(),
          mode: filter_mode(),
          violations_detected: non_neg_integer(),
          total_chars_processed: non_neg_integer(),
          matcher_state: map()
        }
  @type filter_opts :: [
          mode: filter_mode(),
          buffer_size: non_neg_integer(),
          on_violation: (map() -> any()),
          context: map()
        ]

  @default_buffer_size 100
  @sentence_boundary_pattern ~r/[.!?;]\s+/

  # ==========================================================================
  # Stream API
  # ==========================================================================

  @doc """
  Filters a stream of text chunks for normative language.

  ## Options

  - `:mode` - Filter mode (:pass_through | :warn | :reframe | :block)
  - `:buffer_size` - Character buffer for boundary handling (default: 100)
  - `:on_violation` - Callback function for violation events
  - `:context` - Analysis context (domain, audience, etc.)

  ## Examples

      # Reframe all normative language
      stream
      |> StreamFilter.filter(mode: :reframe)
      |> Enum.join()

      # Warn but don't modify
      stream
      |> StreamFilter.filter(
        mode: :warn,
        on_violation: &Logger.warning("Violation: \#{inspect(&1)}")
      )
  """
  @spec filter(Enumerable.t(), filter_opts()) :: Enumerable.t()
  def filter(stream, opts \\ []) do
    mode = Keyword.get(opts, :mode, :reframe)
    buffer_size = Keyword.get(opts, :buffer_size, @default_buffer_size)
    on_violation = Keyword.get(opts, :on_violation, fn _ -> :ok end)
    context = Keyword.get(opts, :context, %{})

    initial_state = init_state(mode, buffer_size, context)

    Stream.transform(
      stream,
      fn -> initial_state end,
      fn chunk, state ->
        {output, new_state} = process_chunk(chunk, state, on_violation)
        {[output], new_state}
      end,
      fn state ->
        # Flush remaining buffer
        {final, _} = flush_state(state, on_violation)
        {[final], nil}
      end
    )
    |> Stream.reject(&(&1 == ""))
  end

  @doc """
  Initializes filter state for manual chunk processing.

  Use this when integrating with non-stream contexts (e.g., LiveView).
  """
  @spec init_state(filter_mode(), non_neg_integer(), map()) :: filter_state()
  def init_state(mode \\ :reframe, buffer_size \\ @default_buffer_size, context \\ %{}) do
    %{
      buffer: "",
      buffer_offset: 0,
      buffer_size: buffer_size,
      mode: mode,
      context: context,
      violations_detected: 0,
      total_chars_processed: 0,
      blocked_chars: 0,
      matcher_state: PatternMatcher.init_incremental()
    }
  end

  @doc """
  Processes a single chunk of text.

  Returns `{output, new_state}` where output is the safe text to emit.
  """
  @spec process_chunk(String.t(), filter_state(), (map() -> any())) ::
          {String.t(), filter_state()}
  def process_chunk(chunk, state, on_violation \\ fn _ -> :ok end) do
    combined = state.buffer <> chunk

    # Find safe split point
    {processable, remainder} = split_at_safe_boundary(combined, state.buffer_size)

    if String.length(processable) == 0 do
      # Not enough content to process safely
      new_state = %{
        state
        | buffer: combined,
          total_chars_processed: state.total_chars_processed
      }

      {"", new_state}
    else
      # Analyze and process
      {output, violations} = analyze_and_transform(processable, state)

      # Handle violations
      violation_count = length(violations)

      if violation_count > 0 do
        Enum.each(violations, on_violation)
      end

      new_state = %{
        state
        | buffer: remainder,
          buffer_offset: state.buffer_offset + String.length(processable),
          violations_detected: state.violations_detected + violation_count,
          total_chars_processed: state.total_chars_processed + String.length(processable)
      }

      {output, new_state}
    end
  end

  @doc """
  Flushes remaining buffer content at end of stream.
  """
  @spec flush_state(filter_state(), (map() -> any())) :: {String.t(), filter_state()}
  def flush_state(state, on_violation \\ fn _ -> :ok end) do
    if String.length(state.buffer) > 0 do
      {output, violations} = analyze_and_transform(state.buffer, state)

      case violations do
        [_ | _] -> Enum.each(violations, on_violation)
        [] -> :ok
      end

      new_state = %{
        state
        | buffer: "",
          violations_detected: state.violations_detected + length(violations),
          total_chars_processed: state.total_chars_processed + String.length(state.buffer)
      }

      {output, new_state}
    else
      {"", state}
    end
  end

  @doc """
  Returns statistics about filtering session.
  """
  @spec stats(filter_state()) :: map()
  def stats(state) do
    %{
      mode: state.mode,
      total_chars_processed: state.total_chars_processed,
      violations_detected: state.violations_detected,
      blocked_chars: Map.get(state, :blocked_chars, 0),
      buffer_size: String.length(state.buffer),
      violation_rate:
        if state.total_chars_processed > 0 do
          Float.round(state.violations_detected / state.total_chars_processed * 1000, 2)
        else
          0.0
        end
    }
  end

  # ==========================================================================
  # LiveView Integration
  # ==========================================================================

  @doc """
  Creates a LiveView-compatible filter hook.

  Returns a module with `on_mount/4` callback for use with `on_mount` directive.

  ## Usage in LiveView

      defmodule MyAppWeb.ChatLive do
        use MyAppWeb, :live_view

        on_mount {PrismaticNabla.L3Linguistic.StreamFilter, :normative_filter}

        def mount(_params, _session, socket) do
          {:ok, assign(socket, :messages, [])}
        end

        def handle_info({:new_message, text}, socket) do
          {safe_text, state} = StreamFilter.process_chunk(
            text,
            socket.assigns.filter_state
          )

          {:noreply, socket
            |> assign(:filter_state, state)
            |> update(:messages, &[safe_text | &1])}
        end
      end
  """
  @spec on_mount(atom(), map(), map(), Phoenix.LiveView.Socket.t()) ::
          {:cont, Phoenix.LiveView.Socket.t()}
  def on_mount(:normative_filter, _params, _session, socket) do
    state = init_state(:reframe)
    {:cont, safe_assign(socket, :filter_state, state)}
  end

  def on_mount(:normative_warn, _params, _session, socket) do
    state = init_state(:warn)
    {:cont, safe_assign(socket, :filter_state, state)}
  end

  # ==========================================================================
  # WebSocket Integration
  # ==========================================================================

  @doc """
  Creates a filter for Phoenix Channel/WebSocket integration.

  ## Usage in Channel

      defmodule MyAppWeb.ChatChannel do
        use MyAppWeb, :channel

        def join("chat:" <> _room, _payload, socket) do
          filter_state = StreamFilter.init_state(:reframe)
          {:ok, assign(socket, :filter_state, filter_state)}
        end

        def handle_in("message", %{"text" => text}, socket) do
          {safe_text, new_state} = StreamFilter.process_chunk(
            text,
            socket.assigns.filter_state,
            &broadcast_violation(socket, &1)
          )

          broadcast(socket, "message", %{text: safe_text})
          {:noreply, assign(socket, :filter_state, new_state)}
        end

        defp broadcast_violation(socket, violation) do
          broadcast(socket, "moderation_notice", %{
            type: violation.type,
            message: "Content was modified for epistemic accuracy"
          })
        end
      end
  """
  @spec create_channel_filter(filter_mode()) :: map()
  def create_channel_filter(mode \\ :reframe) do
    %{
      state: init_state(mode),
      process: fn text, state, on_violation ->
        process_chunk(text, state, on_violation)
      end,
      flush: fn state, on_violation ->
        flush_state(state, on_violation)
      end
    }
  end

  # ==========================================================================
  # Private Functions
  # ==========================================================================

  # Safe assign that works with or without Phoenix.Component
  defp safe_assign(socket, key, value) do
    if Code.ensure_loaded?(Phoenix.Component) do
      # Use apply/3 to avoid compile-time warnings when Phoenix.Component is not available
      apply(Phoenix.Component, :assign, [socket, key, value])
    else
      # Fallback implementation for when Phoenix.Component is not available
      Map.update(socket, :assigns, %{key => value}, fn assigns ->
        Map.put(assigns, key, value)
      end)
    end
  end

  defp split_at_safe_boundary(text, min_buffer) do
    text_length = String.length(text)

    if text_length <= min_buffer do
      {"", text}
    else
      # Find last sentence boundary before the buffer threshold
      split_point = text_length - min_buffer

      # Look for sentence boundary
      case Regex.run(@sentence_boundary_pattern, text, return: :index) do
        nil ->
          # No sentence boundary - split at word boundary
          split_at_word_boundary(text, split_point)

        _matches ->
          # Find the last boundary before split_point
          boundaries =
            Regex.scan(@sentence_boundary_pattern, text, return: :index)
            |> Enum.map(fn [{pos, len} | _] -> pos + len end)
            |> Enum.filter(&(&1 <= split_point))

          case List.last(boundaries) do
            nil ->
              split_at_word_boundary(text, split_point)

            boundary ->
              {String.slice(text, 0, boundary),
               String.slice(text, boundary, text_length - boundary)}
          end
      end
    end
  end

  defp split_at_word_boundary(text, approx_point) do
    # Find the last space before the approximate point
    before = String.slice(text, 0, approx_point)

    case String.last(before) do
      " " ->
        {before, String.slice(text, approx_point, String.length(text) - approx_point)}

      _ ->
        # Find last space
        case :binary.match(String.reverse(before), " ") do
          {pos, 1} ->
            actual_point = approx_point - pos - 1

            {String.slice(text, 0, actual_point),
             String.slice(text, actual_point, String.length(text) - actual_point)}

          :nomatch ->
            # No space found - just split
            {before, String.slice(text, approx_point, String.length(text) - approx_point)}
        end
    end
  end

  defp analyze_and_transform(text, state) do
    {:ok, tokens} = tokenize(text)
    {:ok, violations} = PatternMatcher.find_violations(tokens, text, state.context)
    {:ok, scored} = ConfidenceScorer.score_violations(violations, state.context)

    output =
      case state.mode do
        :pass_through ->
          text

        :warn ->
          # Add inline warnings
          add_inline_warnings(text, scored)

        :reframe ->
          case Rewriter.reframe_text(text, scored) do
            {:ok, result} -> result.reframed
            _ -> text
          end

        :block ->
          {should_block, _reason} = ConfidenceScorer.should_block?(scored)

          if should_block do
            "[Content blocked: normative language detected]"
          else
            text
          end
      end

    {output, scored}
  end

  defp add_inline_warnings(text, violations) do
    # Sort violations by position (descending) to insert from end
    sorted =
      violations
      |> Enum.sort_by(fn v -> elem(v.span, 0) end, :desc)

    Enum.reduce(sorted, text, fn violation, acc ->
      {_start, end_pos} = violation.span
      warning = " [!#{violation.type}]"

      String.slice(acc, 0, end_pos) <>
        warning <>
        String.slice(acc, end_pos, String.length(acc) - end_pos)
    end)
  end

  defp tokenize(text) do
    tokens =
      text
      |> String.split(~r/\s+/, include_captures: true)
      |> Enum.reduce({[], 0}, fn token, {acc, pos} ->
        token_length = String.length(token)
        token_data = %{text: token, start: pos, end: pos + token_length}
        {[token_data | acc], pos + token_length}
      end)
      |> elem(0)
      |> Enum.reverse()

    {:ok, tokens}
  end
end
