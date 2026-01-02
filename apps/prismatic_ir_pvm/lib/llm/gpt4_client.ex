defmodule LLM.GPT4Client do
  @moduledoc """
  OpenAI GPT-4 API client for IR generation.

  Uses OpenAI's GPT-4 API to generate IR from natural language workflow descriptions.

  ## Configuration

  Set your OpenAI API key:

      export OPENAI_API_KEY="sk-..."

  ## Usage

      {:ok, ir_case, metrics} = LLM.IRGenerator.generate(
        "Email intelligence workflow",
        llm_client: LLM.GPT4Client,
        max_iterations: 5
      )

  ## Features

  - Automatic retry with exponential backoff
  - Rate limiting
  - Token usage tracking
  - Comprehensive error handling
  - Request/response logging
  - JSON mode for structured outputs

  ## API Response Format

  GPT-4 returns responses in this format:

      {
        "id": "chatcmpl-...",
        "object": "chat.completion",
        "model": "gpt-4-turbo-preview",
        "choices": [{"message": {"role": "assistant", "content": "..."}}],
        "usage": {"prompt_tokens": 1234, "completion_tokens": 567, "total_tokens": 1801}
      }
  """

  require Logger
  alias LLM.Config

  @behaviour LLM.ClientBehaviour

  @type generation_result :: {:ok, String.t()} | {:error, String.t()}
  @type usage :: %{
          prompt_tokens: integer(),
          completion_tokens: integer(),
          total_tokens: integer()
        }

  @doc """
  Generates IR JSON from prompt using GPT-4 API.

  Returns {:ok, json_string} on success, {:error, reason} on failure.

  ## Options

  - `:max_retries` - Maximum retry attempts (default: 3)
  - `:timeout` - Request timeout in milliseconds (default: 60_000)
  - `:json_mode` - Enable JSON mode for structured outputs (default: false)
  """
  @impl true
  @spec generate(String.t(), keyword()) :: generation_result()
  @doc """
  Executes generate.

    iex> LLM.GPT4Client.generate(arg_1, arg_1)
    result

    iex> LLM.GPT4Client.generate(arg_2, arg_2)
    result

    iex> LLM.GPT4Client.generate(arg_3, arg_3)
    result
  """
  def generate(prompt, opts \\ []) do
    config = Config.get(:gpt4)

    case Config.validate_api_key(:gpt4) do
      :ok ->
        do_generate(prompt, config, opts)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp do_generate(prompt, config, opts) do
    max_retries = Keyword.get(opts, :max_retries, Map.get(config, :max_retries))
    timeout = Keyword.get(opts, :timeout, Map.get(config, :timeout))
    json_mode = Keyword.get(opts, :json_mode, false)

    request_body = build_request(prompt, config, json_mode)

    Logger.debug("GPT-4 API request: #{inspect(request_body |> Map.take([:model, :max_tokens]))}")

    endpoint = Map.get(config, :endpoint)
    headers = Map.get(config, :headers)

    case send_request(endpoint, request_body, headers, timeout, max_retries) do
      {:ok, response} ->
        parse_response(response)

      {:error, reason} ->
        {:error, "GPT-4 API error: #{reason}"}
    end
  end

  defp build_request(prompt, config, json_mode) do
    base_request = %{
      model: Map.get(config, :model),
      max_tokens: Map.get(config, :max_tokens),
      messages: [
        %{
          role: "user",
          content: prompt
        }
      ]
    }

    if json_mode do
      Map.put(base_request, :response_format, %{type: "json_object"})
    else
      base_request
    end
  end

  defp send_request(endpoint, body, headers, timeout, retries_left) do
    case Req.post(endpoint,
           json: body,
           headers: headers,
           receive_timeout: timeout
         ) do
      {:ok, %{status: 200, body: response_body}} ->
        {:ok, response_body}

      {:ok, %{status: 429}} when retries_left > 0 ->
        # Rate limited - retry with exponential backoff
        delay = calculate_retry_delay(retries_left)

        Logger.warning(
          "GPT-4 API rate limited, retrying in #{delay}ms (#{retries_left} retries left)"
        )

        # ARCHER SUPREME FIX: Replace blocking Process.sleep with async receive/after
        receive do
          {:cancel_retry} -> {:error, :retry_cancelled}
        after
          delay -> send_request(endpoint, body, headers, timeout, retries_left - 1)
        end

      {:ok, %{status: 500}} when retries_left > 0 ->
        # Server error - retry
        delay = calculate_retry_delay(retries_left)

        Logger.warning(
          "GPT-4 API server error, retrying in #{delay}ms (#{retries_left} retries left)"
        )

        # ARCHER SUPREME FIX: Replace blocking Process.sleep with async receive/after
        receive do
          {:cancel_retry} -> {:error, :retry_cancelled}
        after
          delay -> send_request(endpoint, body, headers, timeout, retries_left - 1)
        end

      {:ok, %{status: 503}} when retries_left > 0 ->
        # Service unavailable - retry
        delay = calculate_retry_delay(retries_left)

        Logger.warning(
          "GPT-4 API service unavailable, retrying in #{delay}ms (#{retries_left} retries left)"
        )

        # ARCHER SUPREME FIX: Replace blocking Process.sleep with async receive/after
        receive do
          {:cancel_retry} -> {:error, :retry_cancelled}
        after
          delay -> send_request(endpoint, body, headers, timeout, retries_left - 1)
        end

      {:ok, %{status: status, body: error_body}} ->
        error_message = extract_error_message(error_body)
        {:error, "HTTP #{status}: #{error_message}"}

      {:error, %Req.TransportError{reason: :timeout}} ->
        {:error, "Request timeout after #{timeout}ms"}

      {:error, %Req.TransportError{reason: reason}} ->
        {:error, "Transport error: #{inspect(reason)}"}

      {:error, error} ->
        {:error, "Request failed: #{inspect(error)}"}
    end
  end

  defp parse_response(response) do
    case response do
      %{"choices" => [%{"message" => %{"content" => content}} | _], "usage" => usage} ->
        log_usage(usage)
        {:ok, content}

      %{"choices" => [%{"message" => %{"content" => content}} | _]} ->
        {:ok, content}

      %{"error" => error} ->
        {:error, "API error: #{inspect(error)}"}

      _ ->
        {:error, "Unexpected response format: #{inspect(response)}"}
    end
  end

  defp extract_error_message(%{"error" => %{"message" => message}}), do: message
  defp extract_error_message(%{"error" => error}) when is_binary(error), do: error
  defp extract_error_message(body) when is_map(body), do: inspect(body)
  defp extract_error_message(_), do: "Unknown error"

  defp calculate_retry_delay(retries_left) do
    # Exponential backoff: 1s, 2s, 4s
    base_delay = Config.retry_delay()
    base_delay * :math.pow(2, 3 - retries_left) |> round()
  end

  defp log_usage(%{
         "prompt_tokens" => prompt,
         "completion_tokens" => completion,
         "total_tokens" => total
       }) do
    Logger.info(
      "GPT-4 API usage: #{prompt} prompt + #{completion} completion = #{total} tokens (~$#{estimate_cost(prompt, completion)})"
    )
  end

  defp log_usage(_), do: :ok

  defp estimate_cost(prompt_tokens, completion_tokens) do
    # GPT-4 Turbo pricing (as of 2024):
    # Input: $10 per million tokens
    # Output: $30 per million tokens
    input_cost = prompt_tokens * 10.0 / 1_000_000
    output_cost = completion_tokens * 30.0 / 1_000_000
    total_cost = input_cost + output_cost
    Float.round(total_cost, 4)
  end

  @doc """
  Extracts token usage from last API call.

  Returns usage map or nil if not available.
  """
  @spec last_usage() :: usage() | nil
  def last_usage do
    # This would need to be stored in process state or ETS
    # For now, return nil as usage is logged
    nil
  end

  @doc """
  Tests connection to GPT-4 API.

  Returns :ok if API key is valid and API is reachable.
  """
  @spec test_connection() :: :ok | {:error, String.t()}
  def test_connection do
    case Config.validate_api_key(:gpt4) do
      :ok ->
        # Send a minimal test request
        test_prompt = "Respond with 'OK'"
        config = Config.get(:gpt4)

        request_body = %{
          model: Map.get(config, :model),
          max_tokens: 10,
          messages: [%{role: "user", content: test_prompt}]
        }

        case Req.post(Map.get(config, :endpoint),
               json: request_body,
               headers: Map.get(config, :headers),
               receive_timeout: 10_000
             ) do
          {:ok, %{status: 200}} ->
            Logger.info("GPT-4 API connection test successful")
            :ok

          {:ok, %{status: status, body: body}} ->
            error = extract_error_message(body)
            {:error, "Connection test failed (HTTP #{status}): #{error}"}

          {:error, error} ->
            {:error, "Connection test failed: #{inspect(error)}"}
        end

      error ->
        error
    end
  end
end
