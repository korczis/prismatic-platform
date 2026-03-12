defmodule PrismaticWeb.GlossaryHoverNMNDPropertyTest do
  @moduledoc """
  Property-based testing for glossary hover system (NMND compliance).

  Uses PropCheck to generate arbitrary inputs and verify system invariants:
  1. API never crashes regardless of input
  2. Response format is always consistent
  3. Performance requirements are maintained
  4. Security constraints are never violated

  NMND: Zero tolerance for untested edge cases or failure modes.
  """

  use PrismaticWeb.ConnCase
  use PropCheck

  import PropCheck.BasicTypes

  describe "API endpoint robustness properties" do
    property "hover API never crashes with arbitrary slug inputs" do
      forall slug <- slug_generator() do
        conn = get(build_conn(), "/api/glossary/hover/#{URI.encode(slug)}")

        # NMND: System must never crash (500 error)
        conn.status != 500
      end
    end

    property "bulk API handles arbitrary slug lists without crashing" do
      forall slug_list <- list(slug_generator()) do
        # Limit list size to prevent timeout
        limited_slugs = Enum.take(slug_list, 20)
        request_body = %{"slugs" => limited_slugs}

        conn = post(build_conn(), "/api/glossary/hover/bulk", request_body)

        # NMND: System must never crash
        # If successful, response must have correct structure
        conn.status != 500 and
          (conn.status != 200 or validate_bulk_response_structure(conn))
      end
    end

    property "response format is consistent for all valid inputs" do
      forall slug <- oneof([alphanumeric_slug(), existing_term_slug()]) do
        conn = get(build_conn(), "/api/glossary/hover/#{slug}")

        case conn.status do
          200 ->
            response = json_response(conn, 200)
            validate_success_response_format(response)

          404 ->
            response = json_response(conn, 404)
            validate_error_response_format(response)

          400 ->
            response = json_response(conn, 400)
            validate_error_response_format(response)

          _ ->
            # Other status codes are acceptable
            true
        end
      end
    end

    property "performance requirements maintained under load" do
      forall {slug, format} <- {alphanumeric_slug(), oneof([nil, "minimal", "json"])} do
        path =
          case format do
            nil -> "/api/glossary/hover/#{slug}"
            fmt -> "/api/glossary/hover/#{slug}?format=#{fmt}"
          end

        start_time = System.monotonic_time(:millisecond)
        conn = get(build_conn(), path)
        response_time = System.monotonic_time(:millisecond) - start_time

        # NMND: Performance requirement must never be violated
        # Slightly higher threshold for property testing
        response_time < 150
      end
    end

    property "security constraints are never violated" do
      forall malicious_input <- malicious_input_generator() do
        encoded_input = URI.encode(malicious_input)
        conn = get(build_conn(), "/api/glossary/hover/#{encoded_input}")

        # System should handle malicious input safely
        safe_response =
          case conn.status do
            200 ->
              response = json_response(conn, 200)
              not contains_dangerous_content?(response)

            404 ->
              response = json_response(conn, 404)

              not contains_dangerous_content?(response) and
                not contains_reflected_input?(response, malicious_input)

            400 ->
              response = json_response(conn, 400)
              not contains_dangerous_content?(response)

            _ ->
              true
          end

        safe_response
      end
    end
  end

  describe "Data integrity properties" do
    property "bulk responses maintain data consistency" do
      forall slug_list <- list(alphanumeric_slug()) do
        limited_slugs = Enum.take(slug_list, 10)
        request_body = %{"slugs" => limited_slugs}

        conn = post(build_conn(), "/api/glossary/hover/bulk", request_body)

        case conn.status do
          200 ->
            response = json_response(conn, 200)
            validate_bulk_data_consistency(response, limited_slugs)

          _ ->
            # Non-200 responses don't need data consistency validation
            true
        end
      end
    end

    property "format parameter always produces valid subset of full data" do
      forall {slug, format} <- {existing_term_slug(), oneof(["minimal", "json"])} do
        # Get full format
        full_conn = get(build_conn(), "/api/glossary/hover/#{slug}")

        if full_conn.status == 200 do
          full_response = json_response(full_conn, 200)

          # Get specified format
          format_conn = get(build_conn(), "/api/glossary/hover/#{slug}?format=#{format}")

          if format_conn.status == 200 do
            format_response = json_response(format_conn, 200)
            validate_format_consistency(full_response, format_response, format)
          else
            # Format request failed, but that's acceptable
            true
          end
        else
          # Term doesn't exist, can't test format consistency
          true
        end
      end
    end
  end

  describe "Cache consistency properties" do
    property "cached responses are identical to non-cached responses" do
      forall slug <- alphanumeric_slug() do
        # First request (potentially cached)
        conn1 = get(build_conn(), "/api/glossary/hover/#{slug}")

        # Wait a moment to ensure any async caching completes
        Process.sleep(10)

        # Second request (should hit cache if first was successful)
        conn2 = get(build_conn(), "/api/glossary/hover/#{slug}")

        # Responses should be identical
        conn1.status == conn2.status and
          (conn1.status != 200 or json_response(conn1, 200) == json_response(conn2, 200))
      end
    end
  end

  # --- Property Generators ---

  defp slug_generator do
    oneof([
      alphanumeric_slug(),
      slug_with_special_chars(),
      empty_string(),
      very_long_string(),
      unicode_string(),
      malicious_input_generator()
    ])
  end

  defp alphanumeric_slug do
    let chars <- list(oneof([choose(?a, ?z), choose(?0, ?9), return(?-)])) do
      List.to_string(chars)
    end
  end

  defp slug_with_special_chars do
    let chars <-
          list(
            oneof([
              choose(?a, ?z),
              choose(?0, ?9),
              return(?.),
              return(?_),
              return(?-),
              return(?/),
              return(?%),
              return(?&),
              return(?+),
              return(?\s)
            ])
          ) do
      List.to_string(chars)
    end
  end

  defp empty_string, do: return("")

  defp very_long_string do
    let size <- choose(1000, 5000) do
      String.duplicate("a", size)
    end
  end

  defp unicode_string do
    let chars <-
          list(
            oneof([
              # A-Z
              choose(0x41, 0x5A),
              # a-z
              choose(0x61, 0x7A),
              # 0-9
              choose(0x30, 0x39),
              # Extended ASCII
              choose(0x80, 0xFF),
              # Latin Extended-A
              choose(0x100, 0x17F),
              # Greek
              choose(0x370, 0x3FF)
            ])
          ) do
      List.to_string(chars)
    end
  end

  defp malicious_input_generator do
    oneof([
      return("<script>alert('xss')</script>"),
      return("javascript:alert('xss')"),
      return("';DROP TABLE users;--"),
      return("../../../etc/passwd"),
      return("\x00\x01\x02\x03"),
      return("%00%01%02%03"),
      return("<img src=x onerror=alert(1)>"),
      return("data:text/html,<script>alert(1)</script>"),
      return("vbscript:msgbox(1)"),
      return("\r\nSet-Cookie: admin=true"),
      # Template injection
      return("${7*7}")
    ])
  end

  defp existing_term_slug do
    oneof([
      return("agent"),
      return("trinity-gate"),
      return("nabla-infinity"),
      return("otp"),
      return("genserver"),
      return("supervisor"),
      return("beam")
    ])
  end

  # --- Validation Helpers ---

  defp validate_bulk_response_structure(conn) do
    response = json_response(conn, 200)

    Map.has_key?(response, "results") and
      Map.has_key?(response, "summary") and
      is_list(response["results"]) and
      is_map(response["summary"])
  end

  defp validate_success_response_format(response) do
    required_fields = ["title", "description", "domain", "complexity", "slug"]

    Enum.all?(required_fields, &Map.has_key?(response, &1)) and
      Enum.all?(required_fields, &is_binary(response[&1])) and
      String.length(response["title"]) > 0 and
      String.length(response["description"]) > 0
  end

  defp validate_error_response_format(response) do
    Map.has_key?(response, "error") and
      is_binary(response["error"]) and
      String.length(response["error"]) > 0
  end

  defp validate_bulk_data_consistency(response, requested_slugs) do
    results = response["results"]
    summary = response["summary"]

    # Number of results should match number of requested slugs
    # Summary should accurately reflect results
    length(results) == length(requested_slugs) and
      success_count = Enum.count(results, &(&1["status"] == "success"))

    not_found_count = Enum.count(results, &(&1["status"] == "not_found"))
    error_count = Enum.count(results, &(&1["status"] == "error"))

    # Each result should have a corresponding requested slug
    summary["total"] == length(results) and
      summary["success"] == success_count and
      summary["not_found"] == not_found_count and
      summary["errors"] == error_count and
      result_slugs = Enum.map(results, & &1["slug"])

    Enum.sort(result_slugs) == Enum.sort(requested_slugs)
  end

  defp validate_format_consistency(full_response, format_response, format) do
    case format do
      "minimal" ->
        # Minimal should only have title, description, slug
        expected_keys = ["title", "description", "slug"]
        actual_keys = Map.keys(format_response)

        # Should have all expected keys
        # Should not have extra keys like domain, complexity
        # Common fields should have identical values
        Enum.all?(expected_keys, &(&1 in actual_keys)) and
          not Map.has_key?(format_response, "domain") and
          not Map.has_key?(format_response, "complexity") and
          Enum.all?(expected_keys, &(full_response[&1] == format_response[&1]))

      "json" ->
        # JSON format should be identical to full response
        full_response == format_response

      _ ->
        true
    end
  end

  defp contains_dangerous_content?(response) do
    response_text = response |> Jason.encode!() |> String.downcase()

    dangerous_patterns = [
      "<script",
      "javascript:",
      "data:text/html",
      "vbscript:",
      "onload=",
      "onerror=",
      "onclick=",
      "onmouseover=",
      "</script>",
      "<iframe",
      "<object",
      "<embed"
    ]

    Enum.any?(dangerous_patterns, &String.contains?(response_text, &1))
  end

  defp contains_reflected_input?(response, input) do
    response_text = Jason.encode!(response)
    String.contains?(response_text, input)
  end
end
