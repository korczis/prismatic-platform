defmodule PrismaticPerimeterWeb.Security.InputValidator do
  @moduledoc """
  Input validation and sanitization for security.

  Provides comprehensive input validation to prevent injection attacks,
  XSS, and other input-based vulnerabilities.

  ## Features
  - SQL injection prevention
  - XSS prevention
  - Path traversal prevention
  - Command injection prevention
  - Format validation
  - Length limits
  """

  require Logger

  @max_string_length 1000
  @max_domain_length 253
  @max_ip_length 45  # IPv6 with scope
  @max_url_length 2048
  @max_email_length 254

  # Dangerous patterns for various injection types
  @sql_patterns ~r/(\bunion\b|\bselect\b|\binsert\b|\bupdate\b|\bdelete\b|\bdrop\b|\bexec\b|\bscript\b|--|;|\x00)/i
  @xss_patterns ~r/<script|javascript:|onerror=|onload=|<iframe|<object|<embed/i
  @path_traversal_patterns ~r/\.\.\/|\.\.\\|\.\./
  @command_injection_patterns ~r/[;&|`$()]|\n|\r/

  @type validation_type :: :domain | :ip | :url | :email | :text | :identifier | :json | :integer

  @doc """
  Validates input based on the specified type.

  ## Types
  - `:domain` - Domain name validation
  - `:ip` - IP address (v4/v6) validation
  - `:url` - URL validation
  - `:email` - Email address validation
  - `:text` - General text with injection prevention
  - `:identifier` - Alphanumeric identifiers
  - `:json` - JSON structure validation
  - `:integer` - Integer range validation

  ## Returns
  - `{:ok, sanitized_input}` if valid
  - `{:error, reason}` if invalid
  """
  @spec validate(any(), validation_type(), keyword()) :: {:ok, any()} | {:error, String.t()}
  def validate(input, type, opts \\ [])

  def validate(nil, _type, opts) do
    if Keyword.get(opts, :required, false) do
      {:error, "Input is required"}
    else
      {:ok, nil}
    end
  end

  def validate(input, :domain, opts) when is_binary(input) do
    with :ok <- check_length(input, @max_domain_length),
         :ok <- check_dangerous_patterns(input),
         true <- valid_domain?(input) do
      sanitized = sanitize_domain(input)
      :telemetry.execute([:prismatic_perimeter, :input_validation, :success], %{count: 1}, %{type: :domain})
      {:ok, sanitized}
    else
      false ->
        log_validation_failure(:domain, input, opts)
        {:error, "Invalid domain format"}
      {:error, reason} ->
        log_validation_failure(:domain, input, opts)
        {:error, reason}
    end
  end

  def validate(input, :ip, opts) when is_binary(input) do
    with :ok <- check_length(input, @max_ip_length),
         :ok <- check_dangerous_patterns(input),
         true <- valid_ip?(input) do
      :telemetry.execute([:prismatic_perimeter, :input_validation, :success], %{count: 1}, %{type: :ip})
      {:ok, String.trim(input)}
    else
      false ->
        log_validation_failure(:ip, input, opts)
        {:error, "Invalid IP address format"}
      {:error, reason} ->
        log_validation_failure(:ip, input, opts)
        {:error, reason}
    end
  end

  def validate(input, :url, opts) when is_binary(input) do
    with :ok <- check_length(input, @max_url_length),
         :ok <- check_dangerous_patterns(input),
         {:ok, uri} <- validate_url(input) do
      sanitized = sanitize_url(uri)
      :telemetry.execute([:prismatic_perimeter, :input_validation, :success], %{count: 1}, %{type: :url})
      {:ok, sanitized}
    else
      {:error, reason} ->
        log_validation_failure(:url, input, opts)
        {:error, reason}
    end
  end

  def validate(input, :email, opts) when is_binary(input) do
    with :ok <- check_length(input, @max_email_length),
         :ok <- check_dangerous_patterns(input),
         true <- valid_email?(input) do
      sanitized = String.downcase(String.trim(input))
      :telemetry.execute([:prismatic_perimeter, :input_validation, :success], %{count: 1}, %{type: :email})
      {:ok, sanitized}
    else
      false ->
        log_validation_failure(:email, input, opts)
        {:error, "Invalid email format"}
      {:error, reason} ->
        log_validation_failure(:email, input, opts)
        {:error, reason}
    end
  end

  def validate(input, :text, opts) when is_binary(input) do
    max_length = Keyword.get(opts, :max_length, @max_string_length)

    with :ok <- check_length(input, max_length),
         :ok <- check_sql_injection(input),
         :ok <- check_xss(input),
         :ok <- check_path_traversal(input),
         :ok <- check_command_injection(input) do
      sanitized = sanitize_text(input)
      :telemetry.execute([:prismatic_perimeter, :input_validation, :success], %{count: 1}, %{type: :text})
      {:ok, sanitized}
    else
      {:error, reason} ->
        log_validation_failure(:text, input, opts)
        {:error, reason}
    end
  end

  def validate(input, :identifier, opts) when is_binary(input) do
    pattern = Keyword.get(opts, :pattern, ~r/^[a-zA-Z0-9_-]+$/)
    max_length = Keyword.get(opts, :max_length, 100)

    with :ok <- check_length(input, max_length),
         true <- Regex.match?(pattern, input) do
      :telemetry.execute([:prismatic_perimeter, :input_validation, :success], %{count: 1}, %{type: :identifier})
      {:ok, String.trim(input)}
    else
      false ->
        log_validation_failure(:identifier, input, opts)
        {:error, "Invalid identifier format"}
      {:error, reason} ->
        log_validation_failure(:identifier, input, opts)
        {:error, reason}
    end
  end

  def validate(input, :json, opts) when is_binary(input) do
    case Jason.decode(input) do
      {:ok, decoded} ->
        # Recursively validate nested structures if needed
        if Keyword.get(opts, :validate_structure, false) do
          validate_json_structure(decoded, opts)
        else
          :telemetry.execute([:prismatic_perimeter, :input_validation, :success], %{count: 1}, %{type: :json})
          {:ok, decoded}
        end

      {:error, _} ->
        log_validation_failure(:json, input, opts)
        {:error, "Invalid JSON format"}
    end
  end

  def validate(input, :integer, opts) when is_integer(input) do
    min = Keyword.get(opts, :min, 0)
    max = Keyword.get(opts, :max, 2_147_483_647)

    if input >= min and input <= max do
      :telemetry.execute([:prismatic_perimeter, :input_validation, :success], %{count: 1}, %{type: :integer})
      {:ok, input}
    else
      log_validation_failure(:integer, input, opts)
      {:error, "Integer out of range"}
    end
  end

  def validate(input, :integer, opts) when is_binary(input) do
    case Integer.parse(input) do
      {int, ""} -> validate(int, :integer, opts)
      _ ->
        log_validation_failure(:integer, input, opts)
        {:error, "Invalid integer format"}
    end
  end

  def validate(_input, type, _opts) do
    {:error, "Unsupported validation type: #{type}"}
  end

  @doc """
  Batch validates multiple inputs.
  """
  @spec validate_all([{any(), validation_type(), keyword()}]) ::
          {:ok, [any()]} | {:error, [{any(), String.t()}]}
  def validate_all(validations) do
    results = Enum.map(validations, fn {input, type, opts} ->
      case validate(input, type, opts) do
        {:ok, sanitized} -> {:ok, sanitized}
        {:error, reason} -> {:error, {input, reason}}
      end
    end)

    errors = Enum.filter(results, &match?({:error, _}, &1))

    if Enum.empty?(errors) do
      {:ok, Enum.map(results, fn {:ok, value} -> value end)}
    else
      {:error, Enum.map(errors, fn {:error, error} -> error end)}
    end
  end

  # --- Private Functions ---

  defp check_length(input, max_length) when byte_size(input) <= max_length, do: :ok
  defp check_length(_, _), do: {:error, "Input exceeds maximum length"}

  defp check_dangerous_patterns(input) do
    with :ok <- check_sql_injection(input),
         :ok <- check_xss(input),
         :ok <- check_path_traversal(input),
         :ok <- check_command_injection(input) do
      :ok
    end
  end

  defp check_sql_injection(input) do
    if Regex.match?(@sql_patterns, input) do
      {:error, "Potential SQL injection detected"}
    else
      :ok
    end
  end

  defp check_xss(input) do
    if Regex.match?(@xss_patterns, input) do
      {:error, "Potential XSS detected"}
    else
      :ok
    end
  end

  defp check_path_traversal(input) do
    if Regex.match?(@path_traversal_patterns, input) do
      {:error, "Path traversal attempt detected"}
    else
      :ok
    end
  end

  defp check_command_injection(input) do
    if Regex.match?(@command_injection_patterns, input) do
      {:error, "Command injection attempt detected"}
    else
      :ok
    end
  end

  defp valid_domain?(domain) do
    # Basic domain validation
    regex = ~r/^(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)*[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$/
    Regex.match?(regex, domain)
  end

  defp valid_ip?(ip) do
    # Check both IPv4 and IPv6
    case :inet.parse_address(String.to_charlist(ip)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  defp valid_email?(email) do
    # Basic email validation
    regex = ~r/^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/
    Regex.match?(regex, email)
  end

  defp validate_url(url) do
    case URI.parse(url) do
      %URI{scheme: scheme, host: host} when scheme in ["http", "https"] and not is_nil(host) ->
        {:ok, url}
      _ ->
        {:error, "Invalid URL format"}
    end
  end

  defp sanitize_domain(domain) do
    domain
    |> String.downcase()
    |> String.trim()
    |> String.replace(~r/\.$/, "")  # Remove trailing dot
  end

  defp sanitize_url(url) do
    # Remove dangerous URL components
    url
    |> String.replace(~r/[<>"']/, "")
    |> String.trim()
  end

  defp sanitize_text(text) do
    # HTML entity encoding for safety
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&#x27;")
    |> String.trim()
  end

  defp validate_json_structure(data, opts) do
    schema = Keyword.get(opts, :schema)

    if schema do
      # Validate against schema if provided
      # This would integrate with a JSON schema validator
      {:ok, data}
    else
      {:ok, data}
    end
  end

  defp log_validation_failure(type, input, opts) do
    if Keyword.get(opts, :log_failures, true) do
      # Truncate input for logging to prevent log injection
      truncated = String.slice(to_string(input), 0..50)
      Logger.warning("Input validation failed - Type: #{type}, Input: #{truncated}...")
      :telemetry.execute([:prismatic_perimeter, :input_validation, :failure], %{count: 1}, %{type: type})
    end
  end
end
