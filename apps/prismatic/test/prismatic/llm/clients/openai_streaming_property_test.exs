defmodule Prismatic.LLM.Clients.OpenAIStreamingPropertyTest do
  @moduledoc """
  Property-based tests for the OpenAI SSE streaming path of
  `Prismatic.LLM.Clients.OpenAI.run/3`.

  Every request is served by a local Bypass server reached through
  `config :prismatic, Prismatic.LLM.Clients.OpenAI, base_url: ...`, so the real
  `Finch.stream/5` path, the SSE buffer reassembly and the delta/usage parsing all
  run and no request leaves the machine. The server streams a generated SSE body in
  generated chunk sizes, so events and multi-byte characters are split at arbitrary
  byte offsets.

  Invariants:
  - streamed tokens, in order, equal the final response, whatever the chunking
  - usage in the final event is reported exactly
  - the prompt reaches the server unchanged, whatever its characters
  - unusual model and temperature values still return a result tuple
  - a raise, throw or exit inside the caller's stream function never escapes run/3
  - without an API key, run/3 returns the typed config error, never calls the
    stream function and never reaches the server

  Example tests cover a non-200 stream, malformed `data:` lines and an error
  event inside the stream.

  The suite is `async: false` because it mutates `OPENAI_API_KEY` and application
  env; `setup` restores both.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties
  import StreamData

  alias Prismatic.LLM.Clients.OpenAI

  @moduletag :capture_log

  @path "/v1/chat/completions"
  @max_runs 40

  setup_all do
    {:ok, _} = Application.ensure_all_started(:bypass)
    :ok
  end

  setup do
    original_api_key = System.get_env("OPENAI_API_KEY")
    original_app_env = Application.fetch_env(:prismatic, OpenAI)

    bypass = Bypass.open()
    {:ok, response} = Agent.start_link(fn -> {sse_body(["ok"], usage(1, 1)), [64]} end)
    test_pid = self()

    Bypass.stub(bypass, "POST", @path, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      send(test_pid, {:openai_request, Jason.decode!(body)})

      case Agent.get(response, & &1) do
        {sse, chunk_sizes} -> serve_chunked(conn, 200, sse, chunk_sizes)
        {sse, chunk_sizes, status} -> serve_chunked(conn, status, sse, chunk_sizes)
      end
    end)

    Application.put_env(:prismatic, OpenAI, base_url: "http://localhost:#{bypass.port}/v1")
    System.put_env("OPENAI_API_KEY", "sk-test-property")

    on_exit(fn ->
      if original_api_key do
        System.put_env("OPENAI_API_KEY", original_api_key)
      else
        System.delete_env("OPENAI_API_KEY")
      end

      case original_app_env do
        {:ok, value} -> Application.put_env(:prismatic, OpenAI, value)
        :error -> Application.delete_env(:prismatic, OpenAI)
      end
    end)

    %{response: response}
  end

  describe "streaming property tests" do
    property "streamed tokens equal the final response for any chunking", %{response: response} do
      check all(
              tokens <- list_of(string(:printable, min_length: 1, max_length: 12), min_length: 1),
              chunk_sizes <- list_of(integer(1..40), min_length: 1, max_length: 8),
              model <- member_of(["gpt-3.5-turbo", "gpt-4o", "gpt-4o-mini"]),
              temperature <- float(min: 0.0, max: 2.0),
              max_tokens <- integer(1..100),
              max_runs: @max_runs
            ) do
        flush_mailbox()
        Agent.update(response, fn _ -> {sse_body(tokens, usage(3, 4)), chunk_sizes} end)
        test_pid = self()

        assert {:ok, final_response, _usage} =
                 OpenAI.run(model, "prompt",
                   stream: fn token -> send(test_pid, {:token, token}) end,
                   temperature: temperature,
                   max_tokens: max_tokens
                 )

        streamed = drain_tokens()

        # Lost content would be missing from both; duplicated content would make
        # the streamed sequence longer than what the server sent.
        assert streamed == tokens
        assert Enum.join(streamed) == final_response
        assert_received {:openai_request, %{"model" => _, "stream" => true}}
        refute_received {:openai_request, _}
      end
    end

    property "usage from the final event is reported exactly", %{response: response} do
      check all(
              input_tokens <- integer(0..100_000),
              output_tokens <- integer(0..100_000),
              max_runs: @max_runs
            ) do
        flush_mailbox()

        Agent.update(response, fn _ ->
          {sse_body(["a", "b"], usage(input_tokens, output_tokens)), [17]}
        end)

        assert {:ok, "ab", usage} =
                 OpenAI.run("gpt-3.5-turbo", "prompt", stream: fn _token -> :ok end)

        assert usage == %{
                 input_tokens: input_tokens,
                 output_tokens: output_tokens,
                 total_tokens: input_tokens + output_tokens
               }

        assert_received {:openai_request, _}
        refute_received {:openai_request, _}
      end
    end

    property "the prompt reaches the server unchanged for every prompt type" do
      check all(
              prompt_type <-
                member_of([:empty, :short, :medium, :long, :unicode, :special_chars, :mixed]),
              max_runs: @max_runs
            ) do
        flush_mailbox()
        prompt = generate_prompt_by_type(prompt_type)

        assert {:ok, "ok", %{total_tokens: 2}} =
                 OpenAI.run("gpt-3.5-turbo", prompt, stream: fn _token -> :ok end)

        assert_received {:openai_request,
                         %{"messages" => [%{"role" => "user", "content" => ^prompt}]}}

        refute_received {:openai_request, _}
      end
    end
  end

  describe "streaming error responses" do
    test "a non-200 stream returns the HTTP error and calls no stream function",
         %{response: response} do
      Agent.update(response, fn _ -> {sse_body(["never"], usage(1, 1)), [64], 500} end)
      test_pid = self()

      assert {:error, "HTTP error 500"} =
               OpenAI.run("gpt-4o", "prompt", stream: fn t -> send(test_pid, {:token, t}) end)

      refute_received {:token, _}
    end

    test "malformed data lines are skipped and valid events still stream",
         %{response: response} do
      body =
        IO.iodata_to_binary([
          event(%{"choices" => [%{"delta" => %{"content" => "a"}}]}),
          "data: {not json\n\n",
          ": comment line\n\n",
          event(%{"choices" => [%{"delta" => %{"content" => "b"}}]}),
          event(%{"choices" => [], "usage" => usage(2, 2)}),
          "data: [DONE]\n\n"
        ])

      Agent.update(response, fn _ -> {body, [5, 11]} end)
      test_pid = self()

      assert {:ok, "ab", %{total_tokens: 4}} =
               OpenAI.run("gpt-4o", "prompt", stream: fn t -> send(test_pid, {:token, t}) end)

      assert drain_tokens() == ["a", "b"]
    end

    test "an error event in the stream returns the API error", %{response: response} do
      body =
        IO.iodata_to_binary([
          event(%{"choices" => [%{"delta" => %{"content" => "partial"}}]}),
          event(%{"error" => %{"message" => "context_length_exceeded"}}),
          "data: [DONE]\n\n"
        ])

      Agent.update(response, fn _ -> {body, [64]} end)

      assert {:error, "API error: context_length_exceeded"} =
               OpenAI.run("gpt-4o", "prompt", stream: fn _token -> :ok end)
    end
  end

  describe "error handling properties" do
    property "unusual model and temperature values still return a result tuple" do
      check all(
              model <-
                one_of([
                  string(:printable, max_length: 50),
                  constant(nil),
                  constant(:invalid_atom),
                  constant(123)
                ]),
              temperature <-
                one_of([float(), string(:alphanumeric), constant(nil), constant(:invalid)]),
              max_runs: @max_runs
            ) do
        flush_mailbox()

        # No try/catch: if run/3 raised on these values the property must go red.
        result =
          OpenAI.run(model, "test prompt", stream: fn _token -> :ok end, temperature: temperature)

        assert match?({:ok, _, _}, result) or match?({:error, _}, result),
               "run/3 returned an unexpected shape: #{inspect(result)}"

        # The request was really sent; the property is not decided before HTTP.
        assert_received {:openai_request, %{"messages" => _}}
        refute_received {:openai_request, _}
      end
    end

    property "a failing stream function never escapes run/3", %{response: response} do
      check all(
              exception_type <- member_of([:throw, :error, :exit, :undefined_function]),
              max_runs: @max_runs
            ) do
        flush_mailbox()
        Agent.update(response, fn _ -> {sse_body(["a", "b"], usage(1, 2)), [9]} end)
        test_pid = self()

        stream_fun = fn _token ->
          send(test_pid, :stream_fun_called)

          case exception_type do
            :throw -> throw(:test_exception)
            :error -> raise RuntimeError, "test error"
            :exit -> exit(:test_exit)
            :undefined_function -> apply(__MODULE__, :non_existent_function, [])
          end
        end

        # No try/catch here: an exception that escapes run/3 fails the property.
        assert {:ok, "ab", %{total_tokens: 3}} =
                 OpenAI.run("gpt-3.5-turbo", "test", stream: stream_fun)

        # Once per token, both in this iteration (the mailbox was flushed above).
        assert_received :stream_fun_called
        assert_received :stream_fun_called
        refute_received :stream_fun_called
      end
    end

    property "without an API key run/3 returns the typed config error and sends nothing" do
      check all(
              key_state <- member_of([:missing, :empty]),
              prompt <- string(:printable, max_length: 30),
              model <- member_of(["gpt-3.5-turbo", "gpt-4o"]),
              max_runs: @max_runs
            ) do
        flush_mailbox()

        expected =
          case key_state do
            :missing ->
              System.delete_env("OPENAI_API_KEY")
              {:error, {:config, {:missing_env, "OPENAI_API_KEY"}}}

            :empty ->
              System.put_env("OPENAI_API_KEY", "")
              {:error, {:config, {:empty_env, "OPENAI_API_KEY"}}}
          end

        test_pid = self()

        assert OpenAI.run(model, prompt, stream: fn t -> send(test_pid, {:token, t}) end) ==
                 expected

        refute_received {:token, _}
        refute_received {:openai_request, _}
      end
    end
  end

  # Builds an OpenAI-shaped SSE body: one delta event per token, a usage event with
  # an empty choices list (as sent with stream_options.include_usage), then [DONE].
  defp sse_body(tokens, usage) do
    deltas =
      Enum.map(tokens, fn token ->
        event(%{"choices" => [%{"index" => 0, "delta" => %{"content" => token}}]})
      end)

    IO.iodata_to_binary([deltas, event(%{"choices" => [], "usage" => usage}), "data: [DONE]\n\n"])
  end

  defp event(data), do: ["data: ", Jason.encode!(data), "\n\n"]

  defp usage(input, output) do
    %{"prompt_tokens" => input, "completion_tokens" => output, "total_tokens" => input + output}
  end

  # Sends the body in chunks whose byte sizes cycle through chunk_sizes, so SSE
  # events and multi-byte UTF-8 characters are split at arbitrary offsets.
  defp serve_chunked(conn, status, body, chunk_sizes) do
    conn =
      conn
      |> Plug.Conn.put_resp_content_type("text/event-stream")
      |> Plug.Conn.send_chunked(status)

    body
    |> split_by_sizes(Stream.cycle(chunk_sizes))
    |> Enum.reduce(conn, fn piece, acc ->
      {:ok, acc} = Plug.Conn.chunk(acc, piece)
      acc
    end)
  end

  defp split_by_sizes(binary, sizes) do
    sizes
    |> Enum.reduce_while({binary, []}, fn
      _size, {"", acc} ->
        {:halt, {"", acc}}

      size, {rest, acc} when byte_size(rest) <= size ->
        {:halt, {"", [rest | acc]}}

      size, {rest, acc} ->
        <<piece::binary-size(size), tail::binary>> = rest
        {:cont, {tail, [piece | acc]}}
    end)
    |> elem(1)
    |> Enum.reverse()
  end

  # Each check iteration runs in the same test process, so messages left by an
  # earlier iteration would otherwise satisfy a later iteration's assert_received.
  defp flush_mailbox do
    receive do
      _ -> flush_mailbox()
    after
      0 -> :ok
    end
  end

  defp drain_tokens(acc \\ []) do
    receive do
      {:token, token} -> drain_tokens([token | acc])
    after
      0 -> Enum.reverse(acc)
    end
  end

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
end
