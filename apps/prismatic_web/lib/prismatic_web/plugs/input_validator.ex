defmodule PrismaticWeb.Plugs.InputValidator do
  @moduledoc """
  Comprehensive input validation and sanitization plug for security.

  Prevents XSS, SQL injection, and other malicious input attacks by:
  - Validating and sanitizing query parameters
  - Validating path parameters
  - Sanitizing input to prevent XSS attacks
  - Enforcing input length limits
  - Validating data types and formats
  """

  @behaviour Plug

  import Phoenix.Controller, only: [json: 2]
  import Plug.Conn

  require Logger

  # Maximum lengths for various input types
  @max_query_length 500
  @max_param_length 100
  @max_search_length 200

  # Valid values for specific parameters
  @valid_capabilities [
    "ops",
    "analytics",
    "osint",
    "llm",
    "monitoring",
    "coordination",
    "intelligence",
    "lean",
    "smalltalk"
  ]
  @valid_statuses ["active", "maintenance", "deprecated", "disabled", "all"]
  @valid_classifications ["public", "internal", "confidential", "secret", "top_secret", "all"]
  @valid_health_statuses ["healthy", "degraded", "unhealthy", "unknown", "all"]
  @valid_featured_values ["true", "false"]

  @impl true
  def init(opts), do: opts

  @spec call(term(), term()) :: term()
  @impl true
  def call(conn, _opts) do
    conn
    |> validate_query_params()
    |> validate_path_params()
    |> sanitize_inputs()
  rescue
    error ->
      Logger.error(
        "Input validation error: #{if is_exception(error), do: Exception.message(error), else: "validation_failed"}"
      )

      conn
      |> put_status(:bad_request)
      |> json(%{error: "Invalid input parameters", message: "Request contains malformed or dangerous content"})
      |> halt()
  end

  defp validate_query_params(conn) do
    query_params = conn.query_params

    # Validate individual query parameters
    Enum.each(query_params, fn {key, value} ->
      validate_query_param(key, value)
    end)

    conn
  end

  defp validate_query_param("capability", value) do
    if value not in @valid_capabilities do
      raise ArgumentError, "Invalid capability: #{value}. Must be one of: #{Enum.join(@valid_capabilities, ", ")}"
    end
  end

  defp validate_query_param("status", value) do
    if value not in @valid_statuses do
      raise ArgumentError, "Invalid status: #{value}. Must be one of: #{Enum.join(@valid_statuses, ", ")}"
    end
  end

  defp validate_query_param("classification", value) do
    if value not in @valid_classifications do
      raise ArgumentError,
            "Invalid classification: #{value}. Must be one of: #{Enum.join(@valid_classifications, ", ")}"
    end
  end

  defp validate_query_param("health", value) do
    if value not in @valid_health_statuses do
      raise ArgumentError, "Invalid health status: #{value}. Must be one of: #{Enum.join(@valid_health_statuses, ", ")}"
    end
  end

  defp validate_query_param("featured", value) do
    if value not in @valid_featured_values do
      raise ArgumentError, "Invalid featured value: #{value}. Must be 'true' or 'false'"
    end
  end

  defp validate_query_param("q", value) do
    # Search query validation
    if String.length(value) > @max_search_length do
      raise ArgumentError, "Search query too long. Maximum #{@max_search_length} characters allowed"
    end

    if contains_malicious_content?(value) do
      raise ArgumentError, "Search query contains potentially malicious content"
    end
  end

  defp validate_query_param("page", value) do
    case Integer.parse(value) do
      {num, ""} when num > 0 and num <= 1000 -> :ok
      _ -> raise ArgumentError, "Invalid page number: #{value}. Must be a positive integer between 1 and 1000"
    end
  end

  defp validate_query_param("limit", value) do
    case Integer.parse(value) do
      {num, ""} when num > 0 and num <= 100 -> :ok
      _ -> raise ArgumentError, "Invalid limit: #{value}. Must be a positive integer between 1 and 100"
    end
  end

  defp validate_query_param("sort_by", value) do
    valid_sort_fields = ["name", "created_at", "updated_at", "usage_count", "rating"]

    if value not in valid_sort_fields do
      raise ArgumentError, "Invalid sort field: #{value}. Must be one of: #{Enum.join(valid_sort_fields, ", ")}"
    end
  end

  defp validate_query_param("sort_order", value) do
    if value not in ["asc", "desc"] do
      raise ArgumentError, "Invalid sort order: #{value}. Must be 'asc' or 'desc'"
    end
  end

  # Generic parameter validation for other parameters
  defp validate_query_param(key, value) when is_binary(value) do
    # Check length limits
    if String.length(value) > @max_query_length do
      raise ArgumentError, "Parameter '#{key}' too long. Maximum #{@max_query_length} characters allowed"
    end

    # Check for malicious content
    if contains_malicious_content?(value) do
      raise ArgumentError, "Parameter '#{key}' contains potentially malicious content"
    end
  end

  defp validate_query_param(_key, _value), do: :ok

  defp validate_path_params(conn) do
    path_params = conn.path_params

    Enum.each(path_params, fn {key, value} ->
      validate_path_param(key, value)
    end)

    conn
  end

  defp validate_path_param("id", value) do
    # UUID, integer, or slug ID validation
    # Slugs allow alphanumeric characters and hyphens (e.g., "person-jan-novak-233474")
    cond do
      Regex.match?(~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i, value) ->
        :ok

      Regex.match?(~r/^\d+$/, value) ->
        :ok

      Regex.match?(~r/^[a-zA-Z0-9][a-zA-Z0-9_-]*$/, value) and
          String.length(value) <= @max_param_length ->
        :ok

      true ->
        raise ArgumentError,
              "Invalid ID format: #{value}. Must be a UUID, integer, or alphanumeric slug"
    end
  end

  defp validate_path_param("slug", value) do
    # Slug validation: alphanumeric, hyphens, underscores only
    if not Regex.match?(~r/^[a-zA-Z0-9_-]+$/, value) or String.length(value) > @max_param_length do
      raise ArgumentError,
            "Invalid slug: #{value}. Must contain only alphanumeric characters, hyphens, and underscores, and be under #{@max_param_length} characters"
    end
  end

  defp validate_path_param("tab", value) do
    # Tab names should be alphanumeric with underscores only
    if not Regex.match?(~r/^[a-zA-Z0-9_]+$/, value) or String.length(value) > 50 do
      raise ArgumentError, "Invalid tab name: #{value}"
    end
  end

  # Generic path parameter validation
  defp validate_path_param(_key, value) when is_binary(value) do
    if String.length(value) > @max_param_length do
      raise ArgumentError, "Path parameter too long. Maximum #{@max_param_length} characters allowed"
    end

    if contains_malicious_content?(value) do
      raise ArgumentError, "Path parameter contains potentially malicious content"
    end
  end

  defp validate_path_param(_key, _value), do: :ok

  defp sanitize_inputs(conn) do
    # Sanitize query params (HTML-escape for display safety)
    sanitized_query_params =
      Map.new(conn.query_params, fn {key, value} -> {key, sanitize_string(value)} end)

    # Path params only get null byte removal and trimming.
    # Do NOT html_escape path params - they are internal routing values,
    # not user-visible content. Phoenix/LiveView handles output escaping.
    sanitized_path_params =
      Map.new(conn.path_params, fn {key, value} -> {key, sanitize_path_param(value)} end)

    %{conn | query_params: sanitized_query_params, path_params: sanitized_path_params}
  end

  defp sanitize_string(value) when is_binary(value) do
    value
    |> String.trim()
    |> html_escape()
    |> remove_null_bytes()
    |> normalize_unicode()
  end

  defp sanitize_string(value), do: value

  defp sanitize_path_param(value) when is_binary(value) do
    value
    |> String.trim()
    |> remove_null_bytes()
  end

  defp sanitize_path_param(value), do: value

  defp html_escape(string) do
    string
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&#x27;")
    |> String.replace("/", "&#x2F;")
  end

  defp remove_null_bytes(string) do
    String.replace(string, ~r/\0/, "")
  end

  defp normalize_unicode(string) do
    # Normalize unicode to prevent bypass attacks
    case String.normalize(string, :nfc) do
      {:ok, normalized} -> normalized
      {:error, _} -> string
    end
  rescue
    _ -> string
  end

  defp contains_malicious_content?(value) when is_binary(value) do
    malicious_patterns = [
      # SQL injection: require SQL keyword + operator pattern (not bare keywords)
      ~r/(\b(SELECT|INSERT|UPDATE|DELETE|DROP|ALTER)\b\s+(INTO|FROM|TABLE|DATABASE|ALL)\b)/i,
      ~r/\bUNION\s+(ALL\s+)?SELECT\b/i,
      ~r/\bEXEC(\s+|\()/i,
      ~r/;\s*(DROP|DELETE|UPDATE|INSERT|ALTER)\b/i,
      # XSS patterns
      ~r/<script[\s\S]*?>[\s\S]*?<\/script>/i,
      ~r/javascript:/i,
      ~r/on(load|error|click|mouseover|focus|blur)\s*=/i,
      # Path traversal patterns
      ~r/\.\.\//,
      ~r/\.\.\\/,
      # Command injection: backticks and $() subshells (not bare semicolons/parens)
      ~r/`[^`]+`/,
      ~r/\$\([^)]+\)/,
      ~r/\|\s*\w+/,
      # Template injection patterns
      ~r/\{\{.*\}\}/,
      ~r/\{%.*%\}/
    ]

    Enum.any?(malicious_patterns, &Regex.match?(&1, value))
  end

  defp contains_malicious_content?(_value), do: false
end
