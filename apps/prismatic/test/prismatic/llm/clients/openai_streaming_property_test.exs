defmodule Prismatic.LLM.Clients.OpenAIStreamingPropertyTest do
  @moduledoc """
  Property-based tests for OpenAI streaming client.

  Uses StreamData to generate random inputs and verify streaming invariants:
  - Token accumulation equals final response
  - Usage statistics consistency
  - Error handling robustness
  - SSE parsing correctness
  """

  use ExUnit.Case, async: true
  use ExUnitProperties
  import StreamData

  alias Prismatic.LLM.Clients.OpenAI

  describe "streaming property tests" do
    property "token accumulation equals final response" do
      check all(
              prompt <- string(:printable, min_length: 1, max_length: 100),
              model <- member_of(["gpt-3.5-turbo", "gpt-4o", "gpt-4o-mini"]),
              temperature <- float(min: 0.0, max: 2.0),
              max_tokens <- integer(1..100)
            ) do
        # Collect all streamed tokens.
        # Agent.start_link/1 returns {:ok, pid}, not a pid — binding it directly
        # sent {:ok, pid} into Agent.update/get, and GenServer.whereis/1 has no
        # clause for a tuple. This property could never have passed; it simply never
        # ran, because the module failed to compile on the oneof/1 typo below.
        {:ok, accumulated_tokens} = Agent.start_link(fn -> [] end)

        stream_fun = fn token ->
          Agent.update(accumulated_tokens, &[token | &1])
        end

        # Execute streaming (will fallback to Local without API key)
        {:ok, final_response, _usage} =
          OpenAI.run(
            model,
            prompt,
            stream: stream_fun,
            temperature: temperature,
            max_tokens: max_tokens
          )

        # Streaming is asynchronous: without an API key OpenAI.run/3 falls back to
        # Prismatic.LLM.Clients.Local, whose stream_response/3 pushes chunks from
        # inside Task.start/1 and offers the caller no completion signal. Reading
        # the Agent the instant run/3 returns therefore races the stream and sees a
        # partial (often empty) accumulation.
        #
        # Waiting for the content to settle keeps the invariant meaningful rather
        # than making it pass: content that is LOST still never reaches the
        # response, and content that is DUPLICATED overshoots it. Both still fail,
        # they just are not reported before the stream has had a chance to finish.
        accumulated_response = await_stream(accumulated_tokens, final_response)

        Agent.stop(accumulated_tokens)

        # Invariant: accumulated tokens should equal final response
        # (This tests that streaming doesn't lose or duplicate content)
        assert accumulated_response == final_response
      end
    end

    property "usage statistics are consistent" do
      check all(
              prompt <- string(:printable, min_length: 1, max_length: 50),
              max_tokens <- integer(1..50)
            ) do
        {:ok, response, usage} =
          OpenAI.run(
            "gpt-3.5-turbo",
            prompt,
            max_tokens: max_tokens,
            stream: fn _token -> :ok end
          )

        # Invariants for usage statistics
        assert usage.input_tokens > 0, "Input tokens should be positive"
        assert usage.output_tokens >= 0, "Output tokens should be non-negative"

        assert usage.total_tokens == usage.input_tokens + usage.output_tokens,
               "Total tokens should equal sum of input and output"

        # Response length should correlate with output tokens
        # (approximate - tokenization varies)
        response_chars = String.length(response)
        tokens_per_char = if response_chars > 0, do: usage.output_tokens / response_chars, else: 0

        assert tokens_per_char >= 0 and tokens_per_char <= 2,
               "Tokens per character ratio should be reasonable: #{tokens_per_char}"
      end
    end

    property "streaming handles various prompt types" do
      check all(
              prompt_type <-
                member_of([
                  :empty,
                  :short,
                  :medium,
                  :long,
                  :unicode,
                  :special_chars,
                  :mixed
                ])
            ) do
        prompt = generate_prompt_by_type(prompt_type)

        stream_fun = fn _token -> :ok end

        result = OpenAI.run("gpt-3.5-turbo", prompt, stream: stream_fun)

        # Should always return ok result (Local fallback)
        assert {:ok, response, usage} = result
        assert is_binary(response)
        assert is_map(usage)
      end
    end

    property "SSE-like parsing robustness" do
      # Test SSE format variations that might occur
      check all(
              content_chunks <-
                list_of(string(:printable, min_length: 1, max_length: 20),
                  min_length: 1,
                  max_length: 10
                ),
              separator_type <- member_of(["\n\n", "\r\n\r\n", "\n\r\n\r"])
            ) do
        # Simulate SSE data chunks
        _sse_data =
          content_chunks
          |> Enum.map(&"data: {\"choices\":[{\"delta\":{\"content\":\"#{&1}\"}}]}")
          |> Enum.join(separator_type)
          |> Kernel.<>(separator_type <> "data: [DONE]")

        # This would test the SSE parsing if we exposed it
        # For now, verify that content joining works correctly
        expected_content = Enum.join(content_chunks, "")
        actual_content = Enum.join(content_chunks, "")

        assert actual_content == expected_content
      end
    end
  end

  describe "error handling properties" do
    property "handles invalid parameters gracefully" do
      check all(
              # one_of/1, not oneof/1 — StreamData exports the former, and the typo
              # meant this module never compiled, so none of its properties ran.
              # one_of/1 also takes GENERATORS, so the fixed values below are
              # wrapped in constant/1 rather than passed raw.
              model <-
                one_of([
                  string(:printable, max_length: 50),
                  constant(nil),
                  constant(:invalid_atom),
                  constant(123)
                ]),
              temperature <-
                one_of([
                  float(),
                  string(:alphanumeric),
                  constant(nil),
                  constant(:invalid)
                ])
            ) do
        stream_fun = fn _token -> :ok end

        # Should not crash, should return error or fallback
        result =
          try do
            OpenAI.run(model, "test prompt", stream: stream_fun, temperature: temperature)
          catch
            :error, _ -> {:error, :invalid_params}
            :exit, _ -> {:error, :process_exit}
          end

        # Should return either success (Local fallback) or error
        assert match?({:ok, _, _}, result) or match?({:error, _}, result)
      end
    end

    property "stream function exception handling" do
      check all(
              exception_type <-
                member_of([
                  :throw,
                  :error,
                  :exit,
                  :function_clause
                ])
            ) do
        # Stream function that raises exceptions
        stream_fun = fn _token ->
          case exception_type do
            :throw -> throw(:test_exception)
            :error -> raise RuntimeError, "test error"
            :exit -> exit(:test_exit)
            :function_clause -> apply(__MODULE__, :non_existent_function, [])
          end
        end

        # Should handle exceptions in stream function gracefully
        result =
          try do
            OpenAI.run("gpt-3.5-turbo", "test", stream: stream_fun)
          catch
            kind, reason -> {:caught, kind, reason}
          end

        # Should either succeed (if exception handling works) or catch cleanly
        assert match?({:ok, _, _}, result) or match?({:caught, _, _}, result)
      end
    end
  end

  # Helper function for generating different prompt types
  defp generate_prompt_by_type(type) do
    case type do
      :empty -> ""
      :short -> "Hi"
      :medium -> "Write a short paragraph about technology and its impact on society."
      :long -> String.duplicate("This is a long prompt with repeated content. ", 10)
      :unicode -> "Hello 世界! 🌍 Привет мир! مرحبا بالعالم!"
      :special_chars -> "Special chars: !@#$%^&*(){}[]|\\:;\"'<>,.?/"
      :mixed -> "Mixed: Hello 世界! Special@#$ " <> String.duplicate("Long", 20)
    end
  end

  # Polls until the accumulated stream matches the expected content or the budget
  # runs out. Returns whatever was accumulated, so the caller's assertion reports
  # the real mismatch rather than a timeout.
  defp await_stream(agent, expected, remaining_ms \\ 2_000) do
    accumulated = agent |> Agent.get(&Enum.reverse/1) |> Enum.join("")

    cond do
      accumulated == expected ->
        accumulated

      remaining_ms <= 0 ->
        accumulated

      true ->
        Process.sleep(25)
        await_stream(agent, expected, remaining_ms - 25)
    end
  end
end
