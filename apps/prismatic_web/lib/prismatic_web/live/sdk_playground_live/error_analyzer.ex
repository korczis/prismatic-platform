defmodule PrismaticWeb.SdkPlaygroundLive.ErrorAnalyzer do
  @moduledoc """
  Error analysis and debugging assistance for the SDK Playground.

  Provides detailed error analysis, categorization, and recovery suggestions
  for API errors encountered during SDK testing.
  """

  require Logger

  @type error_data :: %{
          id: String.t(),
          type: String.t(),
          message: String.t(),
          status_code: integer() | nil,
          timestamp: DateTime.t(),
          endpoint: String.t(),
          method: String.t(),
          context: map()
        }

  @type error_analysis :: %{
          error_id: String.t(),
          category: String.t(),
          severity: :low | :medium | :high | :critical,
          root_cause: String.t(),
          description: String.t(),
          recovery_suggestions: list(String.t()),
          related_docs: list(map()),
          code_examples: map(),
          troubleshooting_steps: list(String.t()),
          similar_errors: list(String.t()),
          auto_retry_recommended: boolean()
        }

  @doc """
  Analyzes an error and provides detailed debugging information.
  """
  @spec analyze_error(error_data()) :: error_analysis()
  def analyze_error(error) do
    category = categorize_error(error)
    severity = determine_severity(error, category)
    root_cause = identify_root_cause(error, category)

    %{
      error_id: error.id,
      category: category,
      severity: severity,
      root_cause: root_cause,
      description: generate_description(error, category),
      recovery_suggestions: generate_recovery_suggestions(error, category),
      related_docs: find_related_documentation(category),
      code_examples: generate_code_examples(error, category),
      troubleshooting_steps: generate_troubleshooting_steps(error, category),
      similar_errors: find_similar_errors(error, category),
      auto_retry_recommended: should_auto_retry(error, category)
    }
  end

  @doc """
  Categorizes error patterns and builds error knowledge base.
  """
  @spec build_error_patterns() :: map()
  def build_error_patterns do
    %{
      authentication: %{
        patterns: [
          ~r/401|unauthorized|invalid.*token|authentication.*failed/i,
          ~r/forbidden|access.*denied|permission.*denied/i,
          ~r/api.*key.*invalid|invalid.*credentials/i
        ],
        description: "Authentication and authorization errors",
        common_causes: [
          "Invalid or expired authentication token",
          "Missing or malformed API key",
          "Insufficient permissions for the requested resource",
          "Token not included in request headers"
        ]
      },
      network: %{
        patterns: [
          ~r/connection.*refused|connection.*timeout|network.*error/i,
          ~r/dns.*resolution|host.*not.*found|unable.*to.*connect/i,
          ~r/ssl.*error|certificate.*error|tls.*handshake/i
        ],
        description: "Network connectivity and infrastructure errors",
        common_causes: [
          "API service is down or unreachable",
          "Network connectivity issues",
          "DNS resolution problems",
          "SSL/TLS certificate issues",
          "Firewall blocking requests"
        ]
      },
      rate_limiting: %{
        patterns: [
          ~r/429|rate.*limit|too.*many.*requests/i,
          ~r/quota.*exceeded|throttled|backoff/i
        ],
        description: "Rate limiting and quota errors",
        common_causes: [
          "Too many requests in a short time period",
          "API quota exceeded",
          "Concurrent request limits reached",
          "Service throttling due to high load"
        ]
      },
      validation: %{
        patterns: [
          ~r/400|bad.*request|invalid.*parameter|validation.*error/i,
          ~r/required.*field|missing.*parameter|invalid.*format/i,
          ~r/422|unprocessable.*entity|schema.*validation/i
        ],
        description: "Request validation and parameter errors",
        common_causes: [
          "Missing required parameters",
          "Invalid parameter format or type",
          "Parameter values outside allowed range",
          "Malformed request body or headers"
        ]
      },
      service: %{
        patterns: [
          ~r/500|internal.*server.*error|service.*unavailable/i,
          ~r/502|bad.*gateway|upstream.*error/i,
          ~r/503|service.*temporarily.*unavailable/i,
          ~r/504|gateway.*timeout|upstream.*timeout/i
        ],
        description: "Server-side and service errors",
        common_causes: [
          "Internal server error",
          "Service temporarily unavailable",
          "Database or backend service issues",
          "API gateway or load balancer problems"
        ]
      },
      resource: %{
        patterns: [
          ~r/404|not.*found|resource.*not.*found/i,
          ~r/410|gone|resource.*no.*longer.*available/i
        ],
        description: "Resource not found or unavailable errors",
        common_causes: [
          "Requested resource does not exist",
          "Resource has been deleted or moved",
          "Incorrect endpoint URL or path",
          "Resource ID is invalid or malformed"
        ]
      }
    }
  end

  @doc """
  Extracts actionable insights from error patterns.
  """
  @spec extract_insights(list(error_data())) :: map()
  def extract_insights(errors) do
    _patterns = build_error_patterns()

    insights = %{
      total_errors: length(errors),
      error_by_category: count_by_category(errors),
      error_by_endpoint: count_by_endpoint(errors),
      error_by_status_code: count_by_status_code(errors),
      most_common_errors: find_most_common_errors(errors),
      error_trends: analyze_error_trends(errors),
      critical_issues: find_critical_issues(errors),
      recommendations: generate_global_recommendations(errors)
    }

    insights
  end

  # Private Functions

  @spec categorize_error(error_data()) :: String.t()
  defp categorize_error(error) do
    patterns = build_error_patterns()
    error_text = "#{error.message} #{error.status_code} #{error.type}"

    category =
      Enum.find(patterns, fn {_category, config} ->
        Enum.any?(config.patterns, &Regex.match?(&1, error_text))
      end)

    case category do
      {category_name, _} -> to_string(category_name)
      nil -> "unknown"
    end
  end

  @spec determine_severity(error_data(), String.t()) :: atom()
  defp determine_severity(error, category) do
    case {category, error.status_code} do
      {"authentication", _} -> :high
      {"service", code} when code >= 500 -> :critical
      {"network", _} -> :high
      {"rate_limiting", _} -> :medium
      {"validation", _} -> :low
      {"resource", 404} -> :low
      {"resource", 410} -> :medium
      {_, code} when code >= 500 -> :critical
      {_, code} when code >= 400 and code < 500 -> :medium
      _ -> :low
    end
  end

  @spec identify_root_cause(error_data(), String.t()) :: String.t()
  defp identify_root_cause(error, category) do
    case category do
      "authentication" ->
        cond do
          error.status_code == 401 -> "Invalid or expired authentication credentials"
          error.status_code == 403 -> "Insufficient permissions for the requested operation"
          String.contains?(error.message, "token") -> "Authentication token is invalid or malformed"
          String.contains?(error.message, "api.*key") -> "API key is missing or invalid"
          true -> "Authentication mechanism failure"
        end

      "network" ->
        cond do
          String.contains?(error.message, "connection refused") -> "API service is not accepting connections"
          String.contains?(error.message, "timeout") -> "Request timed out waiting for response"
          String.contains?(error.message, "dns") -> "DNS resolution failed for the API endpoint"
          String.contains?(error.message, "ssl") -> "SSL/TLS certificate verification failed"
          true -> "Network connectivity issue preventing request completion"
        end

      "rate_limiting" ->
        "API rate limits exceeded - too many requests in the allowed time window"

      "validation" ->
        cond do
          String.contains?(error.message, "required") -> "Required parameter is missing from the request"
          String.contains?(error.message, "invalid") -> "Parameter value does not meet validation requirements"
          String.contains?(error.message, "format") -> "Parameter format is incorrect for the expected data type"
          true -> "Request validation failed due to parameter issues"
        end

      "service" ->
        case error.status_code do
          500 -> "Internal server error occurred while processing the request"
          502 -> "API gateway or proxy encountered an error from upstream service"
          503 -> "API service is temporarily unavailable or overloaded"
          504 -> "Gateway timeout waiting for response from upstream service"
          _ -> "Server-side error occurred during request processing"
        end

      "resource" ->
        case error.status_code do
          404 -> "Requested resource does not exist at the specified endpoint"
          410 -> "Requested resource has been permanently removed"
          _ -> "Resource is not available or accessible"
        end

      _ ->
        "Unable to determine specific root cause from available error information"
    end
  end

  @spec generate_description(error_data(), String.t()) :: String.t()
  defp generate_description(error, category) do
    base_description =
      case category do
        "authentication" ->
          "This error occurs when the API request lacks proper authentication credentials or the provided credentials are invalid."

        "network" ->
          "This error indicates a problem with network connectivity between the client and the API server."

        "rate_limiting" ->
          "This error happens when your application exceeds the allowed number of API requests in a given time period."

        "validation" ->
          "This error occurs when the request parameters don't meet the API's validation requirements."

        "service" ->
          "This error indicates a problem on the server side that prevented the request from being processed successfully."

        "resource" ->
          "This error occurs when the requested resource cannot be found or is not accessible."

        _ ->
          "This is an unexpected error that requires further investigation."
      end

    "#{base_description} Error details: #{error.message} (Status: #{error.status_code || "Unknown"})"
  end

  @spec generate_recovery_suggestions(error_data(), String.t()) :: list(String.t())
  defp generate_recovery_suggestions(_error, category) do
    case category do
      "authentication" ->
        [
          "Verify that your authentication token or API key is correct and has not expired",
          "Check that the authentication header is properly formatted (e.g., 'Bearer <token>' or 'X-API-Key: <key>')",
          "Ensure your account has the necessary permissions for the requested operation",
          "If using OAuth, verify that the token has the required scopes",
          "Try re-authenticating to obtain a fresh token"
        ]

      "network" ->
        [
          "Check your internet connection and ensure the API endpoint is reachable",
          "Verify the API base URL is correct and the service is operational",
          "If behind a corporate firewall, ensure the API endpoints are whitelisted",
          "Try the request again after a short delay in case of temporary connectivity issues",
          "Check for any SSL/TLS certificate issues and ensure your client supports the required protocols"
        ]

      "rate_limiting" ->
        [
          "Implement exponential backoff and retry logic in your application",
          "Reduce the frequency of your API requests to stay within rate limits",
          "Consider implementing request queuing to spread requests over time",
          "Check your API plan limits and consider upgrading if necessary",
          "Use pagination and batch operations to reduce the total number of requests"
        ]

      "validation" ->
        [
          "Review the API documentation to ensure all required parameters are included",
          "Verify that parameter values match the expected format and data types",
          "Check for any special characters or encoding issues in your parameter values",
          "Validate your request payload against the API schema before sending",
          "Use the API's validation endpoints if available to test your parameters"
        ]

      "service" ->
        [
          "Retry the request after a short delay as the issue may be temporary",
          "Check the API status page or service health endpoint for known issues",
          "Implement circuit breaker patterns to avoid overwhelming a failing service",
          "Contact API support if the issue persists across multiple requests",
          "Consider implementing fallback mechanisms for critical operations"
        ]

      "resource" ->
        [
          "Verify the resource ID or endpoint path is correct",
          "Check if the resource has been moved to a different endpoint",
          "Ensure you have permissions to access the requested resource",
          "Try listing available resources to confirm the correct identifier",
          "Check the API documentation for any recent changes to resource endpoints"
        ]

      _ ->
        [
          "Review the complete error message and any additional context provided",
          "Check the API documentation for similar error scenarios",
          "Try simplifying the request to isolate the cause of the error",
          "Enable debug logging to capture more detailed error information",
          "Contact API support with the full error details if the issue persists"
        ]
    end
  end

  @spec find_related_documentation(String.t()) :: list(map())
  defp find_related_documentation(category) do
    case category do
      "authentication" ->
        [
          %{title: "Authentication Guide", url: "/docs/authentication", type: "guide"},
          %{title: "API Key Management", url: "/docs/api-keys", type: "tutorial"},
          %{title: "OAuth 2.0 Integration", url: "/docs/oauth", type: "reference"}
        ]

      "rate_limiting" ->
        [
          %{title: "Rate Limiting", url: "/docs/rate-limits", type: "reference"},
          %{title: "Best Practices for High-Volume Usage", url: "/docs/best-practices", type: "guide"},
          %{title: "Error Handling and Retries", url: "/docs/error-handling", type: "tutorial"}
        ]

      "validation" ->
        [
          %{title: "API Reference", url: "/docs/api", type: "reference"},
          %{title: "Request Validation", url: "/docs/validation", type: "guide"},
          %{title: "Parameter Formats", url: "/docs/parameters", type: "reference"}
        ]

      _ ->
        [
          %{title: "API Documentation", url: "/docs", type: "reference"},
          %{title: "Troubleshooting Guide", url: "/docs/troubleshooting", type: "guide"},
          %{title: "Error Codes Reference", url: "/docs/errors", type: "reference"}
        ]
    end
  end

  @spec generate_code_examples(error_data(), String.t()) :: map()
  defp generate_code_examples(_error, category) do
    case category do
      "authentication" ->
        %{
          correct_bearer_token: """
          // Correct Bearer token usage
          const client = new PrismaticClient({
            auth: {
              type: 'bearer',
              token: 'your-valid-token-here'
            }
          });
          """,
          correct_api_key: """
          // Correct API key usage
          const client = new PrismaticClient({
            auth: {
              type: 'apiKey',
              apiKey: 'pk_***REMOVED***'
            }
          });
          """
        }

      "rate_limiting" ->
        %{
          retry_with_backoff: """
          // Implement exponential backoff
          async function makeRequestWithRetry(client, maxRetries = 3) {
            for (let attempt = 0; attempt < maxRetries; attempt++) {
              try {
                return await client.request();
              } catch (error) {
                if (error.statusCode === 429 && attempt < maxRetries - 1) {
                  const delay = Math.pow(2, attempt) * 1000; // Exponential backoff
                  await new Promise(resolve => setTimeout(resolve, delay));
                  continue;
                }
                throw error;
              }
            }
          }
          """
        }

      "validation" ->
        %{
          parameter_validation: """
          // Validate parameters before sending
          const params = {
            query: 'domain:example.com',
            sources: ['osint', 'financial'],
            limit: 100
          };

          // Validate required fields
          if (!params.query) {
            throw new Error('Query parameter is required');
          }

          // Validate data types
          if (typeof params.limit !== 'number') {
            throw new Error('Limit must be a number');
          }
          """
        }

      _ ->
        %{
          basic_error_handling: """
          // Basic error handling pattern
          try {
            const result = await client.request();
            console.log('Success:', result);
          } catch (error) {
            console.error('Error:', error.message);
            console.error('Status:', error.statusCode);
            console.error('Details:', error.details);
          }
          """
        }
    end
  end

  @spec generate_troubleshooting_steps(error_data(), String.t()) :: list(String.t())
  defp generate_troubleshooting_steps(_error, category) do
    base_steps = [
      "Check the exact error message and status code",
      "Verify the API endpoint URL is correct",
      "Confirm your network connectivity",
      "Review the request parameters and headers"
    ]

    category_steps =
      case category do
        "authentication" ->
          [
            "Verify your API credentials are valid and not expired",
            "Test authentication with a simple API call",
            "Check the authentication header format",
            "Verify account permissions and access levels"
          ]

        "network" ->
          [
            "Test connectivity to the API endpoint using curl or ping",
            "Check for firewall or proxy restrictions",
            "Verify DNS resolution for the API domain",
            "Test from a different network if possible"
          ]

        "rate_limiting" ->
          [
            "Check your current rate limit status",
            "Review your recent request patterns",
            "Implement request throttling",
            "Consider upgrading your API plan if needed"
          ]

        _ ->
          [
            "Enable debug logging for more detailed error information",
            "Try the request with minimal parameters",
            "Check the API status page for known issues"
          ]
      end

    base_steps ++ category_steps
  end

  @spec find_similar_errors(error_data(), String.t()) :: list(String.t())
  defp find_similar_errors(_error, category) do
    case category do
      "authentication" -> ["401 Unauthorized", "403 Forbidden", "API Key Invalid", "Token Expired"]
      "network" -> ["Connection Timeout", "DNS Resolution Failed", "SSL Certificate Error"]
      "rate_limiting" -> ["429 Too Many Requests", "Quota Exceeded", "Rate Limit Exceeded"]
      "validation" -> ["400 Bad Request", "422 Unprocessable Entity", "Missing Required Parameter"]
      "service" -> ["500 Internal Server Error", "502 Bad Gateway", "503 Service Unavailable"]
      "resource" -> ["404 Not Found", "410 Gone", "Resource Deleted"]
      _ -> []
    end
  end

  @spec should_auto_retry(error_data(), String.t()) :: boolean()
  defp should_auto_retry(error, category) do
    case {category, error.status_code} do
      {"rate_limiting", _} -> true
      {"service", code} when code >= 500 -> true
      {"network", _} -> true
      _ -> false
    end
  end

  @spec count_by_category(list(error_data())) :: map()
  defp count_by_category(errors) do
    errors
    |> Enum.map(&categorize_error/1)
    |> Enum.frequencies()
  end

  @spec count_by_endpoint(list(error_data())) :: map()
  defp count_by_endpoint(errors) do
    errors
    |> Enum.map(& &1.endpoint)
    |> Enum.frequencies()
  end

  @spec count_by_status_code(list(error_data())) :: map()
  defp count_by_status_code(errors) do
    errors
    |> Enum.map(& &1.status_code)
    |> Enum.filter(&(&1 != nil))
    |> Enum.frequencies()
  end

  @spec find_most_common_errors(list(error_data())) :: list(map())
  defp find_most_common_errors(errors) do
    errors
    |> Enum.group_by(& &1.message)
    |> Enum.map(fn {message, error_list} ->
      %{message: message, count: length(error_list), latest: List.first(error_list).timestamp}
    end)
    |> Enum.sort_by(& &1.count, :desc)
    |> Enum.take(5)
  end

  @spec analyze_error_trends(list(error_data())) :: map()
  defp analyze_error_trends(errors) do
    now = DateTime.utc_now()
    one_hour_ago = DateTime.add(now, -3600, :second)

    recent_errors = Enum.filter(errors, &DateTime.after?(&1.timestamp, one_hour_ago))

    %{
      total_last_hour: length(recent_errors),
      trend: if(length(recent_errors) > length(errors) / 2, do: "increasing", else: "stable"),
      peak_error_time: find_peak_error_time(errors)
    }
  end

  @spec find_peak_error_time(list(error_data())) :: String.t()
  defp find_peak_error_time(errors) do
    errors
    |> Enum.group_by(&DateTime.to_time(&1.timestamp).hour)
    |> Enum.max_by(fn {_hour, error_list} -> length(error_list) end, fn -> {0, []} end)
    |> elem(0)
    |> case do
      hour when is_integer(hour) -> "#{hour}:00"
      _ -> "N/A"
    end
  end

  @spec find_critical_issues(list(error_data())) :: list(map())
  defp find_critical_issues(errors) do
    errors
    |> Enum.filter(fn error ->
      category = categorize_error(error)
      severity = determine_severity(error, category)
      severity in [:high, :critical]
    end)
    |> Enum.take(3)
    |> Enum.map(fn error ->
      %{
        type: error.type,
        message: error.message,
        endpoint: error.endpoint,
        timestamp: error.timestamp,
        severity: determine_severity(error, categorize_error(error))
      }
    end)
  end

  @spec generate_global_recommendations(list(error_data())) :: list(String.t())
  defp generate_global_recommendations(errors) do
    category_counts = count_by_category(errors)

    recommendations = []

    recommendations =
      if Map.get(category_counts, "authentication", 0) > 2 do
        ["Review and refresh your authentication credentials" | recommendations]
      else
        recommendations
      end

    recommendations =
      if Map.get(category_counts, "rate_limiting", 0) > 0 do
        ["Implement rate limiting and retry logic in your application" | recommendations]
      else
        recommendations
      end

    recommendations =
      if Map.get(category_counts, "validation", 0) > 1 do
        ["Add client-side validation to catch parameter errors early" | recommendations]
      else
        recommendations
      end

    recommendations =
      if length(errors) > 10 do
        ["Consider implementing comprehensive error handling and monitoring" | recommendations]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["Continue monitoring for error patterns and implement proactive error handling"]
    else
      recommendations
    end
  end
end
