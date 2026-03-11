defmodule PrismaticApi.Errors.ErrorCatalog do
  @moduledoc """
  Comprehensive error code catalog for the Prismatic API.

  Provides structured error codes, messages, and HTTP status mappings for
  consistent error handling across the API.

  ## Error Code Format

  Error codes follow the pattern: `{DOMAIN}-{NUMBER}`

  - `API-0xx` - General API errors
  - `AUTH-1xx` - Authentication errors
  - `AUTHZ-2xx` - Authorization errors
  - `VAL-3xx` - Validation errors
  - `DISP-4xx` - Dispatch errors
  - `INT-5xx` - Internal errors
  - `RATE-6xx` - Rate limiting errors
  - `GQL-7xx` - GraphQL errors

  ## Usage

      iex> ErrorCatalog.get("AUTH-101")
      %{
        code: "AUTH-101",
        message: "Invalid authentication token",
        http_status: 401,
        domain: :auth,
        severity: :error
      }

      iex> ErrorCatalog.format_error("AUTH-101", %{token_type: "Bearer"})
      %{
        ok: false,
        error: "Invalid authentication token",
        code: "AUTH-101",
        details: %{token_type: "Bearer"}
      }
  """

  @type error_entry :: %{
          code: String.t(),
          message: String.t(),
          http_status: pos_integer(),
          domain: atom(),
          severity: :info | :warning | :error | :critical,
          retryable: boolean(),
          user_message: String.t() | nil
        }

  @type error_context :: %{
          optional(:request_id) => String.t(),
          optional(:user_id) => String.t(),
          optional(:timestamp) => DateTime.t(),
          optional(atom()) => term()
        }

  # Error catalog - all error definitions
  @errors %{
    # API General Errors (0xx)
    "API-001" => %{
      message: "Unknown error occurred",
      http_status: 500,
      domain: :api,
      severity: :error,
      retryable: true,
      user_message: "An unexpected error occurred. Please try again."
    },
    "API-002" => %{
      message: "Service temporarily unavailable",
      http_status: 503,
      domain: :api,
      severity: :warning,
      retryable: true,
      user_message: "The service is temporarily unavailable. Please try again in a moment."
    },
    "API-003" => %{
      message: "Request timeout",
      http_status: 504,
      domain: :api,
      severity: :warning,
      retryable: true,
      user_message: "The request took too long to process. Please try again."
    },
    "API-004" => %{
      message: "Invalid request format",
      http_status: 400,
      domain: :api,
      severity: :error,
      retryable: false,
      user_message: "The request format is invalid. Please check your input."
    },
    "API-005" => %{
      message: "Content type not supported",
      http_status: 415,
      domain: :api,
      severity: :error,
      retryable: false,
      user_message: "The content type is not supported. Please use application/json."
    },

    # Authentication Errors (1xx)
    "AUTH-101" => %{
      message: "Invalid authentication token",
      http_status: 401,
      domain: :auth,
      severity: :error,
      retryable: false,
      user_message: "Your authentication token is invalid or expired."
    },
    "AUTH-102" => %{
      message: "Authentication required",
      http_status: 401,
      domain: :auth,
      severity: :error,
      retryable: false,
      user_message: "Please log in to access this resource."
    },
    "AUTH-103" => %{
      message: "Token expired",
      http_status: 401,
      domain: :auth,
      severity: :warning,
      retryable: false,
      user_message: "Your session has expired. Please log in again."
    },
    "AUTH-104" => %{
      message: "Invalid API key",
      http_status: 401,
      domain: :auth,
      severity: :error,
      retryable: false,
      user_message: "The provided API key is invalid."
    },
    "AUTH-105" => %{
      message: "API key revoked",
      http_status: 401,
      domain: :auth,
      severity: :warning,
      retryable: false,
      user_message: "This API key has been revoked."
    },

    # Authorization Errors (2xx)
    "AUTHZ-201" => %{
      message: "Permission denied",
      http_status: 403,
      domain: :authz,
      severity: :error,
      retryable: false,
      user_message: "You don't have permission to access this resource."
    },
    "AUTHZ-202" => %{
      message: "Insufficient privileges",
      http_status: 403,
      domain: :authz,
      severity: :error,
      retryable: false,
      user_message: "Your account doesn't have the required privileges."
    },
    "AUTHZ-203" => %{
      message: "Resource access forbidden",
      http_status: 403,
      domain: :authz,
      severity: :error,
      retryable: false,
      user_message: "Access to this resource is forbidden."
    },
    "AUTHZ-204" => %{
      message: "Action not allowed for role",
      http_status: 403,
      domain: :authz,
      severity: :error,
      retryable: false,
      user_message: "This action is not allowed for your role."
    },

    # Validation Errors (3xx)
    "VAL-301" => %{
      message: "Validation failed",
      http_status: 422,
      domain: :validation,
      severity: :error,
      retryable: false,
      user_message: "The provided data is invalid. Please check your input."
    },
    "VAL-302" => %{
      message: "Required field missing",
      http_status: 422,
      domain: :validation,
      severity: :error,
      retryable: false,
      user_message: "A required field is missing."
    },
    "VAL-303" => %{
      message: "Invalid field type",
      http_status: 422,
      domain: :validation,
      severity: :error,
      retryable: false,
      user_message: "A field has an invalid type."
    },
    "VAL-304" => %{
      message: "Value out of range",
      http_status: 422,
      domain: :validation,
      severity: :error,
      retryable: false,
      user_message: "A value is out of the allowed range."
    },
    "VAL-305" => %{
      message: "Invalid format",
      http_status: 422,
      domain: :validation,
      severity: :error,
      retryable: false,
      user_message: "A field has an invalid format."
    },
    "VAL-306" => %{
      message: "Value too long",
      http_status: 422,
      domain: :validation,
      severity: :error,
      retryable: false,
      user_message: "A field value exceeds the maximum length."
    },

    # Dispatch Errors (4xx)
    "DISP-401" => %{
      message: "Endpoint not found",
      http_status: 404,
      domain: :dispatch,
      severity: :error,
      retryable: false,
      user_message: "The requested API endpoint was not found."
    },
    "DISP-402" => %{
      message: "Method not allowed",
      http_status: 405,
      domain: :dispatch,
      severity: :error,
      retryable: false,
      user_message: "This HTTP method is not allowed for this endpoint."
    },
    "DISP-403" => %{
      message: "Function execution failed",
      http_status: 422,
      domain: :dispatch,
      severity: :error,
      retryable: true,
      user_message: "The operation could not be completed."
    },
    "DISP-404" => %{
      message: "Invalid arguments",
      http_status: 400,
      domain: :dispatch,
      severity: :error,
      retryable: false,
      user_message: "The provided arguments are invalid."
    },
    "DISP-405" => %{
      message: "Resource not found",
      http_status: 404,
      domain: :dispatch,
      severity: :info,
      retryable: false,
      user_message: "The requested resource was not found."
    },

    # Internal Errors (5xx)
    "INT-501" => %{
      message: "Internal server error",
      http_status: 500,
      domain: :internal,
      severity: :critical,
      retryable: true,
      user_message: "An internal error occurred. Our team has been notified."
    },
    "INT-502" => %{
      message: "Database error",
      http_status: 500,
      domain: :internal,
      severity: :critical,
      retryable: true,
      user_message: "A database error occurred. Please try again."
    },
    "INT-503" => %{
      message: "External service error",
      http_status: 502,
      domain: :internal,
      severity: :error,
      retryable: true,
      user_message: "An external service is unavailable. Please try again."
    },
    "INT-504" => %{
      message: "Configuration error",
      http_status: 500,
      domain: :internal,
      severity: :critical,
      retryable: false,
      user_message: "A configuration error occurred."
    },

    # Rate Limiting Errors (6xx)
    "RATE-601" => %{
      message: "Rate limit exceeded",
      http_status: 429,
      domain: :rate_limit,
      severity: :warning,
      retryable: true,
      user_message: "You've made too many requests. Please wait before trying again."
    },
    "RATE-602" => %{
      message: "Daily quota exceeded",
      http_status: 429,
      domain: :rate_limit,
      severity: :warning,
      retryable: true,
      user_message: "You've exceeded your daily quota. Your quota resets at midnight UTC."
    },
    "RATE-603" => %{
      message: "Concurrent request limit exceeded",
      http_status: 429,
      domain: :rate_limit,
      severity: :warning,
      retryable: true,
      user_message: "Too many concurrent requests. Please wait for pending requests to complete."
    },

    # GraphQL Errors (7xx)
    "GQL-701" => %{
      message: "GraphQL syntax error",
      http_status: 400,
      domain: :graphql,
      severity: :error,
      retryable: false,
      user_message: "The GraphQL query has a syntax error."
    },
    "GQL-702" => %{
      message: "GraphQL validation error",
      http_status: 400,
      domain: :graphql,
      severity: :error,
      retryable: false,
      user_message: "The GraphQL query failed validation."
    },
    "GQL-703" => %{
      message: "Query too complex",
      http_status: 400,
      domain: :graphql,
      severity: :warning,
      retryable: false,
      user_message: "The GraphQL query is too complex. Please simplify your query."
    },
    "GQL-704" => %{
      message: "Query depth exceeded",
      http_status: 400,
      domain: :graphql,
      severity: :warning,
      retryable: false,
      user_message: "The GraphQL query exceeds the maximum depth."
    }
  }

  @doc """
  Gets an error entry by its code.

  Returns the error definition with all metadata, or nil if not found.
  """
  @spec get(String.t()) :: error_entry() | nil
  def get(code) when is_binary(code) do
    case Map.get(@errors, code) do
      nil -> nil
      entry -> Map.put(entry, :code, code)
    end
  end

  @doc """
  Gets an error entry by code, raising if not found.
  """
  @spec get!(String.t()) :: error_entry()
  def get!(code) do
    case get(code) do
      nil -> raise ArgumentError, "Unknown error code: #{code}"
      entry -> entry
    end
  end

  @doc """
  Formats an error into a standard API response structure.

  ## Options

  - `:include_details` - Include error details (default: true in dev, false in prod)
  - `:include_user_message` - Include user-friendly message (default: true)

  ## Examples

      iex> format_error("AUTH-101")
      %{ok: false, error: "Invalid authentication token", code: "AUTH-101"}

      iex> format_error("VAL-302", %{field: "email"})
      %{ok: false, error: "Required field missing", code: "VAL-302", details: %{field: "email"}}
  """
  @spec format_error(String.t(), map(), keyword()) :: map()
  def format_error(code, context \\ %{}, opts \\ []) do
    entry = get(code) || default_error(code)
    include_details = Keyword.get(opts, :include_details, System.get_env("MIX_ENV") == "dev")
    include_user_message = Keyword.get(opts, :include_user_message, true)

    response = %{
      ok: false,
      error: entry.message,
      code: code
    }

    response =
      if include_user_message && Map.get(entry, :user_message) do
        Map.put(response, :user_message, entry.user_message)
      else
        response
      end

    response =
      if include_details && map_size(context) > 0 do
        Map.put(response, :details, context)
      else
        response
      end

    response
  end

  @doc """
  Gets the HTTP status code for an error.
  """
  @spec http_status(String.t()) :: pos_integer()
  def http_status(code) do
    case get(code) do
      nil -> 500
      entry -> entry.http_status
    end
  end

  @doc """
  Checks if an error is retryable.
  """
  @spec retryable?(String.t()) :: boolean()
  def retryable?(code) do
    case get(code) do
      nil -> false
      entry -> entry.retryable
    end
  end

  @doc """
  Returns the severity level of an error.
  """
  @spec severity(String.t()) :: atom()
  def severity(code) do
    case get(code) do
      nil -> :error
      entry -> entry.severity
    end
  end

  @doc """
  Returns all error codes in a specific domain.
  """
  @spec codes_in_domain(atom()) :: [String.t()]
  def codes_in_domain(domain) do
    @errors
    |> Enum.filter(fn {_code, entry} -> entry.domain == domain end)
    |> Enum.map(fn {code, _entry} -> code end)
    |> Enum.sort()
  end

  @doc """
  Returns all available error codes.
  """
  @spec all_codes() :: [String.t()]
  def all_codes do
    @errors
    |> Map.keys()
    |> Enum.sort()
  end

  @doc """
  Returns all error domains.
  """
  @spec domains() :: [atom()]
  def domains do
    @errors
    |> Enum.map(fn {_code, entry} -> entry.domain end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  @doc """
  Creates a new error from a reason and maps it to the best matching error code.
  """
  @spec from_reason(term()) :: {String.t(), map()}
  def from_reason(:not_found), do: {"DISP-401", %{}}
  def from_reason(:unauthorized), do: {"AUTH-102", %{}}
  def from_reason(:forbidden), do: {"AUTHZ-201", %{}}
  def from_reason(:rate_limited), do: {"RATE-601", %{}}
  def from_reason(:timeout), do: {"API-003", %{}}
  def from_reason(:validation_failed), do: {"VAL-301", %{}}

  def from_reason({:validation, errors}) when is_map(errors) do
    {"VAL-301", %{errors: errors}}
  end

  def from_reason(%{code: code} = context) when is_binary(code) do
    {code, Map.delete(context, :code)}
  end

  def from_reason(reason) when is_binary(reason) do
    {"API-001", %{message: reason}}
  end

  def from_reason(reason) when is_atom(reason) do
    {"API-001", %{reason: reason}}
  end

  def from_reason(reason) do
    {"API-001", %{reason: inspect(reason)}}
  end

  # Private functions

  defp default_error(code) do
    %{
      code: code,
      message: "Unknown error: #{code}",
      http_status: 500,
      domain: :unknown,
      severity: :error,
      retryable: false,
      user_message: "An unknown error occurred."
    }
  end
end
