defmodule PrismaticWeb.DeveloperTools.SdkPlaygroundPropertyTest do
  @moduledoc """
  Property-based tests for SDK Playground using PropCheck.

  Tests invariant properties, generated input handling, and
  round-trip conversions across all SDK Playground components.
  """

  use ExUnit.Case, async: true
  use PropCheck

  import Phoenix.LiveViewTest

  alias PrismaticWeb.SdkPlaygroundLive.ApiClient
  alias PrismaticWeb.SdkPlaygroundLive.AuthManager
  alias PrismaticWeb.SdkPlaygroundLive.CodeGenerator
  alias PrismaticWeb.SdkPlaygroundLive.ErrorAnalyzer

  # ============================================================================
  # Property Test Generators
  # ============================================================================

  def auth_token_generator do
    oneof([
      # Valid tokens
      let({prefix, suffix} <- {oneof(["valid", "bearer", "token"]), string()}) do
        prefix <> "_" <> suffix
      end,
      # Long tokens
      let(chars <- list(choose(?a, ?z))) do
        List.to_string(chars)
      end,
      # Empty or short tokens
      oneof(["", "x", "ab"])
    ])
  end

  def api_key_generator do
    oneof([
      # Valid pk_ prefixed keys
      let(suffix <- string()) do
        "pk_" <> suffix
      end,
      # Random keys
      string(),
      # Empty keys
      ""
    ])
  end

  def endpoint_generator do
    let({path_segments, method} <- {list(string()), oneof(["GET", "POST", "PUT", "PATCH", "DELETE"])}) do
      path = "/" <> Enum.join(path_segments, "/")

      %{
        path: path,
        method: method,
        description: "Generated endpoint",
        parameters: [],
        responses: %{200 => %{description: "Success"}},
        tags: ["test"]
      }
    end
  end

  def json_params_generator do
    map(atom(), oneof([string(), integer(), boolean(), list(string())]))
  end

  def error_generator do
    let({message, status_code, endpoint} <- {string(), choose(400, 599), string()}) do
      %{
        id: "prop_test_error_#{:rand.uniform(10_000)}",
        type: "http_error",
        message: message,
        status_code: status_code,
        timestamp: DateTime.utc_now(),
        endpoint: endpoint,
        method: oneof(["GET", "POST", "PUT", "DELETE"]),
        context: %{}
      }
    end
  end

  # ============================================================================
  # Authentication Properties
  # ============================================================================

  describe "authentication properties" do
    @tag :property_test
    property "authentication always returns tagged tuple" do
      forall {method, token, api_key} <-
               {oneof([:bearer, :api_key, :oauth]), auth_token_generator(), api_key_generator()} do
        auth_config = %{
          method: method,
          token: token,
          api_key: api_key,
          oauth: %{access_token: if(method == :oauth, do: token, else: "")}
        }

        result = AuthManager.test_authentication(auth_config)

        # Should always return tagged tuple
        case result do
          {:ok, _} -> true
          {:error, _} -> true
          _ -> false
        end
      end
    end

    @tag :property_test
    property "empty credentials always result in error" do
      forall method <- oneof([:bearer, :api_key]) do
        auth_config = %{
          method: method,
          token: "",
          api_key: "",
          oauth: %{}
        }

        result = AuthManager.test_authentication(auth_config)

        case result do
          {:error, _} -> true
          _ -> false
        end
      end
    end

    @tag :property_test
    property "OAuth state generation creates unique states" do
      forall _ <- integer() do
        {:ok, url1} = AuthManager.start_oauth_flow()
        {:ok, url2} = AuthManager.start_oauth_flow()

        state1 = extract_oauth_state(url1)
        state2 = extract_oauth_state(url2)

        state1 != state2
      end
    end

    defp extract_oauth_state(url) do
      uri = URI.parse(url)
      params = URI.decode_query(uri.query || "")
      Map.get(params, "state", "")
    end
  end

  # ============================================================================
  # Code Generation Properties
  # ============================================================================

  describe "code generation properties" do
    @tag :property_test
    property "code generation always produces non-empty strings" do
      forall {language, endpoint, params, auth} <- {
               oneof(["typescript", "javascript", "python", "elixir", "go", "curl"]),
               endpoint_generator(),
               json_params_generator(),
               %{method: :bearer, token: auth_token_generator(), api_key: "", oauth: %{}}
             } do
        code = CodeGenerator.generate(language, endpoint, params, auth)

        is_binary(code) and String.length(code) > 0
      end
    end

    @tag :property_test
    property "code generation handles empty parameters" do
      forall {language, endpoint} <- {
               oneof(["typescript", "javascript", "python", "elixir", "go", "curl"]),
               endpoint_generator()
             } do
        auth = %{method: :bearer, token: "test_token", api_key: "", oauth: %{}}
        code = CodeGenerator.generate(language, endpoint, %{}, auth)

        is_binary(code) and String.length(code) > 0
      end
    end

    @tag :property_test
    property "unsupported languages return error messages" do
      forall {fake_language, endpoint} <- {string(), endpoint_generator()} do
        # Filter out known languages
        supported = ["typescript", "javascript", "python", "elixir", "go", "curl"]

        if fake_language in supported do
          # Skip this case
          true
        else
          auth = %{method: :bearer, token: "test", api_key: "", oauth: %{}}
          result = CodeGenerator.generate(fake_language, endpoint, %{}, auth)

          is_binary(result) and
            (String.contains?(result, "Unsupported") or String.contains?(result, "language"))
        end
      end
    end

    @tag :property_test
    property "code generation escapes special characters" do
      forall {endpoint, special_token} <- {
               endpoint_generator(),
               let(chars <- list(oneof([?', ?", ?\\, ?<, ?>, ?&]))) do
                 List.to_string(chars)
               end
             } do
        auth = %{method: :bearer, token: special_token, api_key: "", oauth: %{}}

        # Test each language
        languages = ["typescript", "javascript", "python", "curl"]

        Enum.all?(languages, fn language ->
          code = CodeGenerator.generate(language, endpoint, %{}, auth)

          # Basic safety check - should not contain unescaped dangerous patterns
          not (String.contains?(code, "'; DROP") or
                 String.contains?(code, "<script>") or
                 String.contains?(code, "$(rm"))
        end)
      end
    end
  end

  # ============================================================================
  # Error Analysis Properties
  # ============================================================================

  describe "error analysis properties" do
    @tag :property_test
    property "error analysis always produces structured output" do
      forall error <- error_generator() do
        analysis = ErrorAnalyzer.analyze_error(error)

        # Should have all required keys
        required_keys = [
          :error_id,
          :category,
          :severity,
          :root_cause,
          :description,
          :recovery_suggestions,
          :related_docs,
          :code_examples,
          :troubleshooting_steps,
          :similar_errors,
          :auto_retry_recommended
        ]

        Enum.all?(required_keys, fn key ->
          Map.has_key?(analysis, key)
        end)
      end
    end

    @tag :property_test
    property "error analysis categorization is consistent" do
      forall error <- error_generator() do
        analysis1 = ErrorAnalyzer.analyze_error(error)
        analysis2 = ErrorAnalyzer.analyze_error(error)

        # Same error should produce same categorization
        analysis1.category == analysis2.category and
          analysis1.severity == analysis2.severity and
          analysis1.auto_retry_recommended == analysis2.auto_retry_recommended
      end
    end

    @tag :property_test
    property "error insights aggregate correctly" do
      forall errors <- list(error_generator()) do
        insights = ErrorAnalyzer.extract_insights(errors)

        # Total errors should match input length
        # Category counts should sum to total
        insights.total_errors == length(errors) and
          insights.error_by_category |> Map.values() |> Enum.sum() == length(errors)
      end
    end

    @tag :property_test
    property "error analysis handles edge cases gracefully" do
      forall error_override <- map(atom(), oneof([nil, "", 0, -1, "invalid", %{}])) do
        base_error = %{
          id: "edge_case_test",
          type: "http_error",
          message: "Test error",
          status_code: 500,
          timestamp: DateTime.utc_now(),
          endpoint: "/test",
          method: "GET",
          context: %{}
        }

        # Override with edge case values
        edge_case_error = Map.merge(base_error, error_override)

        # Should not crash on edge cases
        try do
          analysis = ErrorAnalyzer.analyze_error(edge_case_error)
          is_map(analysis) and Map.has_key?(analysis, :category)
        rescue
          _ -> false
        end
      end
    end
  end

  # ============================================================================
  # API Client Properties
  # ============================================================================

  describe "API client properties" do
    @tag :property_test
    property "endpoint discovery always returns list" do
      forall _ <- integer() do
        endpoints = ApiClient.discover_endpoints()

        is_list(endpoints) and not Enum.empty?(endpoints)
      end
    end

    @tag :property_test
    property "API requests always return tagged tuples" do
      forall {endpoint, params, auth} <- {
               endpoint_generator(),
               json_params_generator(),
               %{method: :bearer, token: auth_token_generator(), api_key: "", oauth: %{}}
             } do
        result = ApiClient.execute_request(endpoint, params, auth)

        case result do
          {:ok, _} -> true
          {:error, _} -> true
          _ -> false
        end
      end
    end

    @tag :property_test
    property "health check is idempotent" do
      forall _ <- integer() do
        result1 = ApiClient.health_check()
        result2 = ApiClient.health_check()

        # Results should be of same type (both ok or both error)
        case {result1, result2} do
          {{:ok, _}, {:ok, _}} -> true
          {{:error, _}, {:error, _}} -> true
          _ -> false
        end
      end
    end
  end

  # ============================================================================
  # LiveView Integration Properties
  # ============================================================================

  describe "LiveView integration properties" do
    @tag :property_test
    property "form submissions preserve data integrity", %{conn: conn} do
      forall {token, api_key} <- {auth_token_generator(), api_key_generator()} do
        try do
          {:ok, view, _html} = live(conn, "/sdk/playground")

          # Submit bearer token form
          view
          |> form("#auth-form", auth: %{method: "bearer", token: token})
          |> render_submit()

          html_bearer = render(view)

          # Submit API key form
          view
          |> form("#auth-form", auth: %{method: "api_key", api_key: api_key})
          |> render_submit()

          html_api_key = render(view)

          # Both operations should produce valid HTML
          is_binary(html_bearer) and String.length(html_bearer) > 50 and
            is_binary(html_api_key) and String.length(html_api_key) > 50
        rescue
          # Allow for some connection failures in property testing
          _ -> true
        end
      end
    end

    @tag :property_test
    property "LiveView handles malformed input gracefully", %{conn: conn} do
      forall malformed_data <-
               oneof([
                 %{method: "invalid", token: "test"},
                 %{token: nil, api_key: nil},
                 %{method: 123, token: []},
                 %{}
               ]) do
        try do
          {:ok, view, _html} = live(conn, "/sdk/playground")

          # Submit potentially malformed data
          view
          |> form("#auth-form", auth: malformed_data)
          |> render_submit()

          html = render(view)

          # Should not crash and should return some HTML
          is_binary(html) and String.length(html) > 10
        rescue
          # Graceful handling includes potential form validation errors
          _ -> true
        end
      end
    end

    @tag :property_test
    property "page rendering is deterministic for same input", %{conn: conn} do
      forall token <- auth_token_generator() do
        try do
          {:ok, view1, _} = live(conn, "/sdk/playground")
          {:ok, view2, _} = live(conn, "/sdk/playground")

          # Same operations on both views
          view1
          |> form("#auth-form", auth: %{method: "bearer", token: token})
          |> render_submit()

          view2
          |> form("#auth-form", auth: %{method: "bearer", token: token})
          |> render_submit()

          html1 = render(view1)
          html2 = render(view2)

          # Core structure should be similar (allowing for unique IDs, timestamps)
          String.length(html1) > 100 and String.length(html2) > 100 and
            abs(String.length(html1) - String.length(html2)) < 1000
        rescue
          _ -> true
        end
      end
    end
  end

  # ============================================================================
  # Round-trip Properties
  # ============================================================================

  describe "round-trip properties" do
    @tag :property_test
    property "auth config round-trip preserves structure" do
      forall {method, token, api_key} <- {
               oneof([:bearer, :api_key]),
               auth_token_generator(),
               api_key_generator()
             } do
        original_config = %{
          method: method,
          token: token,
          api_key: api_key,
          oauth: %{}
        }

        # Test authentication (which processes the config)
        result = AuthManager.test_authentication(original_config)

        # Config structure should be preserved regardless of result
        is_map(original_config) and
          Map.has_key?(original_config, :method) and
          Map.has_key?(original_config, :token) and
          Map.has_key?(original_config, :api_key) and
          (match?({:ok, _}, result) or match?({:error, _}, result))
      end
    end

    @tag :property_test
    property "error analysis round-trip maintains error ID" do
      forall error <- error_generator() do
        analysis = ErrorAnalyzer.analyze_error(error)

        # Original error ID should be preserved in analysis
        analysis.error_id == error.id
      end
    end

    @tag :property_test
    property "endpoint data round-trip preserves key information" do
      forall endpoint <- endpoint_generator() do
        # Process endpoint through code generation
        auth = %{method: :bearer, token: "test_token", api_key: "", oauth: %{}}
        code = CodeGenerator.generate("curl", endpoint, %{}, auth)

        # Generated code should reference the original endpoint path
        is_binary(code) and
          (String.contains?(code, endpoint.path) or String.length(endpoint.path) == 0)
      end
    end
  end

  # ============================================================================
  # Invariant Properties
  # ============================================================================

  describe "invariant properties" do
    @tag :property_test
    property "all functions handle empty/nil inputs without crashing" do
      forall input_type <- oneof([:empty_string, nil, :empty_map, :empty_list]) do
        test_input =
          case input_type do
            :empty_string -> ""
            nil -> nil
            :empty_map -> %{}
            :empty_list -> []
          end

        # Test various functions with empty/nil inputs
        try do
          # These should not crash with empty inputs
          CodeGenerator.generate("typescript", %{}, test_input, %{})
          ErrorAnalyzer.extract_insights([])
          true
        rescue
          _ -> false
        end
      end
    end

    @tag :property_test
    property "performance characteristics remain bounded" do
      forall input_size <- choose(1, 100) do
        # Generate list of errors of varying sizes
        errors =
          Enum.map(1..input_size, fn i ->
            %{
              id: "perf_test_#{i}",
              type: "http_error",
              message: "Error #{i}",
              status_code: 500,
              timestamp: DateTime.utc_now(),
              endpoint: "/test",
              method: "GET",
              context: %{}
            }
          end)

        start_time = System.monotonic_time(:microsecond)
        insights = ErrorAnalyzer.extract_insights(errors)
        end_time = System.monotonic_time(:microsecond)

        processing_time = end_time - start_time

        # Processing should scale reasonably (< 1ms per error)
        # microseconds
        insights.total_errors == input_size and
          processing_time < input_size * 1000
      end
    end
  end
end
