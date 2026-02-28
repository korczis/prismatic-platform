defmodule AppIde.Claude.StreamParserTest do
  use ExUnit.Case, async: true

  alias AppIde.Claude.StreamParser

  describe "new/0" do
    test "creates empty parser state" do
      state = StreamParser.new()

      assert state.buffer == ""
      assert state.artifacts == []
      assert state.full_text == ""
      assert state.events == []
    end
  end

  describe "feed/2" do
    test "parses complete JSON text event" do
      state = StreamParser.new()

      json =
        ~s({"type": "assistant", "message": {"content": [{"type": "text", "text": "Hello"}]}}\n)

      {events, _state} = StreamParser.feed(state, json)

      assert [{:text, "Hello"}] = events
    end

    test "buffers incomplete lines" do
      state = StreamParser.new()
      partial = ~s({"type": "assistant", "messa)

      {events, state} = StreamParser.feed(state, partial)

      assert events == []
      assert state.buffer == partial
    end

    test "completes buffered lines with next chunk" do
      state = StreamParser.new()

      {[], state} = StreamParser.feed(state, ~s({"type": "result", ))
      {events, _state} = StreamParser.feed(state, ~s("result": "done"}\n))

      assert [{:result, result}] = events
      assert result.text == "done"
    end

    test "handles multiple lines in one chunk" do
      state = StreamParser.new()

      chunk =
        ~s({"type": "assistant", "message": {"content": [{"type": "text", "text": "line1"}]}}\n) <>
          ~s({"type": "assistant", "message": {"content": [{"type": "text", "text": "line2"}]}}\n)

      {events, _state} = StreamParser.feed(state, chunk)

      assert [{:text, "line1"}, {:text, "line2"}] = events
    end

    test "accumulates text into full_text" do
      state = StreamParser.new()

      json1 =
        ~s({"type": "assistant", "message": {"content": [{"type": "text", "text": "Hello "}]}}\n)

      json2 =
        ~s({"type": "assistant", "message": {"content": [{"type": "text", "text": "World"}]}}\n)

      {_events, state} = StreamParser.feed(state, json1)
      {_events, state} = StreamParser.feed(state, json2)

      assert state.full_text == "Hello World"
    end

    test "parses result events with cost and duration" do
      state = StreamParser.new()

      json =
        ~s({"type": "result", "result": "analysis complete", "cost_usd": 0.05, "duration_ms": 1500}\n)

      {events, _state} = StreamParser.feed(state, json)

      assert [{:result, result}] = events
      assert result.text == "analysis complete"
      assert result.cost_usd == 0.05
      assert result.duration_ms == 1500
    end

    test "parses system events" do
      state = StreamParser.new()
      json = ~s({"type": "system", "subtype": "init", "version": "1.0"}\n)

      {events, _state} = StreamParser.feed(state, json)

      assert [{:system, sys}] = events
      assert sys["subtype"] == "init"
    end

    test "handles non-JSON lines as raw text" do
      state = StreamParser.new()

      {events, _state} = StreamParser.feed(state, "plain text output\n")

      assert [{:text, "plain text output"}] = events
    end

    test "parses tool_use content blocks" do
      state = StreamParser.new()

      json =
        ~s({"type": "assistant", "message": {"content": [{"type": "tool_use", "name": "Read", "id": "tu_1", "input": {"file_path": "test.ex"}}]}}\n)

      {events, state} = StreamParser.feed(state, json)

      assert [{:tool_use, tool}] = events
      assert tool.name == "Read"
      assert tool.id == "tu_1"
      assert length(state.artifacts) == 1
      assert hd(state.artifacts).type == :tool_use
    end
  end

  describe "finalize/1" do
    test "processes remaining buffer" do
      state = %{StreamParser.new() | buffer: ~s({"type": "result", "result": "final"})}

      {events, state} = StreamParser.finalize(state)

      assert [{:result, result}] = events
      assert result.text == "final"
      assert state.buffer == ""
    end

    test "handles empty buffer" do
      state = StreamParser.new()
      {events, _state} = StreamParser.finalize(state)
      assert events == []
    end
  end

  describe "extract_diffs/1" do
    test "extracts fenced diff blocks" do
      text = """
      Here is a change:

      ```diff
      --- a/lib/app.ex
      +++ b/lib/app.ex
      @@ -1,3 +1,4 @@
       defmodule App do
      +  require Logger
         def hello, do: :world
       end
      ```

      That should fix it.
      """

      diffs = StreamParser.extract_diffs(text)

      assert length(diffs) == 1
      diff = hd(diffs)
      assert diff.type == :diff
      assert String.contains?(diff.content, "require Logger")
      assert diff.metadata.source == :fenced_block
    end

    test "extracts multiple diff blocks" do
      text = """
      ```diff
      --- a/file1.ex
      +++ b/file1.ex
      @@ -1 +1 @@
      -old
      +new
      ```

      ```diff
      --- a/file2.ex
      +++ b/file2.ex
      @@ -1 +1 @@
      -old2
      +new2
      ```
      """

      diffs = StreamParser.extract_diffs(text)
      assert length(diffs) == 2
    end

    test "returns empty list for text without diffs" do
      assert StreamParser.extract_diffs("just some regular text") == []
    end
  end

  describe "extract_code_suggestions/1" do
    test "extracts fenced code blocks with language" do
      text = """
      Here is the fix:

      ```elixir
      defmodule App do
        def hello, do: :world
      end
      ```

      Done.
      """

      suggestions = StreamParser.extract_code_suggestions(text)

      assert length(suggestions) == 1
      suggestion = hd(suggestions)
      assert suggestion.type == :code_suggestion
      assert suggestion.metadata.language == "elixir"
      assert String.contains?(suggestion.content, "defmodule App")
    end

    test "excludes diff blocks from code suggestions" do
      text = """
      ```diff
      -old
      +new
      ```

      ```python
      print("hello")
      ```
      """

      suggestions = StreamParser.extract_code_suggestions(text)

      assert length(suggestions) == 1
      assert hd(suggestions).metadata.language == "python"
    end

    test "handles multiple languages" do
      text = """
      ```elixir
      IO.puts("hello")
      ```

      ```javascript
      console.log("hello");
      ```
      """

      suggestions = StreamParser.extract_code_suggestions(text)
      languages = Enum.map(suggestions, & &1.metadata.language)

      assert "elixir" in languages
      assert "javascript" in languages
    end
  end

  describe "extract_summaries/1" do
    test "extracts sections with headings and substantial body text" do
      text = """
      ## Analysis Results

      The code has several issues that need to be addressed. First, the module lacks proper error handling for the database connection. Second, there are unused variables that should be cleaned up. Third, the function complexity is too high.

      ## Recommendations

      Consider refactoring the main function into smaller helper functions.
      """

      summaries = StreamParser.extract_summaries(text)

      assert summaries != []

      assert Enum.any?(summaries, fn s ->
               String.contains?(s.content, "Analysis Results")
             end)
    end

    test "ignores short sections" do
      text = """
      ## Title

      Short.
      """

      summaries = StreamParser.extract_summaries(text)
      assert summaries == []
    end
  end

  describe "extract_artifacts/1" do
    test "combines text and tool artifacts" do
      state = %{
        StreamParser.new()
        | full_text: """
          ```diff
          -old
          +new
          ```

          ```elixir
          IO.puts("hi")
          ```
          """,
          artifacts: [
            %{type: :tool_use, content: "Read input", metadata: %{name: "Read"}}
          ]
      }

      artifacts = StreamParser.extract_artifacts(state)

      types = Enum.map(artifacts, & &1.type)
      assert :diff in types
      assert :code_suggestion in types
      assert :tool_use in types
    end

    test "deduplicates identical artifacts" do
      state = %{
        StreamParser.new()
        | full_text: "",
          artifacts: [
            %{type: :tool_use, content: "same", metadata: %{}},
            %{type: :tool_use, content: "same", metadata: %{}}
          ]
      }

      artifacts = StreamParser.extract_artifacts(state)
      assert length(artifacts) == 1
    end
  end
end
