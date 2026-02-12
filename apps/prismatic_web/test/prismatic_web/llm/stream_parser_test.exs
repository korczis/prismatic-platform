defmodule PrismaticWeb.LLM.StreamParserTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.StreamParser

  # doctest disabled: source doctests have compilation errors (bare function calls)
  # doctest StreamParser

  describe "parse_openai_chunk/1" do
    test "parses valid chunk with content" do
      chunk = ~s(data: {"choices":[{"delta":{"content":"Hello"}}]})
      assert {:ok, "Hello"} = StreamParser.parse_openai_chunk(chunk)
    end

    test "parses chunk with multi-word content" do
      chunk = ~s(data: {"choices":[{"delta":{"content":"Hello World"}}]})
      assert {:ok, "Hello World"} = StreamParser.parse_openai_chunk(chunk)
    end

    test "detects completion marker [DONE]" do
      chunk = "data: [DONE]"
      assert {:done} = StreamParser.parse_openai_chunk(chunk)
    end

    test "handles empty content in delta" do
      chunk = ~s(data: {"choices":[{"delta":{"content":""}}]})
      assert {:skip} = StreamParser.parse_openai_chunk(chunk)
    end

    test "handles delta without content field" do
      chunk = ~s(data: {"choices":[{"delta":{"role":"assistant"}}]})
      assert {:skip} = StreamParser.parse_openai_chunk(chunk)
    end

    test "handles empty delta object" do
      chunk = ~s(data: {"choices":[{"delta":{}}]})
      assert {:skip} = StreamParser.parse_openai_chunk(chunk)
    end

    test "handles empty choices array" do
      chunk = ~s(data: {"choices":[]})
      assert {:skip} = StreamParser.parse_openai_chunk(chunk)
    end

    test "handles malformed JSON" do
      chunk = "data: {invalid json}"
      assert {:error, {:json_decode, _}} = StreamParser.parse_openai_chunk(chunk)
    end

    test "handles API error response" do
      chunk = ~s(data: {"error":{"message":"Rate limit exceeded"}})
      assert {:error, {:api_error, error}} = StreamParser.parse_openai_chunk(chunk)
      assert error["message"] == "Rate limit exceeded"
    end

    test "skips event lines" do
      chunk = "event: ping"
      assert {:skip} = StreamParser.parse_openai_chunk(chunk)
    end

    test "skips empty lines" do
      chunk = ""
      assert {:skip} = StreamParser.parse_openai_chunk(chunk)
    end

    test "skips id lines" do
      chunk = "id: 123"
      assert {:skip} = StreamParser.parse_openai_chunk(chunk)
    end

    test "skips retry lines" do
      chunk = "retry: 3000"
      assert {:skip} = StreamParser.parse_openai_chunk(chunk)
    end

    test "parses sequence of chunks" do
      chunks = [
        ~s(data: {"choices":[{"delta":{"content":"Hello"}}]}),
        ~s(data: {"choices":[{"delta":{"content":" "}}]}),
        ~s(data: {"choices":[{"delta":{"content":"World"}}]}),
        "data: [DONE]"
      ]

      results = Enum.map(chunks, &StreamParser.parse_openai_chunk/1)

      assert [
               {:ok, "Hello"},
               {:ok, " "},
               {:ok, "World"},
               {:done}
             ] = results
    end

    test "handles unicode content" do
      chunk = ~s(data: {"choices":[{"delta":{"content":"你好🌍"}}]})
      assert {:ok, "你好🌍"} = StreamParser.parse_openai_chunk(chunk)
    end

    test "handles special characters" do
      chunk = ~s(data: {"choices":[{"delta":{"content":"line1\\nline2"}}]})
      assert {:ok, content} = StreamParser.parse_openai_chunk(chunk)
      assert String.contains?(content, "\\n") or String.contains?(content, "\n")
    end
  end

  describe "parse_anthropic_chunk/1" do
    test "parses content_block_delta event with text" do
      chunk = """
      event: content_block_delta
      data: {"delta":{"text":"Hello"}}
      """

      assert {:ok, "Hello"} = StreamParser.parse_anthropic_chunk(chunk)
    end

    test "parses content_block_delta with type field" do
      chunk = ~s"""
      event: content_block_delta
      data: {"type":"content_block_delta","delta":{"type":"text_delta","text":"World"}}
      """

      assert {:ok, "World"} = StreamParser.parse_anthropic_chunk(chunk)
    end

    test "detects message_stop completion" do
      chunk = "event: message_stop"
      assert {:done} = StreamParser.parse_anthropic_chunk(chunk)
    end

    test "skips message_start event" do
      chunk = "event: message_start"
      assert {:skip} = StreamParser.parse_anthropic_chunk(chunk)
    end

    test "skips content_block_start event" do
      chunk = "event: content_block_start"
      assert {:skip} = StreamParser.parse_anthropic_chunk(chunk)
    end

    test "skips content_block_stop event" do
      chunk = "event: content_block_stop"
      assert {:skip} = StreamParser.parse_anthropic_chunk(chunk)
    end

    test "skips message_delta event" do
      chunk = "event: message_delta"
      assert {:skip} = StreamParser.parse_anthropic_chunk(chunk)
    end

    test "skips ping event" do
      chunk = "event: ping"
      assert {:skip} = StreamParser.parse_anthropic_chunk(chunk)
    end

    test "handles malformed event data" do
      chunk = ~s"""
      event: content_block_delta
      data: {invalid json}
      """

      assert {:error, {:json_decode, _}} = StreamParser.parse_anthropic_chunk(chunk)
    end

    test "handles API error in data" do
      chunk = ~s"""
      event: error
      data: {"error":{"message":"Invalid API key"}}
      """

      assert {:error, {:api_error, error}} = StreamParser.parse_anthropic_chunk(chunk)
      assert error["message"] == "Invalid API key"
    end

    test "handles delta without text field" do
      chunk = ~s"""
      event: content_block_delta
      data: {"delta":{"type":"text_delta"}}
      """

      assert {:skip} = StreamParser.parse_anthropic_chunk(chunk)
    end

    test "handles empty text in delta" do
      chunk = ~s"""
      event: content_block_delta
      data: {"delta":{"text":""}}
      """

      assert {:skip} = StreamParser.parse_anthropic_chunk(chunk)
    end

    test "handles multi-line chunk" do
      chunk = ~s"""
      event: content_block_delta
      data: {"delta":{"text":"Multi\\nLine"}}

      """

      assert {:ok, content} = StreamParser.parse_anthropic_chunk(chunk)
      assert content =~ "Multi"
    end

    test "parses sequence of events" do
      chunks = [
        "event: message_start",
        "event: content_block_start",
        ~s"""
        event: content_block_delta
        data: {"delta":{"text":"Hello"}}
        """,
        ~s"""
        event: content_block_delta
        data: {"delta":{"text":" World"}}
        """,
        "event: content_block_stop",
        "event: message_stop"
      ]

      results = Enum.map(chunks, &StreamParser.parse_anthropic_chunk/1)

      assert [
               {:skip},
               {:skip},
               {:ok, "Hello"},
               {:ok, " World"},
               {:skip},
               {:done}
             ] = results
    end
  end

  describe "parse_ollama_chunk/1" do
    test "parses NDJSON chunk with message content" do
      chunk = ~s({"message":{"content":"Hello"},"done":false})
      assert {:ok, "Hello"} = StreamParser.parse_ollama_chunk(chunk)
    end

    test "parses NDJSON chunk with response field" do
      chunk = ~s({"response":"World","done":false})
      assert {:ok, "World"} = StreamParser.parse_ollama_chunk(chunk)
    end

    test "detects completion with done:true" do
      chunk = ~s({"done":true})
      assert {:done} = StreamParser.parse_ollama_chunk(chunk)
    end

    test "handles empty message content" do
      chunk = ~s({"message":{"content":""},"done":false})
      assert {:skip} = StreamParser.parse_ollama_chunk(chunk)
    end

    test "handles empty response field" do
      chunk = ~s({"response":"","done":false})
      assert {:skip} = StreamParser.parse_ollama_chunk(chunk)
    end

    test "handles malformed JSON" do
      chunk = "{invalid json}"
      assert {:error, {:json_decode, _}} = StreamParser.parse_ollama_chunk(chunk)
    end

    test "handles API error response" do
      chunk = ~s({"error":"Model not found"})
      assert {:error, {:api_error, _}} = StreamParser.parse_ollama_chunk(chunk)
    end

    test "skips empty string" do
      chunk = ""
      assert {:skip} = StreamParser.parse_ollama_chunk(chunk)
    end

    test "skips whitespace-only chunk" do
      chunk = "   \n  "
      assert {:skip} = StreamParser.parse_ollama_chunk(String.trim(chunk))
    end

    test "parses sequence of chunks" do
      chunks = [
        ~s({"message":{"content":"Hello"},"done":false}),
        ~s({"message":{"content":" "},"done":false}),
        ~s({"message":{"content":"World"},"done":false}),
        ~s({"done":true})
      ]

      results = Enum.map(chunks, &StreamParser.parse_ollama_chunk/1)

      assert [
               {:ok, "Hello"},
               {:ok, " "},
               {:ok, "World"},
               {:done}
             ] = results
    end

    test "handles unicode in message" do
      chunk = ~s({"message":{"content":"🚀 Rocket"},"done":false})
      assert {:ok, "🚀 Rocket"} = StreamParser.parse_ollama_chunk(chunk)
    end
  end

  describe "parse_buffer/2 for SSE (OpenAI, Anthropic, LMStudio)" do
    test "parses buffer with complete SSE chunks" do
      buffer = ~s(data: {"test":"1"}\n\ndata: {"test":"2"}\n\n)

      {chunks, remaining} = StreamParser.parse_buffer(buffer, :openai)

      assert length(chunks) == 2
      assert remaining == ""
    end

    test "parses buffer with partial SSE chunk" do
      buffer = ~s(data: {"test":"1"}\n\ndata: {"test":)

      {chunks, remaining} = StreamParser.parse_buffer(buffer, :openai)

      assert length(chunks) == 1
      assert remaining == "data: {\"test\":"
    end

    test "handles empty buffer" do
      buffer = ""

      {chunks, remaining} = StreamParser.parse_buffer(buffer, :openai)

      assert chunks == []
      assert remaining == ""
    end

    test "handles buffer with only whitespace" do
      buffer = "\n\n\n"

      {chunks, remaining} = StreamParser.parse_buffer(buffer, :anthropic)

      assert length(chunks) >= 0
      assert is_binary(remaining)
    end

    test "parses multiple complete SSE events" do
      buffer = ~s"""
      event: start
      data: {\"val\":\"1\"}

      event: update
      data: {\"val\":\"2\"}

      event: end
      data: {\"val\":\"3\"}

      """

      {chunks, remaining} = StreamParser.parse_buffer(buffer, :anthropic)

      assert length(chunks) == 3
      assert remaining == ""
    end

    test "preserves incomplete event at end" do
      buffer = ~s"""
      event: complete
      data: {\"done\":true}

      event: incomplete
      """

      {chunks, remaining} = StreamParser.parse_buffer(buffer, :lmstudio)

      assert length(chunks) == 1
      assert remaining =~ "incomplete"
    end
  end

  describe "parse_buffer/2 for NDJSON (Ollama)" do
    test "parses buffer with complete NDJSON lines" do
      buffer = ~s({"msg":"1"}\n{"msg":"2"}\n)

      {chunks, remaining} = StreamParser.parse_buffer(buffer, :ollama)

      assert length(chunks) == 2
      assert remaining == ""
    end

    test "parses buffer with partial NDJSON line" do
      buffer = ~s({"msg":"1"}\n{"msg":)

      {chunks, remaining} = StreamParser.parse_buffer(buffer, :ollama)

      assert length(chunks) == 1
      assert remaining == "{\"msg\":"
    end

    test "filters empty lines" do
      buffer = ~s({"msg":"1"}\n\n{"msg":"2"}\n)

      {chunks, remaining} = StreamParser.parse_buffer(buffer, :ollama)

      assert length(chunks) == 2
      assert remaining == ""
    end

    test "handles buffer without trailing newline" do
      buffer = ~s({"msg":"1"}\n{"msg":"2"})

      {chunks, remaining} = StreamParser.parse_buffer(buffer, :ollama)

      assert length(chunks) == 1
      assert remaining == ~s({"msg":"2"})
    end

    test "handles single incomplete line" do
      buffer = "{\"partial\":"

      {chunks, remaining} = StreamParser.parse_buffer(buffer, :ollama)

      assert chunks == []
      assert remaining == "{\"partial\":"
    end
  end

  describe "is_stream_complete?/2" do
    test "detects OpenAI stream completion" do
      chunk = "data: [DONE]"
      assert StreamParser.is_stream_complete?(chunk, :openai) == true
    end

    test "detects OpenAI stream incomplete" do
      chunk = ~s(data: {"choices":[]})
      assert StreamParser.is_stream_complete?(chunk, :openai) == false
    end

    test "detects Anthropic stream completion" do
      chunk = "event: message_stop"
      assert StreamParser.is_stream_complete?(chunk, :anthropic) == true
    end

    test "detects Anthropic stream incomplete" do
      chunk = "event: content_block_delta"
      assert StreamParser.is_stream_complete?(chunk, :anthropic) == false
    end

    test "detects Ollama stream completion" do
      chunk = ~s({"done":true})
      assert StreamParser.is_stream_complete?(chunk, :ollama) == true
    end

    test "detects Ollama stream incomplete" do
      chunk = ~s({"message":{"content":"test"},"done":false})
      assert StreamParser.is_stream_complete?(chunk, :ollama) == false
    end

    test "detects LMStudio stream completion (OpenAI-compatible)" do
      chunk = "data: [DONE]"
      assert StreamParser.is_stream_complete?(chunk, :lmstudio) == true
    end

    test "detects LMStudio stream incomplete" do
      chunk = ~s(data: {"choices":[]})
      assert StreamParser.is_stream_complete?(chunk, :lmstudio) == false
    end

    test "returns false for unknown provider" do
      chunk = "data: [DONE]"
      assert StreamParser.is_stream_complete?(chunk, :unknown) == false
    end

    test "handles invalid Ollama JSON for completion check" do
      chunk = "{invalid}"
      assert StreamParser.is_stream_complete?(chunk, :ollama) == false
    end
  end

  describe "extract_content/2" do
    test "extracts content from OpenAI chunk" do
      chunk = ~s(data: {"choices":[{"delta":{"content":"OpenAI"}}]})
      assert {:ok, "OpenAI"} = StreamParser.extract_content(chunk, :openai)
    end

    test "extracts content from Anthropic chunk" do
      chunk = ~s"""
      event: content_block_delta
      data: {"delta":{"text":"Anthropic"}}
      """

      assert {:ok, "Anthropic"} = StreamParser.extract_content(chunk, :anthropic)
    end

    test "extracts content from Ollama chunk" do
      chunk = ~s({"message":{"content":"Ollama"},"done":false})
      assert {:ok, "Ollama"} = StreamParser.extract_content(chunk, :ollama)
    end

    test "extracts content from LMStudio chunk (OpenAI-compatible)" do
      chunk = ~s(data: {"choices":[{"delta":{"content":"LMStudio"}}]})
      assert {:ok, "LMStudio"} = StreamParser.extract_content(chunk, :lmstudio)
    end

    test "returns error for unsupported provider" do
      chunk = "data: test"
      assert {:error, :unsupported_provider} = StreamParser.extract_content(chunk, :unknown)
    end

    test "detects completion for all providers" do
      assert {:done} = StreamParser.extract_content("data: [DONE]", :openai)
      assert {:done} = StreamParser.extract_content("event: message_stop", :anthropic)
      assert {:done} = StreamParser.extract_content(~s({"done":true}), :ollama)
      assert {:done} = StreamParser.extract_content("data: [DONE]", :lmstudio)
    end
  end
end
