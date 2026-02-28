defmodule SparklineWeb.Plugs.JWTContractGuard do
  @moduledoc """
  Runtime contract validation for JWT endpoints.

  Validates that JWT API responses conform to the Golden CORE + extensions contract:
  - Exactly 10 top-level keys (9 Golden CORE + 1 extensions)
  - No unexpected top-level keys outside extensions
  - Processing time in meta, not at top level
  - Input type is Golden-safe

  Behavior:
  - Development/Test/Staging: Fail-fast with 500 error
  - Production: Log violations but allow response
  """

  require Logger
  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    # Only validate JWT endpoints
    if is_jwt_endpoint?(conn) do
      register_before_send(conn, &validate_jwt_response/1)
    else
      conn
    end
  end

  @doc """
  Validates the response body for JWT contract compliance.
  Called via register_before_send/2 after the response is rendered.
  """
  def validate_jwt_response(conn) do
    # Skip validation for error responses to prevent infinite loops
    if is_error_response?(conn) do
      conn
    else
      case get_resp_header(conn, "content-type") do
        ["application/json" <> _] ->
          case Jason.decode(conn.resp_body) do
            {:ok, json_body} when is_map(json_body) ->
              validate_contract_compliance(conn, json_body)

            {:error, _} ->
              # Not JSON or decode error - let it pass
              conn

            {:ok, _} ->
              # JSON but not a map - let it pass
              conn
          end

        _ ->
          # Not JSON response - skip validation
          conn
      end
    end
  end

  defp is_jwt_endpoint?(conn) do
    # Check if this is a JWT endpoint by path
    case conn.path_info do
      ["api", "v1", "analyze_jwt"] -> true
      ["api", "v1", "analyses", _id] when conn.method == "GET" -> true
      _ -> false
    end
  end

  defp is_error_response?(conn) do
    # Skip contract validation for HTTP error status codes to prevent infinite loops
    # Error responses (4xx/5xx) should not be validated against the JWT contract
    case conn.status do
      # No status set yet (normal response flow)
      nil -> false
      # Error response
      status when status >= 400 -> true
      # 2xx/3xx responses
      _ -> false
    end
  end

  defp validate_contract_compliance(conn, response_body) do
    violations = []

    # Check for exactly 10 top-level keys
    top_level_keys = Map.keys(response_body)
    key_count = Enum.count(top_level_keys)

    violations =
      if key_count != 10 do
        [
          "Expected exactly 10 top-level keys, got #{key_count}: #{inspect(top_level_keys)}"
          | violations
        ]
      else
        violations
      end

    # Check for required Golden CORE keys
    required_keys = [
      "meta",
      "analysis",
      "analysis_traits",
      "platform_intelligence",
      "interpretation",
      "counterfactuals",
      "counterfactuals_all",
      "explanations",
      "debug_available",
      "extensions"
    ]

    missing_keys = required_keys -- top_level_keys

    violations =
      if missing_keys != [] do
        ["Missing required keys: #{inspect(missing_keys)}" | violations]
      else
        violations
      end

    # Check for unexpected top-level keys
    unexpected_keys = top_level_keys -- required_keys

    violations =
      if unexpected_keys != [] do
        [
          "Unexpected top-level keys (should be in extensions): #{inspect(unexpected_keys)}"
          | violations
        ]
      else
        violations
      end

    # Check for top-level processing_time_ms
    violations =
      if Map.has_key?(response_body, "processing_time_ms") do
        ["Top-level processing_time_ms found (should be in meta)" | violations]
      else
        violations
      end

    # Check meta.processing_time_ms is not null
    violations =
      case get_in(response_body, ["meta", "processing_time_ms"]) do
        nil -> ["meta.processing_time_ms is null" | violations]
        _ -> violations
      end

    # Check input_type is Golden-safe
    violations =
      case get_in(response_body, ["meta", "input_type"]) do
        # Optional field
        nil ->
          violations

        # Golden-safe
        "text" ->
          violations

        # Golden-safe (when image_url provided)
        "combined" ->
          violations

        # Golden-safe
        "image" ->
          violations

        other ->
          [
            "meta.input_type is not Golden-safe: #{inspect(other)} (should be 'text', 'combined', or 'image')"
            | violations
          ]
      end

    # Handle violations based on environment
    if violations != [] do
      handle_violations(conn, violations)
    else
      # Log successful validation
      if log_successful_validations?() do
        Logger.info("JWT contract validation passed",
          path: conn.request_path,
          keys: key_count
        )
      end

      conn
    end
  end

  defp handle_violations(conn, violations) do
    violation_summary = "JWT Contract violations: " <> Enum.join(violations, "; ")

    violation_count = Enum.count(violations)

    # Emit telemetry
    :telemetry.execute(
      [:sparkline, :jwt_contract, :violation],
      %{violation_count: violation_count},
      %{path: conn.request_path, violations: violations}
    )

    # Log violations
    Logger.error("JWT Contract Guard violation",
      path: conn.request_path,
      violations: violations,
      environment: get_environment()
    )

    case get_environment() do
      :prod ->
        # Production: Log only, don't fail
        Logger.warning("JWT Contract violation in production - allowing response",
          path: conn.request_path,
          violation_count: violation_count
        )

        conn

      _ ->
        # Dev/Test/Staging: Fail fast
        conn
        |> put_status(500)
        |> put_resp_content_type("application/json")
        |> send_resp(
          500,
          Jason.encode!(%{
            error: "JWT Contract Violation",
            message: violation_summary,
            violations: violations,
            environment: get_environment()
          })
        )
        |> halt()
    end
  end

  defp get_environment do
    # Use multiple detection methods (avoid Mix.env/0 - not available in releases)
    cond do
      # Direct production flag (highest priority)
      System.get_env("PRODUCTION") == "true" ->
        :prod

      System.get_env("ENVIRONMENT") == "production" ->
        :prod

      # Support both old and new app names
      System.get_env("FLY_APP_NAME") in ["prismatic-prod", "sparkline"] ->
        :prod

      # Match any .fly.dev host (production domain) excluding staging
      String.ends_with?(System.get_env("PHX_HOST") || "", ".fly.dev") and
          not String.contains?(System.get_env("PHX_HOST") || "", "staging") ->
        :prod

      # Staging detection
      System.get_env("ENVIRONMENT") == "staging" ->
        :staging

      System.get_env("FLY_APP_NAME") in ["prismatic-staging", "sparkline-staging"] ->
        :staging

      String.contains?(System.get_env("PHX_HOST") || "", "staging") ->
        :staging

      # Test detection
      System.get_env("ENVIRONMENT") == "test" ->
        :test

      System.get_env("MIX_ENV") == "test" ->
        :test

      # Default to dev if no environment indicators found
      true ->
        :dev
    end
  end

  defp log_successful_validations? do
    # Only log successes in dev/test to reduce noise
    get_environment() in [:dev, :test]
  end
end
