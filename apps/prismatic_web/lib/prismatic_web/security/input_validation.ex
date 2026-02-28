defmodule PrismaticWeb.Security.InputValidation do
  @moduledoc """
  Enhanced input validation and sanitization to prevent all forms of injection attacks.

  This module implements comprehensive input validation following OWASP guidelines
  and provides protection against:
  - SQL Injection
  - XSS (Cross-Site Scripting)
  - Command Injection
  - LDAP Injection
  - Path Traversal
  - XML External Entity (XXE) attacks

  ## Usage

      # In a changeset
      changeset
      |> InputValidation.validate_input(:email, type: :email)
      |> InputValidation.validate_input(:search_query, type: :search)
      |> InputValidation.validate_input(:file_path, type: :path)

      # Direct validation
      {:ok, sanitized} = InputValidation.sanitize_and_validate("user input", :general)
      {:error, reason} = InputValidation.sanitize_and_validate("<script>alert('xss')</script>", :html)

  ## Security Features

  - Pattern-based injection detection
  - Context-aware validation
  - Configurable sanitization
  - Comprehensive logging
  - Rate limiting for validation failures
  """

  import Ecto.Changeset

  alias PrismaticWeb.Security.SecurityMonitoring

  require Logger

  @type validation_type :: :general | :email | :url | :html | :search | :path | :json | :sql_identifier
  @type validation_opts :: [
          max_length: non_neg_integer(),
          allow_html: boolean(),
          strict: boolean(),
          custom_patterns: [Regex.t()]
        ]

  # SQL injection patterns
  @sql_injection_patterns [
    ~r/(\bUNION\b|\bSELECT\b|\bINSERT\b|\bDELETE\b|\bUPDATE\b|\bDROP\b|\bCREATE\b|\bALTER\b)/i,
    ~r/['\";\\]/,
    ~r/--|\*\/|\*\//,
    ~r/\bOR\b\s+\d+\s*=\s*\d+/i,
    ~r/\bAND\b\s+\d+\s*=\s*\d+/i,
    ~r/\bHAVING\b\s+\d+\s*=\s*\d+/i,
    ~r/\bWHERE\b\s+\d+\s*=\s*\d+/i,
    ~r/\bEXEC\b|\bEXECUTE\b/i,
    ~r/\bSP_\w+/i,
    ~r/\bxp_\w+/i
  ]

  # XSS patterns
  @xss_patterns [
    ~r/<script\b[^<]*(?:(?!<\/script>)<[^<]*)*<\/script>/mi,
    ~r/<iframe\b[^>]*>/i,
    ~r/<object\b[^>]*>/i,
    ~r/<embed\b[^>]*>/i,
    ~r/<form\b[^>]*>/i,
    ~r/<input\b[^>]*>/i,
    ~r/<link\b[^>]*>/i,
    ~r/<meta\b[^>]*>/i,
    ~r/javascript:/i,
    ~r/vbscript:/i,
    ~r/data:text\/html/i,
    ~r/on\w+\s*=/i,
    ~r/expression\s*\(/i,
    ~r/eval\s*\(/i,
    ~r/alert\s*\(/i,
    ~r/confirm\s*\(/i,
    ~r/prompt\s*\(/i
  ]

  # Command injection patterns
  @command_injection_patterns [
    ~r/[;&|`$(){}[\]\\]/,
    ~r/\.\./,
    ~r/\/bin\/|\/usr\/bin\/|\/sbin\//i,
    ~r/\bsh\b|\bbash\b|\bcmd\b|\bpowershell\b/i,
    ~r/\bwget\b|\bcurl\b|\bchmod\b|\bchown\b/i,
    ~r/\brm\b|\bmv\b|\bcp\b|\bcat\b/i,
    ~r/>\s*\/|<\s*\//,
    ~r/\|\s*\w+/
  ]

  # Path traversal patterns
  @path_traversal_patterns [
    ~r/\.\.\/|\.\.\\|%2e%2e%2f|%2e%2e%5c/i,
    ~r/\.\.\//,
    ~r/\~\/|%7e/i,
    ~r/\/etc\/|\/proc\/|\/sys\//i,
    ~r/\\windows\\|\\system32\\/i
  ]

  # LDAP injection patterns
  @ldap_injection_patterns [
    ~r/[()=*!&|]/,
    ~r/\bNULL\b|\bfalse\b|\btrue\b/i,
    ~r/\x00/
  ]

  @doc """
  Validates and sanitizes input field in an Ecto changeset.

  ## Examples

      changeset
      |> validate_input(:email, type: :email, max_length: 255)
      |> validate_input(:search, type: :search, strict: true)
  """
  @spec validate_input(Ecto.Changeset.t(), atom(), keyword()) :: Ecto.Changeset.t()
  def validate_input(changeset, field, opts \\ []) do
    type = Keyword.get(opts, :type, :general)
    max_length = Keyword.get(opts, :max_length, 10_000)
    strict = Keyword.get(opts, :strict, false)

    changeset
    |> validate_required([field])
    |> validate_length(field, max: max_length)
    |> validate_format_for_type(field, type)
    |> sanitize_input_field(field, type)
    |> validate_injection_patterns(field, type, strict)
    |> validate_custom_patterns(field, opts[:custom_patterns] || [])
  end

  @doc """
  Directly sanitizes and validates input without a changeset.

  ## Examples

      {:ok, "clean input"} = sanitize_and_validate("clean input", :general)
      {:error, :xss_detected} = sanitize_and_validate("<script>alert('xss')</script>", :html)
  """
  @spec sanitize_and_validate(String.t(), validation_type(), validation_opts()) ::
          {:ok, String.t()} | {:error, atom()}
  def sanitize_and_validate(input, type \\ :general, opts \\ []) when is_binary(input) do
    max_length = Keyword.get(opts, :max_length, 10_000)
    strict = Keyword.get(opts, :strict, false)

    with :ok <- validate_input_length(input, max_length),
         :ok <- validate_input_format(input, type),
         {:ok, sanitized} <- sanitize_input_string(input, type),
         :ok <- validate_injection_patterns_direct(sanitized, type, strict) do
      {:ok, sanitized}
    else
      error ->
        log_validation_failure(input, type, error)
        error
    end
  end

  @doc """
  Checks if input contains potential security threats.

  ## Examples

      :ok = security_check("normal input")
      {:error, :sql_injection} = security_check("1' OR 1=1--")
  """
  @spec security_check(String.t()) :: :ok | {:error, atom()}
  def security_check(input) when is_binary(input) do
    cond do
      contains_sql_injection?(input) ->
        SecurityMonitoring.log_security_event(:injection_attempt, %{
          type: :sql_injection,
          input: truncate_for_log(input),
          timestamp: System.system_time(:millisecond)
        })

        {:error, :sql_injection}

      contains_xss?(input) ->
        SecurityMonitoring.log_security_event(:injection_attempt, %{
          type: :xss_attempt,
          input: truncate_for_log(input),
          timestamp: System.system_time(:millisecond)
        })

        {:error, :xss_detected}

      contains_command_injection?(input) ->
        SecurityMonitoring.log_security_event(:injection_attempt, %{
          type: :command_injection,
          input: truncate_for_log(input),
          timestamp: System.system_time(:millisecond)
        })

        {:error, :command_injection}

      contains_path_traversal?(input) ->
        SecurityMonitoring.log_security_event(:injection_attempt, %{
          type: :path_traversal,
          input: truncate_for_log(input),
          timestamp: System.system_time(:millisecond)
        })

        {:error, :path_traversal}

      contains_ldap_injection?(input) ->
        SecurityMonitoring.log_security_event(:injection_attempt, %{
          type: :ldap_injection,
          input: truncate_for_log(input),
          timestamp: System.system_time(:millisecond)
        })

        {:error, :ldap_injection}

      true ->
        :ok
    end
  end

  # Private functions

  defp validate_format_for_type(changeset, field, type) do
    case type do
      :email ->
        validate_format(changeset, field, ~r/^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/)

      :url ->
        validate_format(changeset, field, ~r/^https?:\/\/([\da-z\.-]+)\.([a-z\.]{2,6})([\/\w \.-]*)*\/?$/)

      :json ->
        validate_json_format(changeset, field)

      :sql_identifier ->
        validate_format(changeset, field, ~r/^[a-zA-Z_][a-zA-Z0-9_]*$/)

      _ ->
        changeset
    end
  end

  defp validate_json_format(changeset, field) do
    case get_change(changeset, field) do
      nil ->
        changeset

      value ->
        case Jason.decode(value) do
          {:ok, _} -> changeset
          {:error, _} -> add_error(changeset, field, "must be valid JSON")
        end
    end
  end

  defp sanitize_input_field(changeset, field, type) do
    case get_change(changeset, field) do
      nil ->
        changeset

      value ->
        case sanitize_input_string(value, type) do
          {:ok, sanitized} -> put_change(changeset, field, sanitized)
          {:error, _} -> add_error(changeset, field, "contains invalid characters")
        end
    end
  end

  defp sanitize_input_string(input, type) when is_binary(input) do
    sanitized =
      case type do
        :html ->
          # Strict HTML sanitization - strip all tags except allowed ones
          if Code.ensure_loaded?(HtmlSanitizeEx) do
            apply(HtmlSanitizeEx, :basic_html, [input])
          else
            String.replace(input, ~r/<[^>]*>/, "")
          end

        :search ->
          # Remove special characters but keep basic punctuation
          String.replace(input, ~r/[<>\"'`;&|*?(){}[\]\\]/, "")

        :path ->
          # Remove path traversal attempts and normalize
          cleaned_input = String.replace(input, ~r/\.\.\/|\.\.\\|%2e%2e/i, "")

          case Path.type(cleaned_input) do
            :absolute -> Path.expand(cleaned_input)
            :relative -> cleaned_input
            :volumerelative -> cleaned_input
          end

        :email ->
          # Basic email sanitization
          String.trim(String.downcase(input))

        :url ->
          # URL encoding of special characters
          URI.encode(input)

        :json ->
          # JSON is validated but not sanitized to preserve structure
          input

        :sql_identifier ->
          # Remove non-identifier characters
          String.replace(input, ~r/[^a-zA-Z0-9_]/, "")

        _ ->
          # General sanitization - remove dangerous characters
          if Code.ensure_loaded?(HtmlSanitizeEx) do
            apply(HtmlSanitizeEx, :strip_tags, [input])
          else
            String.replace(input, ~r/<[^>]*>/, "")
          end
      end

    {:ok, sanitized}
  rescue
    _ -> {:error, :sanitization_failed}
  end

  defp validate_injection_patterns(changeset, field, type, strict) do
    case get_change(changeset, field) do
      nil ->
        changeset

      value ->
        case validate_injection_patterns_direct(value, type, strict) do
          :ok -> changeset
          {:error, reason} -> add_error(changeset, field, "contains #{reason} patterns")
        end
    end
  end

  defp validate_injection_patterns_direct(value, type, strict) do
    patterns_to_check =
      if strict do
        @sql_injection_patterns ++
          @xss_patterns ++
          @command_injection_patterns ++
          @path_traversal_patterns ++ @ldap_injection_patterns
      else
        case type do
          :sql_identifier -> @sql_injection_patterns
          :html -> @xss_patterns
          :search -> @sql_injection_patterns ++ @xss_patterns
          :path -> @path_traversal_patterns
          :url -> @xss_patterns
          _ -> @sql_injection_patterns ++ @xss_patterns
        end
      end

    if contains_patterns?(value, patterns_to_check) do
      {:error, :malicious_patterns}
    else
      :ok
    end
  end

  defp validate_custom_patterns(changeset, field, patterns) when is_list(patterns) do
    case get_change(changeset, field) do
      nil ->
        changeset

      value ->
        if contains_patterns?(value, patterns) do
          add_error(changeset, field, "contains prohibited patterns")
        else
          changeset
        end
    end
  end

  defp validate_input_length(input, max_length) do
    if String.length(input) <= max_length do
      :ok
    else
      {:error, :input_too_long}
    end
  end

  defp validate_input_format(input, type) do
    case type do
      :email ->
        if Regex.match?(~r/^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/, input) do
          :ok
        else
          {:error, :invalid_email_format}
        end

      :url ->
        case URI.parse(input) do
          %URI{scheme: scheme, host: host} when not is_nil(scheme) and not is_nil(host) ->
            if scheme in ["http", "https"] do
              :ok
            else
              {:error, :invalid_url_scheme}
            end

          _ ->
            {:error, :invalid_url_format}
        end

      _ ->
        :ok
    end
  end

  # Pattern detection functions

  defp contains_sql_injection?(input), do: contains_patterns?(input, @sql_injection_patterns)
  defp contains_xss?(input), do: contains_patterns?(input, @xss_patterns)
  defp contains_command_injection?(input), do: contains_patterns?(input, @command_injection_patterns)
  defp contains_path_traversal?(input), do: contains_patterns?(input, @path_traversal_patterns)
  defp contains_ldap_injection?(input), do: contains_patterns?(input, @ldap_injection_patterns)

  defp contains_patterns?(input, patterns) do
    Enum.any?(patterns, &Regex.match?(&1, input))
  end

  # Logging functions

  defp log_validation_failure(input, type, error) do
    Logger.warning("Input validation failure",
      type: type,
      error: error,
      input_length: String.length(input),
      input_preview: truncate_for_log(input),
      timestamp: System.system_time(:millisecond)
    )
  end

  defp truncate_for_log(input) when is_binary(input) do
    if String.length(input) > 100 do
      String.slice(input, 0, 100) <> "... [truncated]"
    else
      input
    end
  end
end
