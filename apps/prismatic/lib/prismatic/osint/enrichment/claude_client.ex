defmodule Prismatic.OSINT.Enrichment.ClaudeClient do
  @moduledoc """
  HTTP client wrapper for Anthropic Claude API.

  Handles authentication, rate limiting, retries, and response parsing.
  """

  require Logger

  @api_base_url "https://api.anthropic.com/v1"
  @default_model "claude-sonnet-4-20250514"
  @default_max_tokens 8000
  @default_temperature 0.5
  @max_retries 3

  @type api_opts :: [
          model: String.t(),
          max_tokens: pos_integer(),
          temperature: float(),
          system: String.t() | nil,
          timeout: pos_integer()
        ]

  @type api_response :: %{
          content: String.t(),
          model: String.t(),
          usage: %{
            input_tokens: pos_integer(),
            output_tokens: pos_integer()
          }
        }

  @doc """
  Sends a chat completion request to Claude API.

  ## Parameters

    * `prompt` - User message/prompt
    * `opts` - Options (model, max_tokens, temperature, etc.)

  ## Examples

      iex> ClaudeClient.chat("Explain OSINT", model: "claude-sonnet-4-20250514")
      {:ok, %{content: "OSINT stands for...", usage: %{...}}}
  """
  @spec chat(String.t(), keyword()) :: {:ok, api_response()} | {:error, term()}
  def chat(prompt, opts \\ []) do
    api_key = get_api_key()

    request_body = %{
      model: Keyword.get(opts, :model, @default_model),
      max_tokens: Keyword.get(opts, :max_tokens, @default_max_tokens),
      temperature: Keyword.get(opts, :temperature, @default_temperature),
      messages: [
        %{
          role: "user",
          content: prompt
        }
      ]
    }

    request_body =
      case Keyword.get(opts, :system) do
        nil -> request_body
        system -> Map.put(request_body, :system, system)
      end

    headers = [
      {"content-type", "application/json"},
      {"x-api-key", api_key},
      {"anthropic-version", "2023-06-01"}
    ]

    timeout = Keyword.get(opts, :timeout, 120_000)

    url = "#{@api_base_url}/messages"

    case make_request_with_retry(url, headers, request_body, timeout) do
      {:ok, response} ->
        parse_response(response)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Parses JSON response from Claude API.
  """
  @spec parse_json_response(String.t()) :: {:ok, map()} | {:error, term()}
  def parse_json_response(content) do
    # Extract JSON from markdown code blocks if present
    json_content =
      case Regex.run(~r/```(?:json)?\s*\n(.*?)\n```/s, content) do
        [_, json] -> String.trim(json)
        nil -> content
      end

    case Jason.decode(json_content) do
      {:ok, data} -> {:ok, data}
      {:error, reason} -> {:error, {:json_parse_error, reason}}
    end
  end

  # Private Functions

  defp get_api_key do
    case System.get_env("ANTHROPIC_API_KEY") do
      nil ->
        raise "ANTHROPIC_API_KEY environment variable not set"

      key ->
        key
    end
  end

  defp make_request_with_retry(url, headers, body, timeout, attempt \\ 1) do
    case HTTPoison.post(url, Jason.encode!(body), headers, recv_timeout: timeout) do
      {:ok, %HTTPoison.Response{status_code: 200, body: response_body}} ->
        {:ok, Jason.decode!(response_body)}

      {:ok, %HTTPoison.Response{status_code: 429} = response} ->
        if attempt < @max_retries do
          wait_time = calculate_backoff(attempt)
          Logger.warning("Rate limited, retrying in #{wait_time}ms (attempt #{attempt})")
          # Non-blocking retry with Process.send_after
          ref = make_ref()
          Process.send_after(self(), {:retry_complete, ref}, wait_time)

          receive do
            {:retry_complete, ^ref} ->
              make_request_with_retry(url, headers, body, timeout, attempt + 1)
          end
        else
          {:error, {:rate_limited, response}}
        end

      {:ok, %HTTPoison.Response{status_code: status_code} = response} when status_code >= 500 ->
        if attempt < @max_retries do
          wait_time = calculate_backoff(attempt)

          Logger.warning(
            "Server error #{status_code}, retrying in #{wait_time}ms (attempt #{attempt})"
          )

          # Non-blocking retry with Process.send_after
          ref = make_ref()
          Process.send_after(self(), {:retry_complete, ref}, wait_time)

          receive do
            {:retry_complete, ^ref} ->
              make_request_with_retry(url, headers, body, timeout, attempt + 1)
          end
        else
          {:error, {:server_error, response}}
        end

      {:ok, %HTTPoison.Response{status_code: status_code, body: error_body}} ->
        {:error, {:api_error, status_code, error_body}}

      {:error, %HTTPoison.Error{reason: reason}} ->
        if attempt < @max_retries do
          wait_time = calculate_backoff(attempt)
          Logger.warning("HTTP error: #{inspect(reason)}, retrying in #{wait_time}ms")
          # Non-blocking retry with Process.send_after
          ref = make_ref()
          Process.send_after(self(), {:retry_complete, ref}, wait_time)

          receive do
            {:retry_complete, ^ref} ->
              make_request_with_retry(url, headers, body, timeout, attempt + 1)
          end
        else
          {:error, {:http_error, reason}}
        end
    end
  end

  defp calculate_backoff(attempt) do
    # Exponential backoff: 2^attempt * 1000ms
    (:math.pow(2, attempt) * 1000) |> round()
  end

  defp parse_response(response) do
    content =
      response
      |> Map.get("content", [])
      |> Enum.find(&(Map.get(&1, "type") == "text"))
      |> Map.get("text", "")

    usage = %{
      input_tokens: get_in(response, ["usage", "input_tokens"]) || 0,
      output_tokens: get_in(response, ["usage", "output_tokens"]) || 0
    }

    {:ok,
     %{
       content: content,
       model: Map.get(response, "model", "unknown"),
       usage: usage
     }}
  end
end
