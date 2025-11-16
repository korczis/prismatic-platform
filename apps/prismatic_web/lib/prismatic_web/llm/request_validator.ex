defmodule PrismaticWeb.LLM.RequestValidator do
  @moduledoc """
  Request validation for LLM API calls.

  Validates message size, count, and options to prevent resource exhaustion
  and ensure API compliance.

  ## Limits

  - Maximum message size: 50KB per message
  - Maximum total messages: 100 messages per request
  - Maximum request size: 500KB total
  - Maximum tokens: 100,000 tokens per request
  - Minimum tokens: 1 token

  ## Usage

      case RequestValidator.validate_request(messages, opts) do
        :ok ->
          # Proceed with API call
          {:ok, response}

        {:error, reason} ->
          # Handle validation error
          {:error, reason}
      end
  """

  require Logger

  # 50KB per message
  @max_message_size 50_000
  @max_total_messages 100
  # 500KB total
  @max_request_size 500_000
  @max_tokens 100_000
  @min_tokens 1

  @type validation_error ::
          :too_many_messages
          | :message_too_large
          | :request_too_large
          | :invalid_max_tokens
          | :invalid_temperature
          | :empty_message
          | :missing_content

  @doc """
  Validates LLM request messages and options.

  ## Examples

      messages = [%{"role" => "user", "content" => "Hello"}]
      opts = [max_tokens: 1000, temperature: 0.7]

      case RequestValidator.validate_request(messages, opts) do
        :ok -> # proceed
        {:error, :too_many_messages} -> # handle error
      end

  ## Returns

  - `:ok` - Request is valid
  - `{:error, validation_error()}` - Request is invalid with reason
  """
  @spec validate_request(list(map()), keyword()) :: :ok | {:error, validation_error()}
  def validate_request(messages, opts \\ []) when is_list(messages) do
    with :ok <- validate_message_count(messages),
         :ok <- validate_message_content(messages),
         :ok <- validate_message_sizes(messages),
         :ok <- validate_total_size(messages) do
      validate_options(opts)
    end
  end

  @doc """
  Validates that the message count is within limits.

  ## Examples

      iex> messages = [%{"role" => "user", "content" => "Hi"}]
      iex> RequestValidator.validate_message_count(messages)
      :ok

      iex> messages = Enum.map(1..101, fn i -> %{"role" => "user", "content" => "\#{i}"} end)
      iex> RequestValidator.validate_message_count(messages)
      {:error, :too_many_messages}
  """
  @spec validate_message_count(list(map())) :: :ok | {:error, :too_many_messages}
  def validate_message_count(messages) do
    count = length(messages)

    if count > 0 and count <= @max_total_messages do
      :ok
    else
      Logger.warning("Message count validation failed",
        count: count,
        max: @max_total_messages
      )

      {:error, :too_many_messages}
    end
  end

  @doc """
  Validates that all messages have required content.

  ## Examples

      iex> messages = [%{"role" => "user", "content" => "Hello"}]
      iex> RequestValidator.validate_message_content(messages)
      :ok

      iex> messages = [%{"role" => "user"}]
      iex> RequestValidator.validate_message_content(messages)
      {:error, :missing_content}
  """
  @spec validate_message_content(list(map())) ::
          :ok | {:error, :missing_content | :empty_message}
  @spec validate_message_content(term()) :: :ok | {:error, term()}
  def validate_message_content(messages) do
    case Enum.find_index(messages, &invalid_content?/1) do
      nil ->
        :ok

      index ->
        msg = Enum.at(messages, index)

        Logger.warning("Message content validation failed",
          message_index: index,
          has_content: Map.has_key?(msg, "content"),
          content_empty: String.trim(msg["content"] || "") == ""
        )

        if Map.has_key?(msg, "content") do
          {:error, :empty_message}
        else
          {:error, :missing_content}
        end
    end
  end

  @doc """
  Validates that individual message sizes are within limits.

  ## Examples

      iex> messages = [%{"role" => "user", "content" => "Hello"}]
      iex> RequestValidator.validate_message_sizes(messages)
      :ok

      iex> large_content = String.duplicate("x", 51_000)
      iex> messages = [%{"role" => "user", "content" => large_content}]
      iex> RequestValidator.validate_message_sizes(messages)
      {:error, :message_too_large}
  """
  @spec validate_message_sizes(list(map())) :: :ok | {:error, :message_too_large}
  def validate_message_sizes(messages) do
    oversized =
      Enum.find_index(messages, fn msg ->
        content = msg["content"] || ""
        byte_size(content) > @max_message_size
      end)

    case oversized do
      nil ->
        :ok

      index ->
        msg = Enum.at(messages, index)
        size = byte_size(msg["content"])

        Logger.warning("Message size validation failed",
          message_index: index,
          size_bytes: size,
          max_bytes: @max_message_size
        )

        {:error, :message_too_large}
    end
  end

  @doc """
  Validates that total request size is within limits.

  ## Examples

      iex> messages = [%{"role" => "user", "content" => "Hello"}]
      iex> RequestValidator.validate_total_size(messages)
      :ok
  """
  @spec validate_total_size(list(map())) :: :ok | {:error, :request_too_large}
  def validate_total_size(messages) do
    total_size =
      messages
      |> Enum.map(fn msg -> byte_size(msg["content"] || "") end)
      |> Enum.sum()

    if total_size <= @max_request_size do
      :ok
    else
      Logger.warning("Total request size validation failed",
        total_bytes: total_size,
        max_bytes: @max_request_size
      )

      {:error, :request_too_large}
    end
  end

  @doc """
  Validates LLM request options.

  ## Examples

      iex> opts = [max_tokens: 1000, temperature: 0.7]
      iex> RequestValidator.validate_options(opts)
      :ok

      iex> opts = [max_tokens: -1]
      iex> RequestValidator.validate_options(opts)
      {:error, :invalid_max_tokens}

      iex> opts = [temperature: 2.5]
      iex> RequestValidator.validate_options(opts)
      {:error, :invalid_temperature}
  """
  @spec validate_options(keyword()) ::
          :ok | {:error, :invalid_max_tokens | :invalid_temperature}
  @spec validate_options(term()) :: :ok | {:error, term()}
  def validate_options(opts) do
    with :ok <- validate_max_tokens(opts) do
      validate_temperature(opts)
    end
  end

  # Private Functions

  @spec validate_max_tokens(keyword()) :: :ok | {:error, :invalid_max_tokens}
  defp validate_max_tokens(opts) do
    max_tokens = Keyword.get(opts, :max_tokens, 1000)

    if is_integer(max_tokens) and max_tokens >= @min_tokens and max_tokens <= @max_tokens do
      :ok
    else
      Logger.warning("Max tokens validation failed",
        max_tokens: max_tokens,
        min: @min_tokens,
        max: @max_tokens
      )

      {:error, :invalid_max_tokens}
    end
  end

  @spec validate_temperature(keyword()) :: :ok | {:error, :invalid_temperature}
  defp validate_temperature(opts) do
    temperature = Keyword.get(opts, :temperature)

    case temperature do
      nil ->
        :ok

      temp when is_float(temp) or is_integer(temp) ->
        if temp >= 0.0 and temp <= 2.0 do
          :ok
        else
          Logger.warning("Temperature validation failed",
            temperature: temp,
            valid_range: "0.0 to 2.0"
          )

          {:error, :invalid_temperature}
        end

      _ ->
        Logger.warning("Temperature validation failed",
          temperature: inspect(temperature),
          expected_type: "float or integer"
        )

        {:error, :invalid_temperature}
    end
  end

  @spec invalid_content?(map()) :: boolean()
  defp invalid_content?(msg) do
    content = msg["content"]

    is_nil(content) or String.trim(content) == ""
  end

  @doc """
  Returns current validation limits.

  ## Examples

      iex> limits = RequestValidator.limits()
      iex> limits.max_message_size
      50000
  """
  @spec limits() :: map()
  def limits do
    %{
      max_message_size: @max_message_size,
      max_total_messages: @max_total_messages,
      max_request_size: @max_request_size,
      max_tokens: @max_tokens,
      min_tokens: @min_tokens
    }
  end
end
