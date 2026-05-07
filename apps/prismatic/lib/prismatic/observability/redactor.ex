defmodule Prismatic.Observability.Redactor do
  @moduledoc """
  Strip secrets and high-risk PII from metadata maps before they are
  written to logs, persisted to the database, or shipped to a search
  index.

  The redaction list is intentionally conservative — anything in
  `Prismatic.Observability.Defaults.redacted_keys/0` plus any key
  whose name *looks* secret (matches `secret_pattern/0`).

  ## What gets redacted

    * Keys whose **atom or string name** is in the canonical list
      (`:password`, `:api_key`, etc.)
    * Keys whose name **matches a secret pattern** (case-insensitive
      substring match against `password|secret|token|api_key|apikey|
      auth|authorization|credit_card|ssn`)
    * Values that are **bearer-token shaped** (long base64-ish
      strings) under any key.

  Replaced values become the literal string `"[REDACTED]"`.

  ## What is NOT redacted

  Free-form `:message` strings — redacting message content is the
  caller's responsibility because we cannot reliably parse English.
  Pre-emptively avoid embedding secrets in log messages.
  """

  @canonical_redacted ~w(
    password passwd secret api_key apikey authorization
    auth_token access_token refresh_token session_token cookie
    anthropic_api_key openai_api_key stripe_secret credit_card ssn
  )a

  @secret_pattern ~r/(password|secret|token|api[-_]?key|auth(?:orization)?|credit[-_]?card|ssn)/i

  @doc """
  Redact a metadata keyword list or map. Returns the same shape as
  given (keyword stays keyword, map stays map).
  """
  @spec redact(keyword() | map()) :: keyword() | map()
  def redact(metadata) when is_list(metadata) do
    Enum.map(metadata, fn
      {k, v} -> {k, redact_value(k, v)}
      other -> other
    end)
  end

  def redact(metadata) when is_map(metadata) and not is_struct(metadata) do
    Map.new(metadata, fn {k, v} -> {k, redact_value(k, v)} end)
  end

  def redact(other), do: other

  @doc """
  Returns true if the given key should be redacted regardless of value.
  """
  @spec redacted_key?(atom() | binary()) :: boolean()
  def redacted_key?(key) when is_atom(key) do
    key in @canonical_redacted or
      Regex.match?(@secret_pattern, Atom.to_string(key))
  end

  def redacted_key?(key) when is_binary(key) do
    Regex.match?(@secret_pattern, key)
  end

  def redacted_key?(_), do: false

  @doc """
  Returns the canonical redaction list. Tests assert parity between
  this list and `Prismatic.Observability.Defaults.redacted_keys/0`.
  """
  @spec canonical_redacted() :: [atom()]
  def canonical_redacted, do: @canonical_redacted

  # ---- private

  defp redact_value(key, value) do
    cond do
      redacted_key?(key) -> "[REDACTED]"
      bearer_token?(value) -> "[REDACTED]"
      true -> redact_nested(value)
    end
  end

  # Recursively redact nested maps/keyword lists. Bounded recursion is
  # provided by Elixir term sizes, but we don't try to be clever here.
  defp redact_nested(value) when is_map(value) and not is_struct(value), do: redact(value)
  defp redact_nested(value) when is_list(value) do
    cond do
      Keyword.keyword?(value) -> redact(value)
      true -> Enum.map(value, &redact_nested/1)
    end
  end

  defp redact_nested(other), do: other

  # Bearer-token heuristic: long base64ish/hex string. Loose match —
  # we'd rather over-redact than leak.
  defp bearer_token?(v) when is_binary(v) and byte_size(v) >= 32 do
    Regex.match?(~r/^[A-Za-z0-9_\-=\.\/]+$/, v) and
      String.length(v) >= 32
  end

  defp bearer_token?(_), do: false
end
