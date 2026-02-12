defmodule AppIde.Claude.StreamParser do
  @moduledoc """
  Parses Claude Code CLI streaming output and extracts artifacts.

  Claude Code with `--output-format stream-json` emits newline-delimited JSON
  objects. Each line is a self-contained JSON event. This module:

  1. Buffers partial lines from raw byte chunks
  2. Decodes complete JSON lines into structured events
  3. Detects artifacts: diff blocks, code suggestions, summaries, tool uses

  ## Stream JSON Format

  Each line is a JSON object with at least a `type` field:

      {"type": "assistant", "message": {...}}
      {"type": "result", "result": "...", "cost_usd": 0.05}
      {"type": "system", "subtype": "init", ...}

  ## Artifact Types

  - `:diff` - Unified diff blocks detected in output text
  - `:code_suggestion` - Fenced code blocks with language tags
  - `:summary` - Explanatory text sections
  - `:tool_use` - Claude Code tool invocations (Read, Edit, etc.)
  - `:tool_result` - Results from tool invocations
  """

  @type artifact_type :: :diff | :code_suggestion | :summary | :tool_use | :tool_result
  @type artifact :: %{
          type: artifact_type(),
          content: String.t(),
          metadata: map()
        }

  @type stream_event ::
          {:text, String.t()}
          | {:artifact, artifact()}
          | {:tool_use, map()}
          | {:tool_result, map()}
          | {:result, map()}
          | {:error, String.t()}
          | {:system, map()}

  @type parser_state :: %{
          buffer: String.t(),
          artifacts: [artifact()],
          full_text: String.t(),
          events: [stream_event()]
        }

  @doc """
  Creates a new parser state.
  """
  @spec new() :: parser_state()
  def new do
    %{
      buffer: "",
      artifacts: [],
      full_text: "",
      events: []
    }
  end

  @doc """
  Feeds a raw byte chunk into the parser.

  Returns `{events, updated_state}` where `events` is a list of parsed
  stream events extracted from this chunk. Incomplete lines are buffered
  for the next call.
  """
  @spec feed(parser_state(), binary()) :: {[stream_event()], parser_state()}
  def feed(state, chunk) when is_binary(chunk) do
    combined = state.buffer <> chunk
    {lines, remaining} = split_lines(combined)

    {events, state} =
      Enum.reduce(lines, {[], %{state | buffer: ""}}, fn line, {acc_events, acc_state} ->
        case parse_line(line) do
          {:ok, event} ->
            acc_state = accumulate_event(acc_state, event)
            {acc_events ++ [event], acc_state}

          :skip ->
            {acc_events, acc_state}
        end
      end)

    {events, %{state | buffer: remaining}}
  end

  @doc """
  Finalizes the parser, processing any remaining buffered data.

  Call this when the stream ends to ensure no data is lost in the buffer.
  """
  @spec finalize(parser_state()) :: {[stream_event()], parser_state()}
  def finalize(state) do
    if state.buffer != "" do
      case parse_line(String.trim(state.buffer)) do
        {:ok, event} ->
          state = accumulate_event(%{state | buffer: ""}, event)
          {[event], state}

        :skip ->
          {[], %{state | buffer: ""}}
      end
    else
      {[], state}
    end
  end

  @doc """
  Extracts all artifacts found in the accumulated text.

  Scans the full collected text for diff blocks, code fences,
  and summary sections. Returns a deduplicated list of artifacts.
  """
  @spec extract_artifacts(parser_state()) :: [artifact()]
  def extract_artifacts(state) do
    text = state.full_text
    tool_artifacts = state.artifacts

    text_artifacts =
      extract_diffs(text) ++
        extract_code_suggestions(text) ++
        extract_summaries(text)

    (tool_artifacts ++ text_artifacts)
    |> Enum.uniq_by(fn artifact -> {artifact.type, artifact.content} end)
  end

  @doc """
  Extracts unified diff blocks from text content.
  """
  @spec extract_diffs(String.t()) :: [artifact()]
  def extract_diffs(text) do
    # Match ```diff ... ``` fenced blocks
    fenced_pattern = ~r/```diff\n(.*?)```/s

    fenced =
      Regex.scan(fenced_pattern, text)
      |> Enum.map(fn [_full, content] ->
        %{
          type: :diff,
          content: String.trim(content),
          metadata: %{source: :fenced_block}
        }
      end)

    # Strip fenced blocks from text before searching for raw diffs
    # to prevent double-matching
    stripped_text = Regex.replace(~r/```.*?```/s, text, "")

    # Match raw unified diff headers (--- a/ ... +++ b/ ...)
    raw_pattern = ~r/(---\s+a\/.*?\n\+\+\+\s+b\/.*?\n(?:@@.*?@@.*?\n(?:[+ \-].*?\n)*))/s

    raw =
      Regex.scan(raw_pattern, stripped_text)
      |> Enum.map(fn [content | _] ->
        %{
          type: :diff,
          content: String.trim(content),
          metadata: %{source: :raw_unified_diff}
        }
      end)

    fenced ++ raw
  end

  @doc """
  Extracts fenced code blocks with language tags.
  """
  @spec extract_code_suggestions(String.t()) :: [artifact()]
  def extract_code_suggestions(text) do
    pattern = ~r/```(\w+)\n(.*?)```/s

    Regex.scan(pattern, text)
    |> Enum.reject(fn [_, lang, _] -> lang == "diff" end)
    |> Enum.map(fn [_full, language, content] ->
      %{
        type: :code_suggestion,
        content: String.trim(content),
        metadata: %{language: language}
      }
    end)
  end

  @doc """
  Extracts summary/explanation text blocks.

  Looks for markdown heading patterns followed by paragraph text.
  """
  @spec extract_summaries(String.t()) :: [artifact()]
  def extract_summaries(text) do
    pattern = ~r/^(\#{1,3}\s+.+)\n\n((?:(?!```|---\s+a\/)[\s\S])*?)(?=\n\#{1,3}\s|\n```|\z)/m

    Regex.scan(pattern, text)
    |> Enum.filter(fn [_, _heading, body] -> String.length(String.trim(body)) > 50 end)
    |> Enum.map(fn [_full, heading, body] ->
      %{
        type: :summary,
        content: String.trim(heading <> "\n\n" <> body),
        metadata: %{heading: String.trim(heading)}
      }
    end)
  end

  # Line splitting: returns {complete_lines, remaining_buffer}
  defp split_lines(data) do
    parts = String.split(data, "\n")

    case parts do
      [] ->
        {[], ""}

      [single] ->
        {[], single}

      multiple ->
        {complete, [remaining]} = Enum.split(multiple, length(multiple) - 1)
        complete = Enum.reject(complete, &(&1 == ""))
        {complete, remaining}
    end
  end

  # Parse a single JSON line from the stream
  defp parse_line(""), do: :skip

  defp parse_line(line) do
    case Jason.decode(line) do
      {:ok, %{"type" => "assistant", "message" => message}} ->
        {:ok, parse_assistant_message(message)}

      {:ok, %{"type" => "result"} = result} ->
        {:ok,
         {:result,
          %{
            text: Map.get(result, "result", ""),
            cost_usd: Map.get(result, "cost_usd"),
            duration_ms: Map.get(result, "duration_ms"),
            session_id: Map.get(result, "session_id")
          }}}

      {:ok, %{"type" => "system"} = sys} ->
        {:ok, {:system, sys}}

      {:ok, other} ->
        {:ok, {:text, inspect(other)}}

      {:error, _} ->
        # Not valid JSON; treat as raw text
        {:ok, {:text, line}}
    end
  end

  # Parse the assistant message sub-structure
  defp parse_assistant_message(%{"content" => content_blocks}) when is_list(content_blocks) do
    events =
      Enum.flat_map(content_blocks, fn block ->
        case block do
          %{"type" => "text", "text" => text} ->
            [{:text, text}]

          %{"type" => "tool_use", "name" => name} = tool ->
            [{:tool_use, %{name: name, id: Map.get(tool, "id"), input: Map.get(tool, "input")}}]

          %{"type" => "tool_result"} = result ->
            [
              {:tool_result,
               %{content: Map.get(result, "content"), id: Map.get(result, "tool_use_id")}}
            ]

          _ ->
            []
        end
      end)

    case events do
      [single] -> single
      multiple -> {:text, format_multi_events(multiple)}
    end
  end

  defp parse_assistant_message(%{"content" => text}) when is_binary(text) do
    {:text, text}
  end

  defp parse_assistant_message(message) do
    {:text, inspect(message)}
  end

  defp format_multi_events(events) do
    events
    |> Enum.map(fn
      {:text, t} -> t
      {:tool_use, %{name: name}} -> "[Tool: #{name}]"
      {:tool_result, _} -> ""
      _ -> ""
    end)
    |> Enum.reject(&(&1 == ""))
    |> Enum.join("\n")
  end

  # Accumulate events into parser state
  defp accumulate_event(state, {:text, text}) do
    %{state | full_text: state.full_text <> text}
  end

  defp accumulate_event(state, {:tool_use, tool}) do
    artifact = %{
      type: :tool_use,
      content: inspect(tool.input),
      metadata: %{name: tool.name, id: tool.id}
    }

    %{state | artifacts: state.artifacts ++ [artifact]}
  end

  defp accumulate_event(state, {:tool_result, result}) do
    artifact = %{
      type: :tool_result,
      content: to_string(result.content || ""),
      metadata: %{id: result.id}
    }

    %{state | artifacts: state.artifacts ++ [artifact]}
  end

  defp accumulate_event(state, {:result, result}) do
    text = Map.get(result, :text, "")
    %{state | full_text: state.full_text <> text}
  end

  defp accumulate_event(state, _event), do: state
end
