defmodule PrismaticWeb.LLM.CLI.Streamer do
  @moduledoc """
  Streaming response handler for LLM CLI chat.

  Handles Server-Sent Events (SSE) streams from OpenAI-compatible APIs
  and renders tokens in real-time to the terminal.

  ## Supported Backends

  - Ollama (OpenAI-compatible mode)
  - LM Studio
  - OpenRouter

  ## Features

  - Token-by-token display
  - Graceful stream interruption handling
  - Error recovery with partial content preservation
  """

  require Logger

  @type message :: %{role: atom(), content: String.t()}
  @type backend_info :: map()
  @type config :: map()

  @doc """
  Stream a response from the LLM backend and display tokens in real-time.

  Returns `{:ok, full_content}` on success or `{:error, reason}` on failure.
  """
  @spec stream_response([message()], backend_info(), config()) :: {:ok, String.t()} | {:error, term()}
  def stream_response(messages, backend_info, config) do
    case backend_info.name do
      :ollama -> stream_openai_compatible(messages, backend_info, config)
      :lmstudio -> stream_openai_compatible(messages, backend_info, config)
      :openrouter -> stream_openrouter(messages, config)
      _ -> {:error, "Streaming not supported for backend: #{backend_info.name}"}
    end
  end

  # OpenAI-compatible streaming (Ollama, LM Studio)
  defp stream_openai_compatible(messages, backend_info, config) do
    url = "#{backend_info.host}/v1/chat/completions"

    body = %{
      model: config.model || default_model(backend_info.name),
      messages: format_messages(messages),
      temperature: config.temperature,
      stream: true
    }

    stream_request(url, body, [])
  end

  # OpenRouter streaming
  defp stream_openrouter(messages, config) do
    api_key = System.get_env("OPENROUTER_API_KEY")
    url = "https://openrouter.ai/api/v1/chat/completions"

    body = %{
      model: config.model || "meta-llama/llama-3.1-8b-instruct",
      messages: format_messages(messages),
      temperature: config.temperature,
      stream: true
    }

    headers = [
      {"Authorization", "Bearer #{api_key}"},
      {"HTTP-Referer", "https://prismatic.dev"},
      {"X-Title", "Prismatic LLM Chat"}
    ]

    stream_request(url, body, headers)
  end

  defp stream_request(url, body, extra_headers) do
    # Use Req with into: :self to handle streaming
    parent = self()
    # Use :public so Task process can access the ETS table
    collected_content = :ets.new(:stream_content, [:set, :public])
    :ets.insert(collected_content, {:content, ""})

    headers = [{"Content-Type", "application/json"} | extra_headers]

    task =
      Task.async(fn ->
        case Req.post(url,
               json: body,
               headers: headers,
               receive_timeout: 300_000,
               into: fn {:data, data}, acc ->
                 # Process SSE chunks
                 process_sse_chunks(data, parent, collected_content)
                 {:cont, acc}
               end
             ) do
          {:ok, _response} ->
            [{:content, content}] = :ets.lookup(collected_content, :content)
            :ets.delete(collected_content)
            {:ok, content}

          {:error, reason} ->
            [{:content, content}] = :ets.lookup(collected_content, :content)
            :ets.delete(collected_content)

            if content == "" do
              {:error, reason}
            else
              # Return partial content on error
              {:ok, content}
            end
        end
      end)

    # Wait for task completion with bounded timeout
    # LLM streaming operations can be long-running but should complete within 5 minutes
    Task.await(task, 300_000)
  rescue
    e in [RuntimeError, ArgumentError, Jason.DecodeError, ErlangError] ->
      Logger.error("Streaming error: #{inspect(e)}")
      {:error, e}
  end

  defp process_sse_chunks(data, _parent, ets_table) do
    # Split SSE data by lines
    lines = String.split(data, "\n", trim: true)

    Enum.each(lines, fn line ->
      cond do
        String.starts_with?(line, "data: [DONE]") ->
          :ok

        String.starts_with?(line, "data: ") ->
          json_str = String.trim_leading(line, "data: ")
          process_json_chunk(json_str, ets_table)

        true ->
          :ok
      end
    end)
  end

  defp process_json_chunk(json_str, ets_table) do
    case Jason.decode(json_str) do
      {:ok, %{"choices" => [%{"delta" => %{"content" => content}} | _]}} when is_binary(content) ->
        # Print token immediately
        IO.write(content)

        # Accumulate content
        [{:content, current}] = :ets.lookup(ets_table, :content)
        :ets.insert(ets_table, {:content, current <> content})

      {:ok, %{"choices" => [%{"finish_reason" => reason} | _]}} when not is_nil(reason) ->
        # Stream finished
        :ok

      {:ok, _} ->
        # Other message types (role, etc.)
        :ok

      {:error, _} ->
        # Invalid JSON, ignore
        :ok
    end
  end

  defp format_messages(messages) do
    Enum.map(messages, fn msg ->
      %{"role" => to_string(msg.role), "content" => msg.content}
    end)
  end

  defp default_model(:ollama), do: "llama3.1:8b"
  defp default_model(:lmstudio), do: "local-model"
  defp default_model(_), do: "llama3.1:8b"
end
