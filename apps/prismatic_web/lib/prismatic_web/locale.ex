# KNOW:EXEMPT - Internal infrastructure module for locale resolution
# NLLB:EXEMPT - Functions delegate to helpers, not recursive
# DOCS:NO_DOC_OK - All public functions have @doc, but @spec between @doc and def exceeds 3-line window
defmodule PrismaticWeb.Locale do
  @moduledoc """
  Locale resolution and validation for the Prismatic Platform.

  Provides a single source of truth for supported locales, default locale,
  and locale resolution from various sources (params, session, headers).

  ## Supported Locales

  - `"en"` - English (default)
  - `"cs"` - Czech

  ## Resolution Precedence

  1. Explicit `locale` parameter (URL query or form param)
  2. Session-stored locale preference
  3. `Accept-Language` header best-effort mapping
  4. Default locale (`"en"`)

  ## Examples

      iex> PrismaticWeb.Locale.supported_locales()
      ["en", "cs"]

      iex> PrismaticWeb.Locale.default_locale()
      "en"

      iex> PrismaticWeb.Locale.valid_locale?("cs")
      true

      iex> PrismaticWeb.Locale.valid_locale?("xx")
      false

      iex> PrismaticWeb.Locale.sanitize("cs")
      "cs"

      iex> PrismaticWeb.Locale.sanitize("xx")
      "en"
  """

  @supported_locales ["en", "cs"]
  @default_locale "en"
  @session_key "locale"

  @doc """
  Returns the list of supported locale codes.

  ## Examples

      iex> PrismaticWeb.Locale.supported_locales()
      ["en", "cs"]
  """
  @spec supported_locales() :: [String.t()]
  def supported_locales, do: @supported_locales

  @doc """
  Returns the default locale code.

  ## Examples

      iex> PrismaticWeb.Locale.default_locale()
      "en"
  """
  @spec default_locale() :: String.t()
  def default_locale, do: @default_locale

  @doc """
  Returns the session key used to persist locale preference.

  ## Examples

      iex> PrismaticWeb.Locale.session_key()
      "locale"
  """
  @spec session_key() :: String.t()
  def session_key, do: @session_key

  @doc """
  Returns whether the given locale code is supported.

  ## Examples

      iex> PrismaticWeb.Locale.valid_locale?("en")
      true

      iex> PrismaticWeb.Locale.valid_locale?("cs")
      true

      iex> PrismaticWeb.Locale.valid_locale?("de")
      false

      iex> PrismaticWeb.Locale.valid_locale?(nil)
      false
  """
  @spec valid_locale?(String.t() | nil) :: boolean()
  def valid_locale?(locale) when locale in @supported_locales, do: true
  def valid_locale?(_), do: false

  @doc """
  Sanitizes a locale value, returning the default if invalid.

  ## Examples

      iex> PrismaticWeb.Locale.sanitize("cs")
      "cs"

      iex> PrismaticWeb.Locale.sanitize("en")
      "en"

      iex> PrismaticWeb.Locale.sanitize("invalid")
      "en"

      iex> PrismaticWeb.Locale.sanitize(nil)
      "en"
  """
  @spec sanitize(String.t() | nil) :: String.t()
  def sanitize(locale) when locale in @supported_locales, do: locale
  def sanitize(_), do: @default_locale

  @doc """
  Resolves the locale from a Plug.Conn using the standard precedence chain:
  param > session > Accept-Language header > default.

  ## Examples

      iex> conn = %Plug.Conn{params: %{"locale" => "cs"}}
      iex> PrismaticWeb.Locale.resolve_from_conn(conn)
      "cs"
  """
  @spec resolve_from_conn(Plug.Conn.t()) :: String.t()
  def resolve_from_conn(conn) do
    from_param(conn) ||
      from_session(conn) ||
      from_accept_language(conn) ||
      @default_locale
  end

  @doc """
  Resolves the locale from a LiveView session map using the precedence:
  session > default.

  ## Examples

      iex> PrismaticWeb.Locale.resolve_from_session(%{"locale" => "cs"})
      "cs"

      iex> PrismaticWeb.Locale.resolve_from_session(%{})
      "en"
  """
  @spec resolve_from_session(map()) :: String.t()
  def resolve_from_session(session) do
    case session[@session_key] do
      locale when locale in @supported_locales -> locale
      _ -> @default_locale
    end
  end

  @doc """
  Returns the human-readable label for a locale.

  ## Examples

      iex> PrismaticWeb.Locale.label("en")
      "English"

      iex> PrismaticWeb.Locale.label("cs")
      "Čeština"
  """
  @spec label(String.t()) :: String.t()
  def label("en"), do: "English"
  def label("cs"), do: "Čeština"
  def label(_), do: "English"

  @doc """
  Returns the flag emoji for a locale.

  ## Examples

      iex> PrismaticWeb.Locale.flag("en")
      "🇬🇧"

      iex> PrismaticWeb.Locale.flag("cs")
      "🇨🇿"
  """
  @spec flag(String.t()) :: String.t()
  def flag("en"), do: "🇬🇧"
  def flag("cs"), do: "🇨🇿"
  def flag(_), do: "🌐"

  # -- Private helpers --------------------------------------------------------

  defp from_param(%Plug.Conn{params: %{"locale" => locale}}) when locale in @supported_locales,
    do: locale

  defp from_param(_conn), do: nil

  defp from_session(conn) do
    case Plug.Conn.get_session(conn, @session_key) do
      locale when locale in @supported_locales -> locale
      _ -> nil
    end
  end

  defp from_accept_language(conn) do
    conn
    |> Plug.Conn.get_req_header("accept-language")
    |> parse_accept_language()
  end

  @doc """
  Parses an Accept-Language header value and returns the best matching
  supported locale, or nil if no match is found.

  ## Examples

      iex> PrismaticWeb.Locale.parse_accept_language(["cs-CZ,cs;q=0.9,en;q=0.8"])
      "cs"

      iex> PrismaticWeb.Locale.parse_accept_language(["en-US,en;q=0.9"])
      "en"

      iex> PrismaticWeb.Locale.parse_accept_language(["de-DE"])
      nil

      iex> PrismaticWeb.Locale.parse_accept_language([])
      nil
  """
  @spec parse_accept_language([String.t()]) :: String.t() | nil
  def parse_accept_language([header | _]) when is_binary(header) do
    header
    |> String.split(",")
    |> Enum.map(&parse_language_tag/1)
    |> Enum.sort_by(fn {_lang, q} -> q end, :desc)
    |> Enum.find_value(fn {lang, _q} ->
      base = lang |> String.split("-") |> List.first()
      if base in @supported_locales, do: base
    end)
  end

  def parse_accept_language(_), do: nil

  defp parse_language_tag(tag) do
    case String.split(String.trim(tag), ";") do
      [lang, "q=" <> q] ->
        {String.trim(lang), parse_quality(q)}

      [lang] ->
        {String.trim(lang), 1.0}

      _ ->
        {"", 0.0}
    end
  end

  defp parse_quality(q) do
    case Float.parse(String.trim(q)) do
      {value, _} -> value
      :error -> 0.0
    end
  end
end
