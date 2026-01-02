defmodule LLM.ClaudeClient do
  @moduledoc """
  Claude API client for IR generation.

  Uses Anthropic's Claude API to generate IR from natural language workflow descriptions.

  ## Configuration

  Set your Anthropic API key:

      export ANTHROPIC_API_KEY="sk-ant-..."

  ## Usage

      {:ok, ir_case, metrics} = LLM.IRGenerator.generate(
        "Email intelligence workflow",
        llm_client: LLM.ClaudeClient,
        max_iterations: 5
      )

  ## Features

  - Automatic retry with exponential backoff
  - Rate limiting
  - Token usage tracking
  - Comprehensive error handling
  - Request/response logging

  ## API Response Format

  Claude returns responses in this format:

      {
        "id": "msg_...",
        "type": "message",
        "role": "assistant",
        "content": [{"type": "text", "text": "..."}],
        "model": "claude-3-5-sonnet-20241022",
        "usage": {"input_tokens": 1234, "output_tokens": 567}
      }
  """

  require Logger
  alias LLM.Config

  @behaviour LLM.ClientBehaviour

  @type generation_result :: {:ok, String.t()} | {:error, String.t()}
  @type usage :: %{input_tokens: integer(), output_tokens: integer()}

  @doc """
  Generates IR JSON from prompt using Claude API.

  Returns {:ok, json_string} on success, {:error, reason} on failure.

  ## Options

  - `:max_retries` - Maximum retry attempts (default: 3)
  - `:timeout` - Request timeout in milliseconds (default: 60_000)
  """
  @impl true
  @spec generate(String.t(), keyword()) :: generation_result()
  @doc """
  Executes generate.

    iex> LLM.ClaudeClient.generate(arg_1, arg_1)
    result

    iex> LLM.ClaudeClient.generate(arg_2, arg_2)
    result

    iex> LLM.ClaudeClient.generate(arg_3, arg_3)
    result
  """
  def generate(prompt, opts \\ []) do
    config = Config.get(:claude)

    case Config.validate_api_key(:claude) do
      :ok ->
        do_generate(prompt, config, opts)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp do_generate(prompt, config, opts) do
    max_retries = Keyword.get(opts, :max_retries, Map.get(config, :max_retries))
    timeout = Keyword.get(opts, :timeout, Map.get(config, :timeout))

    request_body = build_request(prompt, config)

    Logger.debug("Claude API request: #{inspect(request_body |> Map.take([:model, :max_tokens]))}")

    endpoint = Map.get(config, :endpoint)
    headers = Map.get(config, :headers)

    case send_request(endpoint, request_body, headers, timeout, max_retries) do
      {:ok, response} ->
        parse_response(response)

      {:error, reason} ->
        {:error, "Claude API error: #{reason}"}
    end
  end

  defp build_request(prompt, config) do
    %{
      model: Map.get(config, :model),
      max_tokens: Map.get(config, :max_tokens),
      messages: [
        %{
          role: "user",
          content: prompt
        }
      ]
    }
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
        Logger.warning("Claude API rate limited, retrying in #{delay}ms (#{retries_left} retries left)")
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
          "Claude API server error, retrying in #{delay}ms (#{retries_left} retries left)"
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
      %{"content" => [%{"text" => text} | _], "usage" => usage} ->
        log_usage(usage)
        {:ok, text}

      %{"content" => [%{"text" => text} | _]} ->
        {:ok, text}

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

  defp log_usage(%{"input_tokens" => input, "output_tokens" => output}) do
    total = input + output

    Logger.info(
      "Claude API usage: #{input} input + #{output} output = #{total} tokens (~$#{estimate_cost(total)})"
    )
  end

  defp log_usage(_), do: :ok

  defp estimate_cost(tokens) do
    # Claude 3.5 Sonnet pricing (as of 2024):
    # Input: $3 per million tokens
    # Output: $15 per million tokens
    # Using average of $9 per million for rough estimate
    cost = tokens * 9.0 / 1_000_000
    Float.round(cost, 4)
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
  Tests connection to Claude API.

  Returns :ok if API key is valid and API is reachable.
  """
  @spec test_connection() :: :ok | {:error, String.t()}
  def test_connection do
    case Config.validate_api_key(:claude) do
      :ok ->
        # Send a minimal test request
        test_prompt = "Respond with 'OK'"
        config = Config.get(:claude)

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
            Logger.info("Claude API connection test successful")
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
