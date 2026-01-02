defmodule LLM.LocalClient do
  @moduledoc """
  Generic local LLM client that works with any OpenAI-compatible API endpoint.

  Supports:
  - Ollama (http://localhost:11434)
  - LM Studio (http://localhost:1234)
  - Any custom OpenAI-compatible endpoint

  ## Configuration

  Configure via application config:

      config :prismatic_ir_pvm, :llm,
        local_endpoint: "http://localhost:11434/v1/chat/completions",
        local_model: "llama3.1",
        local_timeout: 120_000,
        local_max_retries: 3

  Or pass options directly:

      LocalClient.generate(prompt,
        endpoint: "http://localhost:1234/v1/chat/completions",
        model: "mistral-7b-instruct",
        timeout: 60_000
      )

  ## Example

      # With Ollama
      LocalClient.generate("Explain quantum computing",
        endpoint: "http://localhost:11434/v1/chat/completions",
        model: "llama3.1"
      )

      # With LM Studio
      LocalClient.generate("Write a haiku about programming",
        endpoint: "http://localhost:1234/v1/chat/completions",
        model: "TheBloke/Mistral-7B-Instruct-v0.2-GGUF"
      )
  """

  require Logger
  alias LLM.Config

  @behaviour LLM.ClientBehaviour

  @type generation_result :: {:ok, String.t()} | {:error, String.t()}

  @default_endpoint "http://localhost:11434/v1/chat/completions"
  @default_model "llama3.1"
  @default_timeout 120_000
  @default_max_retries 3

  @impl true
  @spec generate(String.t(), keyword()) :: generation_result()
  @doc """
  Executes generate.

    iex> LLM.LocalClient.generate(arg_1, arg_1)
    result

    iex> LLM.LocalClient.generate(arg_2, arg_2)
    result

    iex> LLM.LocalClient.generate(arg_3, arg_3)
    result
  """
  def generate(prompt, opts \\ []) do
    endpoint = get_endpoint(opts)
    model = get_model(opts)
    timeout = get_timeout(opts)
    max_retries = get_max_retries(opts)

    Logger.info("Local LLM request: endpoint=#{endpoint}, model=#{model}")

    request_body = build_request(prompt, model, opts)

    case send_request(endpoint, request_body, timeout, max_retries) do
      {:ok, response} ->
        process_response(response, endpoint, model)

      {:error, reason} ->
        Logger.error("Local LLM API error: #{inspect(reason)}")
        {:error, "Local LLM API request failed: #{inspect(reason)}"}
    end
  end

  @doc """
  Test connection to local LLM endpoint.

  Returns :ok if the endpoint is accessible and responds correctly,
  or {:error, reason} otherwise.
  """
  @spec test_connection(keyword()) :: :ok | {:error, String.t()}
  @doc """
  Executes test connection.

    iex> LLM.LocalClient.test_connection(arg_1)
    result

    iex> LLM.LocalClient.test_connection(arg_2)
    result

    iex> LLM.LocalClient.test_connection(arg_3)
    result
  """
  def test_connection(opts \\ []) do
    endpoint = get_endpoint(opts)
    model = get_model(opts)

    Logger.info("Testing local LLM connection: #{endpoint}")

    test_prompt = "Say 'ok' if you can read this."

    case generate(test_prompt, opts) do
      {:ok, response} when is_binary(response) and byte_size(response) > 0 ->
        Logger.info("Local LLM connection successful: model=#{model}")
        :ok

      {:ok, _} ->
        {:error, "Local LLM returned empty response"}

      {:error, reason} ->
        {:error, "Local LLM connection failed: #{reason}"}
    end
  end

  # Private functions

  defp get_endpoint(opts) do
    Keyword.get(opts, :endpoint) ||
      Application.get_env(:prismatic_ir_pvm, :llm, [])[:local_endpoint] ||
      @default_endpoint
  end

  defp get_model(opts) do
    Keyword.get(opts, :model) ||
      Application.get_env(:prismatic_ir_pvm, :llm, [])[:local_model] ||
      @default_model
  end

  defp get_timeout(opts) do
    Keyword.get(opts, :timeout) ||
      Application.get_env(:prismatic_ir_pvm, :llm, [])[:local_timeout] ||
      @default_timeout
  end

  defp get_max_retries(opts) do
    Keyword.get(opts, :max_retries) ||
      Application.get_env(:prismatic_ir_pvm, :llm, [])[:local_max_retries] ||
      @default_max_retries
  end

  defp build_request(prompt, model, opts) do
    temperature = Keyword.get(opts, :temperature, 0.7)
    max_tokens = Keyword.get(opts, :max_tokens, 4096)

    %{
      model: model,
      messages: [
        %{
          role: "user",
          content: prompt
        }
      ],
      temperature: temperature,
      max_tokens: max_tokens,
      stream: false
    }
  end

  defp send_request(endpoint, body, timeout, retries_left) do
    headers = [
      {"content-type", "application/json"},
      {"accept", "application/json"}
    ]

    case Req.post(endpoint, json: body, headers: headers, receive_timeout: timeout) do
      {:ok, %{status: 200, body: response_body}} ->
        {:ok, response_body}

      {:ok, %{status: 500}} when retries_left > 0 ->
        delay = calculate_retry_delay(retries_left)
        Logger.warning("Local LLM server error (500), retrying in #{delay}ms (#{retries_left} retries left)")
        # ARCHER SUPREME FIX: Replace blocking Process.sleep with async receive/after
        receive do
          {:cancel_retry} -> {:error, :retry_cancelled}
        after
          delay -> send_request(endpoint, body, timeout, retries_left - 1)
        end

      {:ok, %{status: 503}} when retries_left > 0 ->
        delay = calculate_retry_delay(retries_left)
        Logger.warning("Local LLM unavailable (503), retrying in #{delay}ms (#{retries_left} retries left)")
        # ARCHER SUPREME FIX: Replace blocking Process.sleep with async receive/after
        receive do
          {:cancel_retry} -> {:error, :retry_cancelled}
        after
          delay -> send_request(endpoint, body, timeout, retries_left - 1)
        end

      {:ok, %{status: status, body: error_body}} ->
        error_msg = extract_error_message(error_body)
        {:error, "HTTP #{status}: #{error_msg}"}

      {:error, %{reason: :timeout}} ->
        {:error, "Request timeout after #{timeout}ms - local LLM may be slow or unresponsive"}

      {:error, %{reason: :econnrefused}} ->
        {:error, "Connection refused - is the local LLM server running at #{endpoint}?"}

      {:error, reason} ->
        {:error, "Network error: #{inspect(reason)}"}
    end
  end

  defp calculate_retry_delay(retries_left) do
    base_delay = Config.retry_delay()
    base_delay * :math.pow(2, @default_max_retries - retries_left) |> round()
  end

  defp extract_error_message(body) when is_map(body) do
    cond do
      Map.has_key?(body, "error") and is_map(body["error"]) ->
        body["error"]["message"] || inspect(body["error"])

      Map.has_key?(body, "error") ->
        inspect(body["error"])

      true ->
        inspect(body)
    end
  end

  defp extract_error_message(body), do: inspect(body)

  defp process_response(response, endpoint, model) do
    case extract_content(response) do
      {:ok, content} ->
        log_usage(response, endpoint, model)
        {:ok, content}

      {:error, reason} ->
        {:error, "Failed to extract content from response: #{reason}"}
    end
  end

  defp extract_content(%{"choices" => [%{"message" => %{"content" => content}} | _]})
       when is_binary(content) do
    {:ok, String.trim(content)}
  end

  defp extract_content(%{"choices" => choices}) when is_list(choices) and choices == [] do
    {:error, "No choices returned in response"}
  end

  defp extract_content(response) do
    {:error, "Unexpected response format: #{inspect(response)}"}
  end

  defp log_usage(response, endpoint, model) do
    case response do
      %{"usage" => %{"prompt_tokens" => prompt, "completion_tokens" => completion, "total_tokens" => total}} ->
        Logger.info(
          "Local LLM usage (#{endpoint}): model=#{model}, " <>
            "tokens=#{total} (#{prompt} input + #{completion} output)"
        )

      _ ->
        Logger.debug("Local LLM response (no usage data): endpoint=#{endpoint}, model=#{model}")
    end
  end
end
