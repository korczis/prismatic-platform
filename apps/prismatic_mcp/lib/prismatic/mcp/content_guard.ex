defmodule Prismatic.MCP.ContentGuard do
  @moduledoc """
  Content validation and security module for MCP Foundation file operations.

  Provides multi-layer content security for file write operations:
  1. Content type validation and sanitization
  2. Malicious content detection (scripts, binaries, etc.)
  3. Size limits and encoding validation
  4. File type specific validation rules

  ## Security Features

  - Binary content detection and blocking
  - Script injection prevention
  - File size limits enforcement
  - Encoding validation and sanitization
  - File type specific content rules
  - Sensitive data pattern detection

  ## Configuration

      config :prismatic_mcp, :content_guard,
        max_file_size: 10_485_760,  # 10MB
        allowed_encodings: [:utf8, :latin1],
        blocked_extensions: [".exe", ".bat", ".sh", ".ps1"],
        sensitive_patterns: [
          ~r/password\s*=\s*["\']?[\w]+["\']?/i,
          ~r/secret\s*=\s*["\']?[\w]+["\']?/i,
          ~r/api[_-]?key\s*=\s*["\']?[\w-]+["\']?/i
        ]

  ## Examples

      iex> ContentGuard.validate_content("defmodule MyApp do", "lib/my_app.ex")
      {:ok, "defmodule MyApp do"}

      iex> ContentGuard.validate_content(<<0, 1, 2, 3>>, "lib/app.ex")
      {:error, "Binary content detected in text file"}

      iex> ContentGuard.validate_content("password = secret123", "config.ex")
      {:error, "Sensitive content pattern detected"}

  """

  require Logger

  @type content_validation_result :: {:ok, String.t()} | {:error, String.t()}

  # Default security configuration
  @default_config %{
    # 10MB
    max_file_size: 10_485_760,
    # 10k chars per line
    max_line_length: 10_000,
    allowed_encodings: [:utf8, :latin1, :utf16, :utf32],
    blocked_extensions: [".exe", ".bat", ".com", ".scr", ".pif", ".dll", ".so"],
    blocked_mime_types: [
      "application/x-executable",
      "application/x-dosexec",
      "application/x-msdos-program"
    ],
    sensitive_patterns: [
      ~r/password\s*[=:]\s*["\']?[\w@#$%^&*]+["\']?/i,
      ~r/secret\s*[=:]\s*["\']?[\w@#$%^&*]+["\']?/i,
      ~r/api[_-]?key\s*[=:]\s*["\']?[\w\-]+["\']?/i,
      ~r/auth[_-]?token\s*[=:]\s*["\']?[\w\-\.]+["\']?/i,
      ~r/private[_-]?key\s*[=:]/i,
      ~r/-----BEGIN\s+(?:RSA\s+)?PRIVATE\s+KEY-----/,
      ~r/ssh-rsa\s+[\w+\/=]+/,
      # Potential API keys/tokens
      ~r/\b[A-Za-z0-9]{40}\b/,
      # Potential longer keys
      ~r/\b[A-Za-z0-9]{64}\b/
    ],
    script_patterns: [
      ~r/<script\b[^<]*(?:(?!<\/script>)<[^<]*)*<\/script>/mi,
      ~r/javascript:/i,
      ~r/vbscript:/i,
      # HTML event handlers
      ~r/on\w+\s*=\s*["\'][^"\']*["\']?/i,
      ~r/eval\s*\(/i,
      ~r/exec\s*\(/i,
      ~r/system\s*\(/i
    ],
    file_type_rules: %{
      # Elixir files should not contain certain patterns
      ".ex" => %{
        required_patterns: [~r/defmodule\s+\w+/],
        blocked_patterns: [~r/System\.cmd\s*\(\s*["'](?:rm|del|format)/i]
      },
      ".exs" => %{
        blocked_patterns: [~r/File\.rm_rf!\s*\(\s*["']\//]
      },
      # Markdown files
      ".md" => %{
        blocked_patterns: [~r/<script/i, ~r/javascript:/i]
      },
      # Config files should not contain secrets in plaintext
      ".config" => %{
        blocked_patterns: [
          ~r/password\s*[=:]\s*["\']?[\w@#$%^&*]{8,}["\']?/i
        ]
      }
    }
  }

  @doc """
  Validates content for security and safety before file write operations.

  Performs comprehensive validation including:
  - Size limits
  - Binary content detection
  - Script injection patterns
  - Sensitive data patterns
  - File type specific rules

  ## Examples

      iex> ContentGuard.validate_content("defmodule MyApp do", "lib/my_app.ex")
      {:ok, "defmodule MyApp do"}

      iex> ContentGuard.validate_content(binary_data, "lib/app.ex")
      {:error, "Binary content detected in text file"}

  """
  @spec validate_content(String.t(), String.t()) :: content_validation_result()
  def validate_content(content, file_path) when is_binary(content) and is_binary(file_path) do
    config = get_config()

    with :ok <- validate_size(content, config),
         :ok <- validate_encoding(content, config),
         :ok <- validate_binary_content(content, file_path, config),
         :ok <- validate_script_injection(content, config),
         :ok <- validate_sensitive_patterns(content, config),
         :ok <- validate_file_type_rules(content, file_path, config) do
      {:ok, content}
    end
  end

  @doc """
  Sanitizes content by removing or escaping potentially dangerous elements.

  This is a non-destructive operation that attempts to clean content
  while preserving legitimate functionality.

  ## Examples

      iex> ContentGuard.sanitize_content("<script>alert('xss')</script>Hello", "file.md")
      {:ok, "Hello"}

  """
  @spec sanitize_content(String.t(), String.t()) :: content_validation_result()
  def sanitize_content(content, file_path) when is_binary(content) and is_binary(file_path) do
    config = get_config()
    ext = Path.extname(file_path)

    sanitized =
      content
      |> sanitize_script_tags(config)
      |> sanitize_event_handlers()
      |> sanitize_javascript_urls()
      |> maybe_sanitize_by_extension(ext, config)

    case validate_content(sanitized, file_path) do
      {:ok, _} -> {:ok, sanitized}
      {:error, reason} -> {:error, "Content sanitization failed: #{reason}"}
    end
  end

  @doc """
  Checks if content contains potentially sensitive information.

  Returns a list of detected sensitive patterns for review.

  ## Examples

      iex> ContentGuard.check_sensitive_content("password = secret123")
      {:sensitive, ["password pattern detected"]}

      iex> ContentGuard.check_sensitive_content("regular content")
      {:clean, []}

  """
  @spec check_sensitive_content(String.t()) :: {:clean | :sensitive, [String.t()]}
  def check_sensitive_content(content) when is_binary(content) do
    config = get_config()

    findings =
      Enum.reduce(config.sensitive_patterns, [], fn pattern, acc ->
        if String.match?(content, pattern) do
          description = describe_pattern(pattern)
          [description | acc]
        else
          acc
        end
      end)

    case findings do
      [] -> {:clean, []}
      _ -> {:sensitive, Enum.reverse(findings)}
    end
  end

  @doc """
  Gets content validation statistics for monitoring.

  ## Examples

      iex> ContentGuard.validation_stats()
      %{
        max_file_size: 10485760,
        blocked_extensions: [".exe", ".bat"],
        sensitive_patterns_count: 8
      }

  """
  @spec validation_stats() :: map()
  def validation_stats do
    config = get_config()

    %{
      max_file_size: config.max_file_size,
      max_line_length: config.max_line_length,
      blocked_extensions: config.blocked_extensions,
      sensitive_patterns_count: length(config.sensitive_patterns),
      script_patterns_count: length(config.script_patterns),
      file_type_rules: Map.keys(config.file_type_rules)
    }
  end

  # ===========================================================================
  # Private validation functions
  # ===========================================================================

  defp get_config do
    app_config = Application.get_env(:prismatic_mcp, :content_guard, %{})
    Map.merge(@default_config, app_config)
  end

  defp validate_size(content, config) do
    size = byte_size(content)

    cond do
      size > config.max_file_size ->
        {:error, "Content too large: #{size} bytes (max: #{config.max_file_size})"}

      String.length(content) > 0 and has_long_lines?(content, config.max_line_length) ->
        {:error, "Content has lines longer than #{config.max_line_length} characters"}

      true ->
        :ok
    end
  end

  defp validate_encoding(content, config) do
    # Check if content is valid UTF-8 (most common case)
    case String.valid?(content) do
      true ->
        :ok

      false ->
        # Try to detect encoding and validate against allowed list
        case detect_encoding(content) do
          {:ok, encoding} ->
            if encoding in config.allowed_encodings do
              :ok
            else
              {:error, "Encoding #{encoding} not allowed"}
            end

          {:error, reason} ->
            {:error, "Invalid encoding: #{reason}"}
        end
    end
  end

  defp validate_binary_content(content, file_path, _config) do
    ext = String.downcase(Path.extname(file_path))

    is_text_file =
      ext in [".ex", ".exs", ".md", ".txt", ".json", ".yaml", ".yml", ".toml", ".config"]

    if is_text_file and has_binary_content?(content) do
      {:error, "Binary content detected in text file: #{file_path}"}
    else
      :ok
    end
  end

  defp validate_script_injection(content, config) do
    case Enum.find(config.script_patterns, &String.match?(content, &1)) do
      nil -> :ok
      _pattern -> {:error, "Potentially malicious script pattern detected"}
    end
  end

  defp validate_sensitive_patterns(content, config) do
    case Enum.find(config.sensitive_patterns, &String.match?(content, &1)) do
      nil -> :ok
      pattern -> {:error, "Sensitive content pattern detected: #{describe_pattern(pattern)}"}
    end
  end

  defp validate_file_type_rules(content, file_path, config) do
    ext = String.downcase(Path.extname(file_path))

    case Map.get(config.file_type_rules, ext) do
      nil ->
        :ok

      rules ->
        with :ok <- validate_required_patterns(content, rules),
             :ok <- validate_blocked_patterns(content, rules) do
          :ok
        end
    end
  end

  defp validate_required_patterns(content, rules) do
    case Map.get(rules, :required_patterns) do
      nil ->
        :ok

      patterns ->
        if Enum.all?(patterns, &String.match?(content, &1)) do
          :ok
        else
          {:error, "Content missing required patterns for file type"}
        end
    end
  end

  defp validate_blocked_patterns(content, rules) do
    case Map.get(rules, :blocked_patterns) do
      nil ->
        :ok

      patterns ->
        case Enum.find(patterns, &String.match?(content, &1)) do
          nil -> :ok
          _pattern -> {:error, "Content contains blocked pattern for file type"}
        end
    end
  end

  # ===========================================================================
  # Private helper functions
  # ===========================================================================

  defp has_long_lines?(content, max_length) do
    content
    |> String.split("\n")
    |> Enum.any?(&(String.length(&1) > max_length))
  end

  defp detect_encoding(content) do
    # Simple encoding detection - in production might use more sophisticated detection
    cond do
      String.valid?(content) -> {:ok, :utf8}
      :unicode.characters_to_binary(content, :latin1, :utf8) |> is_binary() -> {:ok, :latin1}
      true -> {:error, "Unknown encoding"}
    end
  end

  defp has_binary_content?(content) do
    # Check for null bytes or high ratio of non-printable characters
    String.contains?(content, <<0>>) or high_binary_ratio?(content)
  end

  defp high_binary_ratio?(content) do
    total_chars = String.length(content)
    if total_chars < 10, do: false, else: check_binary_ratio(content, total_chars)
  end

  defp check_binary_ratio(content, total_chars) do
    printable_chars =
      content
      |> String.to_charlist()
      |> Enum.count(fn char ->
        # Printable ASCII range + common UTF-8
        (char >= 32 and char <= 126) or char in [9, 10, 13] or char > 127
      end)

    binary_ratio = (total_chars - printable_chars) / total_chars
    # More than 30% binary content
    binary_ratio > 0.3
  end

  defp sanitize_script_tags(content, config) do
    Enum.reduce(config.script_patterns, content, fn pattern, acc ->
      String.replace(acc, pattern, "")
    end)
  end

  defp sanitize_event_handlers(content) do
    # Remove HTML event handlers like onclick, onload, etc.
    String.replace(content, ~r/\son\w+\s*=\s*["\'][^"\']*["\']?/i, "")
  end

  defp sanitize_javascript_urls(content) do
    content
    |> String.replace(~r/javascript:[^"'\s]*/i, "")
    |> String.replace(~r/vbscript:[^"'\s]*/i, "")
  end

  defp maybe_sanitize_by_extension(content, ".md", _config) do
    # Additional Markdown-specific sanitization
    content
    |> String.replace(~r/<script\b[^<]*(?:(?!<\/script>)<[^<]*)*<\/script>/mi, "")
  end

  defp maybe_sanitize_by_extension(content, _ext, _config), do: content

  defp describe_pattern(pattern) do
    case Regex.source(pattern) do
      source when is_binary(source) ->
        cond do
          String.contains?(source, "password") -> "password pattern"
          String.contains?(source, "secret") -> "secret pattern"
          String.contains?(source, "api") -> "API key pattern"
          String.contains?(source, "key") -> "private key pattern"
          String.contains?(source, "token") -> "auth token pattern"
          true -> "sensitive pattern"
        end

      _ ->
        "unknown pattern"
    end
  end
end
