defmodule PrismaticApi.Errors.ErrorTranslator do
  @moduledoc """
  Multi-language error message translator for the Prismatic API.

  Provides i18n support for error messages, allowing clients to receive
  error messages in their preferred language.

  ## Supported Languages

  - `en` - English (default)
  - `cs` - Czech
  - `de` - German
  - `es` - Spanish
  - `fr` - French

  ## Usage

      # Translate an error code
      iex> ErrorTranslator.translate("AUTH-101", "cs")
      "Neplatny autentizacni token"

      # Get all translations for an error
      iex> ErrorTranslator.all_translations("AUTH-101")
      %{"en" => "Invalid authentication token", "cs" => "Neplatny autentizacni token", ...}

      # Format error with translation
      iex> ErrorTranslator.format_translated_error("AUTH-101", %{}, "fr")
      %{ok: false, error: "Jeton d'authentification invalide", code: "AUTH-101"}
  """

  alias PrismaticApi.Errors.ErrorCatalog

  @type language :: String.t()
  @type translation_map :: %{language() => String.t()}

  # Supported languages
  @supported_languages ["en", "cs", "de", "es", "fr"]
  @default_language "en"

  # Translations organized by error code
  @translations %{
    # API General Errors
    "API-001" => %{
      "en" => "Unknown error occurred",
      "cs" => "Doslo k nezname chybe",
      "de" => "Ein unbekannter Fehler ist aufgetreten",
      "es" => "Se produjo un error desconocido",
      "fr" => "Une erreur inconnue s'est produite"
    },
    "API-002" => %{
      "en" => "Service temporarily unavailable",
      "cs" => "Sluzba je docasne nedostupna",
      "de" => "Dienst voruebergehend nicht verfuegbar",
      "es" => "Servicio temporalmente no disponible",
      "fr" => "Service temporairement indisponible"
    },
    "API-003" => %{
      "en" => "Request timeout",
      "cs" => "Casovy limit pozadavku vyprsel",
      "de" => "Anfrage-Zeitlimit ueberschritten",
      "es" => "Tiempo de espera agotado",
      "fr" => "Delai de la requete depasse"
    },
    "API-004" => %{
      "en" => "Invalid request format",
      "cs" => "Neplatny format pozadavku",
      "de" => "Ungueltiges Anfrageformat",
      "es" => "Formato de solicitud invalido",
      "fr" => "Format de requete invalide"
    },

    # Authentication Errors
    "AUTH-101" => %{
      "en" => "Invalid authentication token",
      "cs" => "Neplatny autentizacni token",
      "de" => "Ungueltiges Authentifizierungstoken",
      "es" => "Token de autenticacion invalido",
      "fr" => "Jeton d'authentification invalide"
    },
    "AUTH-102" => %{
      "en" => "Authentication required",
      "cs" => "Vyzadovana autentizace",
      "de" => "Authentifizierung erforderlich",
      "es" => "Se requiere autenticacion",
      "fr" => "Authentification requise"
    },
    "AUTH-103" => %{
      "en" => "Token expired",
      "cs" => "Token vyprsel",
      "de" => "Token abgelaufen",
      "es" => "Token expirado",
      "fr" => "Jeton expire"
    },
    "AUTH-104" => %{
      "en" => "Invalid API key",
      "cs" => "Neplatny API klic",
      "de" => "Ungueltiger API-Schluessel",
      "es" => "Clave API invalida",
      "fr" => "Cle API invalide"
    },

    # Authorization Errors
    "AUTHZ-201" => %{
      "en" => "Permission denied",
      "cs" => "Pristup zamitnut",
      "de" => "Zugriff verweigert",
      "es" => "Permiso denegado",
      "fr" => "Permission refusee"
    },
    "AUTHZ-202" => %{
      "en" => "Insufficient privileges",
      "cs" => "Nedostatecna opravneni",
      "de" => "Ungenugende Berechtigungen",
      "es" => "Privilegios insuficientes",
      "fr" => "Privileges insuffisants"
    },

    # Validation Errors
    "VAL-301" => %{
      "en" => "Validation failed",
      "cs" => "Validace selhala",
      "de" => "Validierung fehlgeschlagen",
      "es" => "Validacion fallida",
      "fr" => "Echec de la validation"
    },
    "VAL-302" => %{
      "en" => "Required field missing",
      "cs" => "Chybi povinne pole",
      "de" => "Erforderliches Feld fehlt",
      "es" => "Campo requerido faltante",
      "fr" => "Champ requis manquant"
    },
    "VAL-303" => %{
      "en" => "Invalid field type",
      "cs" => "Neplatny typ pole",
      "de" => "Ungueltiger Feldtyp",
      "es" => "Tipo de campo invalido",
      "fr" => "Type de champ invalide"
    },

    # Dispatch Errors
    "DISP-401" => %{
      "en" => "Endpoint not found",
      "cs" => "Endpoint nenalezen",
      "de" => "Endpunkt nicht gefunden",
      "es" => "Endpoint no encontrado",
      "fr" => "Point de terminaison non trouve"
    },
    "DISP-402" => %{
      "en" => "Method not allowed",
      "cs" => "Metoda neni povolena",
      "de" => "Methode nicht erlaubt",
      "es" => "Metodo no permitido",
      "fr" => "Methode non autorisee"
    },

    # Internal Errors
    "INT-501" => %{
      "en" => "Internal server error",
      "cs" => "Interni chyba serveru",
      "de" => "Interner Serverfehler",
      "es" => "Error interno del servidor",
      "fr" => "Erreur interne du serveur"
    },

    # Rate Limiting Errors
    "RATE-601" => %{
      "en" => "Rate limit exceeded",
      "cs" => "Limit pozadavku prekrocen",
      "de" => "Ratenlimit ueberschritten",
      "es" => "Limite de tasa excedido",
      "fr" => "Limite de taux depassee"
    },

    # GraphQL Errors
    "GQL-701" => %{
      "en" => "GraphQL syntax error",
      "cs" => "Chyba syntaxe GraphQL",
      "de" => "GraphQL-Syntaxfehler",
      "es" => "Error de sintaxis GraphQL",
      "fr" => "Erreur de syntaxe GraphQL"
    }
  }

  # User-facing message translations
  @user_messages %{
    "API-001" => %{
      "en" => "An unexpected error occurred. Please try again.",
      "cs" => "Doslo k neocekavane chybe. Zkuste to prosim znovu.",
      "de" => "Ein unerwarteter Fehler ist aufgetreten. Bitte versuchen Sie es erneut.",
      "es" => "Se produjo un error inesperado. Por favor, intentelo de nuevo.",
      "fr" => "Une erreur inattendue s'est produite. Veuillez reessayer."
    },
    "AUTH-101" => %{
      "en" => "Your authentication token is invalid or expired.",
      "cs" => "Vas autentizacni token je neplatny nebo vyprsel.",
      "de" => "Ihr Authentifizierungstoken ist ungueltig oder abgelaufen.",
      "es" => "Su token de autenticacion es invalido o ha expirado.",
      "fr" => "Votre jeton d'authentification est invalide ou expire."
    },
    "AUTH-102" => %{
      "en" => "Please log in to access this resource.",
      "cs" => "Pro pristup k tomuto zdroji se prosim prihlaste.",
      "de" => "Bitte melden Sie sich an, um auf diese Ressource zuzugreifen.",
      "es" => "Por favor, inicie sesion para acceder a este recurso.",
      "fr" => "Veuillez vous connecter pour acceder a cette ressource."
    },
    "RATE-601" => %{
      "en" => "You've made too many requests. Please wait before trying again.",
      "cs" => "Odeslali jste prilis mnoho pozadavku. Pockejte prosim, nez to zkusite znovu.",
      "de" =>
        "Sie haben zu viele Anfragen gestellt. Bitte warten Sie, bevor Sie es erneut versuchen.",
      "es" =>
        "Ha realizado demasiadas solicitudes. Por favor, espere antes de intentarlo de nuevo.",
      "fr" => "Vous avez fait trop de requetes. Veuillez patienter avant de reessayer."
    }
  }

  @doc """
  Translates an error code to the specified language.

  Falls back to English if translation is not available.

  ## Examples

      iex> translate("AUTH-101", "cs")
      "Neplatny autentizacni token"

      iex> translate("AUTH-101", "unknown")
      "Invalid authentication token"
  """
  @spec translate(String.t(), language()) :: String.t()
  def translate(code, language \\ @default_language) do
    lang = normalize_language(language)

    case get_in(@translations, [code, lang]) do
      nil ->
        # Fallback to English, then to catalog message
        case get_in(@translations, [code, @default_language]) do
          nil ->
            case ErrorCatalog.get(code) do
              nil -> "Error: #{code}"
              entry -> entry.message
            end

          message ->
            message
        end

      message ->
        message
    end
  end

  @doc """
  Gets the user-facing message in the specified language.

  User messages are friendlier and more suitable for display to end users.
  """
  @spec user_message(String.t(), language()) :: String.t()
  def user_message(code, language \\ @default_language) do
    lang = normalize_language(language)

    case get_in(@user_messages, [code, lang]) do
      nil ->
        # Fallback to English user message, then to regular translation
        case get_in(@user_messages, [code, @default_language]) do
          nil -> translate(code, lang)
          message -> message
        end

      message ->
        message
    end
  end

  @doc """
  Returns all available translations for an error code.
  """
  @spec all_translations(String.t()) :: translation_map()
  def all_translations(code) do
    Map.get(@translations, code, %{})
  end

  @doc """
  Formats a complete error response with translation.

  ## Options

  - `:include_user_message` - Include user-friendly message (default: true)
  - `:include_details` - Include error details (default: true in dev)
  """
  @spec format_translated_error(String.t(), map(), language(), keyword()) :: map()
  def format_translated_error(code, context \\ %{}, language \\ @default_language, opts \\ []) do
    lang = normalize_language(language)
    include_user_msg = Keyword.get(opts, :include_user_message, true)
    include_details = Keyword.get(opts, :include_details, System.get_env("MIX_ENV") == "dev")

    entry = ErrorCatalog.get(code)

    response = %{
      ok: false,
      error: translate(code, lang),
      code: code
    }

    response =
      if include_user_msg do
        Map.put(response, :user_message, user_message(code, lang))
      else
        response
      end

    response =
      if include_details && map_size(context) > 0 do
        Map.put(response, :details, context)
      else
        response
      end

    response =
      if entry do
        response
        |> Map.put(:http_status, entry.http_status)
        |> Map.put(:retryable, entry.retryable)
      else
        response
      end

    response
  end

  @doc """
  Returns the list of supported languages.
  """
  @spec supported_languages() :: [language()]
  def supported_languages, do: @supported_languages

  @doc """
  Returns the default language.
  """
  @spec default_language() :: language()
  def default_language, do: @default_language

  @doc """
  Checks if a language is supported.
  """
  @spec supported_language?(language()) :: boolean()
  def supported_language?(language) do
    normalize_language(language) in @supported_languages
  end

  @doc """
  Extracts the preferred language from an Accept-Language header.

  ## Examples

      iex> parse_accept_language("cs, en-US;q=0.9, en;q=0.8")
      "cs"

      iex> parse_accept_language("fr-FR, fr;q=0.9")
      "fr"
  """
  @spec parse_accept_language(String.t() | nil) :: language()
  def parse_accept_language(nil), do: @default_language
  def parse_accept_language(""), do: @default_language

  def parse_accept_language(header) when is_binary(header) do
    header
    |> String.split(",")
    |> Enum.map(&parse_language_tag/1)
    |> Enum.sort_by(fn {_lang, q} -> -q end)
    |> Enum.find_value(@default_language, fn {lang, _q} ->
      if lang in @supported_languages, do: lang, else: nil
    end)
  end

  @doc """
  Gets language from request headers or params.
  """
  @spec detect_language(Plug.Conn.t()) :: language()
  def detect_language(conn) do
    # Check query param first
    param_lang = conn.params["lang"] || conn.params["language"]

    cond do
      param_lang && supported_language?(param_lang) ->
        normalize_language(param_lang)

      true ->
        # Fall back to Accept-Language header
        accept_header = Plug.Conn.get_req_header(conn, "accept-language") |> List.first()
        parse_accept_language(accept_header)
    end
  end

  # Private functions

  defp normalize_language(language) when is_binary(language) do
    # Extract primary language from locale (e.g., "en-US" -> "en")
    language
    |> String.downcase()
    |> String.split(["-", "_"])
    |> List.first()
  end

  defp normalize_language(_), do: @default_language

  defp parse_language_tag(tag) do
    tag = String.trim(tag)

    case String.split(tag, ";") do
      [lang] ->
        {normalize_language(lang), 1.0}

      [lang, quality] ->
        q =
          case Regex.run(~r/q=(\d+\.?\d*)/, quality) do
            [_, q_str] -> String.to_float(q_str)
            _ -> 1.0
          end

        {normalize_language(lang), q}

      _ ->
        {normalize_language(tag), 1.0}
    end
  end
end
