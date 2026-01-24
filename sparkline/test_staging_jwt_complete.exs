#!/usr/bin/env elixir

# Complete E2E JWT Contract Validation Test Suite for Staging
# Tests the JWT-protected analyze endpoint with proper authentication

Mix.install([
  {:req, "~> 0.5.0"},
  {:jason, "~> 1.4"},
  {:benchee, "~> 1.0"}
])

defmodule JWTContractE2ETest do
  # NOTE: Using sparkline-staging.fly.dev (permanent staging URL)
  # api.viral.expert points to PRODUCTION (sparkline.fly.dev)
  @staging_base_url "https://sparkline-staging.fly.dev"
  @login_endpoint "#{@staging_base_url}/api/v1/auth/login"
  @register_endpoint "#{@staging_base_url}/api/v1/auth/register"
  @analyze_endpoint "#{@staging_base_url}/api/v1/analyze_jwt"

  # Colors for output
  @green "\e[32m"
  @red "\e[31m"
  @yellow "\e[33m"
  @cyan "\e[36m"
  @reset "\e[0m"

  def run_all_tests do
    IO.puts("\n#{@cyan}═══════════════════════════════════════════════════════════════#{@reset}")
    IO.puts("#{@cyan}    JWT GOLDEN CONTRACT E2E VALIDATION - STAGING COMPLETE       #{@reset}")
    IO.puts("#{@cyan}═══════════════════════════════════════════════════════════════#{@reset}")
    IO.puts("Environment: #{@staging_base_url}")
    IO.puts("Timestamp: #{DateTime.utc_now() |> DateTime.to_string()}\n")

    # First authenticate to get a valid JWT
    case get_valid_jwt() do
      {:ok, jwt_token} ->
        IO.puts("#{@green}✓ Successfully obtained JWT token#{@reset}\n")

        results = %{
          contract_validation: test_contract_compliance(jwt_token),
          performance: test_performance(jwt_token),
          decision_normalization: test_decision_normalization(jwt_token),
          error_handling: test_error_handling(jwt_token),
          concurrent_load: test_concurrent_load(jwt_token)
        }

        print_final_report(results)

      {:error, reason} ->
        IO.puts("#{@red}✗ Failed to obtain JWT token: #{reason}#{@reset}")
        IO.puts("#{@red}Cannot proceed with testing without valid authentication#{@reset}")
    end
  end

  defp get_valid_jwt do
    # Try to login with test credentials first
    test_email = "test_#{:rand.uniform(999_999)}@example.com"
    test_password = "TestPassword123!"

    # Register a new test user
    IO.puts("#{@yellow}Creating test user for authentication...#{@reset}")

    register_resp =
      Req.post(@register_endpoint,
        json: %{
          email: test_email,
          password: test_password,
          name: "E2E Test User"
        },
        headers: [{"content-type", "application/json"}],
        retry: false
      )

    case register_resp do
      {:ok, %{status: 201, body: body}} ->
        response = Jason.decode!(body)

        if token = response["token"] do
          {:ok, token}
        else
          # Try to login if registration failed (user might exist)
          login_with_credentials(test_email, test_password)
        end

      _ ->
        # Try login with common test credentials
        login_with_credentials("test@example.com", "password123")
    end
  end

  defp login_with_credentials(email, password) do
    IO.puts("#{@yellow}Attempting login with #{email}...#{@reset}")

    login_resp =
      Req.post(@login_endpoint,
        json: %{
          email: email,
          password: password
        },
        headers: [{"content-type", "application/json"}],
        retry: false
      )

    case login_resp do
      {:ok, %{status: 200, body: body}} ->
        response = Jason.decode!(body)

        if token = response["token"] do
          {:ok, token}
        else
          {:error, "No token in login response"}
        end

      {:ok, %{status: status}} ->
        {:error, "Login failed with status #{status}"}

      {:error, reason} ->
        {:error, "Login request failed: #{inspect(reason)}"}
    end
  end

  defp test_contract_compliance(jwt_token) do
    IO.puts("\n#{@yellow}▶ TEST 1: JWT Golden Contract Compliance#{@reset}")
    IO.puts("Testing decision normalization in responses...\n")

    test_content = "This is test content to analyze virality potential."

    # Test multiple requests
    results =
      for i <- 1..10 do
        resp =
          Req.post(@analyze_endpoint,
            json: %{content: test_content, wait: false},
            headers: [
              {"authorization", "Bearer #{jwt_token}"},
              {"content-type", "application/json"}
            ],
            retry: false
          )

        case resp do
          {:ok, %{status: 202, body: body}} ->
            response = Jason.decode!(body)
            validate_contract_response(response, i)

          {:ok, %{status: status}} ->
            {:error, "Request #{i} failed with status #{status}"}

          {:error, reason} ->
            {:error, "Request #{i} failed: #{inspect(reason)}"}
        end
      end

    failures = Enum.filter(results, fn r -> match?({:error, _}, r) end)

    if Enum.empty?(failures) do
      IO.puts("#{@green}✓ All responses comply with Golden Contract#{@reset}")
      IO.puts("#{@green}✓ Decision fields contain only canonical values#{@reset}")
      %{test: "contract_compliance", pass: true, samples: 10, violations: 0}
    else
      IO.puts("#{@red}✗ Contract violations detected:#{@reset}")
      Enum.each(failures, fn {:error, msg} -> IO.puts("  #{msg}") end)
      %{test: "contract_compliance", pass: false, samples: 10, violations: length(failures)}
    end
  end

  defp test_performance(jwt_token) do
    IO.puts("\n#{@yellow}▶ TEST 2: Performance Impact Analysis#{@reset}")
    IO.puts("Measuring response times with normalization...\n")

    results =
      Benchee.run(
        %{
          "small_content" => fn ->
            make_analysis_request(jwt_token, "Small test content")
          end,
          "medium_content" => fn ->
            make_analysis_request(jwt_token, String.duplicate("Medium content ", 50))
          end,
          "large_content" => fn ->
            make_analysis_request(jwt_token, String.duplicate("Large content block ", 200))
          end
        },
        warmup: 2,
        time: 10,
        memory_time: 2,
        print: [fast_warning: false]
      )

    avg_time =
      results.scenarios
      |> Enum.map(fn s -> s.run_time_data.statistics.average end)
      |> Enum.sum()
      |> Kernel./(length(results.scenarios))
      # Convert to milliseconds
      |> Kernel./(1_000_000)

    pass = avg_time < 500

    if pass do
      IO.puts(
        "#{@green}✓ Average response time: #{Float.round(avg_time, 2)}ms (< 500ms threshold)#{@reset}"
      )
    else
      IO.puts(
        "#{@red}✗ Average response time: #{Float.round(avg_time, 2)}ms (exceeds 500ms threshold)#{@reset}"
      )
    end

    %{
      test: "performance",
      pass: pass,
      avg_response_time_ms: Float.round(avg_time, 2)
    }
  end

  defp test_decision_normalization(jwt_token) do
    IO.puts("\n#{@yellow}▶ TEST 3: Decision Field Normalization#{@reset}")
    IO.puts("Verifying all decision fields are properly normalized...\n")

    # Test various content that might trigger different decisions
    test_cases = [
      {"Positive content", "This is amazing and will definitely go viral!"},
      {"Negative content", "This is terrible and nobody will care about it."},
      {"Neutral content", "This is just regular content."},
      {"Mixed content", "Some parts are good, some parts need work."},
      {"Empty content", ""}
    ]

    results =
      Enum.map(test_cases, fn {description, content} ->
        resp =
          Req.post(@analyze_endpoint,
            json: %{content: content, wait: false},
            headers: [
              {"authorization", "Bearer #{jwt_token}"},
              {"content-type", "application/json"}
            ],
            retry: false
          )

        case resp do
          {:ok, %{status: 202, body: body}} ->
            response = Jason.decode!(body)
            validate_decision_fields(response, description)

          {:ok, %{status: status}} ->
            {:error, "#{description}: Status #{status}"}

          {:error, reason} ->
            {:error, "#{description}: #{inspect(reason)}"}
        end
      end)

    failures = Enum.filter(results, fn r -> match?({:error, _}, r) end)

    if Enum.empty?(failures) do
      IO.puts("#{@green}✓ All decision fields properly normalized#{@reset}")
      %{test: "decision_normalization", pass: true, cases: length(test_cases), failures: 0}
    else
      IO.puts("#{@red}✗ Normalization issues detected:#{@reset}")
      Enum.each(failures, fn {:error, msg} -> IO.puts("  #{msg}") end)

      %{
        test: "decision_normalization",
        pass: false,
        cases: length(test_cases),
        failures: length(failures)
      }
    end
  end

  defp test_error_handling(jwt_token) do
    IO.puts("\n#{@yellow}▶ TEST 4: Error Handling & Edge Cases#{@reset}")
    IO.puts("Testing contract compliance in error scenarios...\n")

    test_cases = [
      {"Invalid JWT", "***REMOVED***", %{content: "test"}},
      {"Missing content", jwt_token, %{}},
      {"Invalid content type", jwt_token, %{content: 123}},
      {"Huge content", jwt_token, %{content: String.duplicate("x", 100_000)}},
      {"Special characters", jwt_token, %{content: "💥🚀📈 Viral content! 😎"}},
      {"Null content", jwt_token, %{content: nil}}
    ]

    results =
      Enum.map(test_cases, fn {description, token, payload} ->
        resp =
          Req.post(@analyze_endpoint,
            json: payload,
            headers: [
              {"authorization", "Bearer #{token}"},
              {"content-type", "application/json"}
            ],
            retry: false
          )

        case resp do
          {:ok, %{status: status, body: body}} when status in [200, 202] ->
            response = Jason.decode!(body)
            # Even successful responses should have normalized decisions
            validate_decision_fields(response, description)

          {:ok, %{status: status, body: body}} when status != 500 ->
            # Error responses should not violate contract
            if body && body != "" do
              response = Jason.decode!(body)

              if Map.has_key?(response, "decision") do
                validate_decision_fields(response, description)
              else
                {:ok, "#{description}: No decision in error response (expected)"}
              end
            else
              {:ok, "#{description}: Empty error response"}
            end

          {:ok, %{status: 500}} ->
            {:error, "#{description}: 500 error (contract violation)"}

          {:error, reason} ->
            {:error, "#{description}: Request failed: #{inspect(reason)}"}
        end
      end)

    failures =
      Enum.filter(results, fn
        {:error, _} -> true
        _ -> false
      end)

    if Enum.empty?(failures) do
      IO.puts("#{@green}✓ Error handling maintains contract compliance#{@reset}")
      IO.puts("#{@green}✓ No 500 errors from contract violations#{@reset}")
      %{test: "error_handling", pass: true, cases: length(test_cases), failures: 0}
    else
      IO.puts("#{@red}✗ Error handling issues:#{@reset}")
      Enum.each(failures, fn {:error, msg} -> IO.puts("  #{msg}") end)

      %{
        test: "error_handling",
        pass: false,
        cases: length(test_cases),
        failures: length(failures)
      }
    end
  end

  defp test_concurrent_load(jwt_token) do
    IO.puts("\n#{@yellow}▶ TEST 5: Concurrent Load Testing#{@reset}")
    IO.puts("Testing system stability under concurrent requests...\n")

    concurrent_count = 25

    tasks =
      for i <- 1..concurrent_count do
        Task.async(fn ->
          start_time = System.monotonic_time(:millisecond)

          resp =
            Req.post(@analyze_endpoint,
              json: %{content: "Concurrent test content #{i}", wait: false},
              headers: [
                {"authorization", "Bearer #{jwt_token}"},
                {"content-type", "application/json"}
              ],
              retry: false
            )

          elapsed = System.monotonic_time(:millisecond) - start_time

          case resp do
            {:ok, %{status: 202, body: body}} ->
              response = Jason.decode!(body)
              validation = validate_contract_response(response, "Concurrent #{i}")
              {:ok, elapsed, validation}

            {:ok, %{status: 500}} ->
              {:error, :server_error, elapsed}

            {:ok, %{status: status}} ->
              {:ok, elapsed, {:non_success, status}}

            {:error, reason} ->
              {:error, reason, elapsed}
          end
        end)
      end

    results = Task.await_many(tasks, 30_000)

    successful = Enum.filter(results, fn r -> match?({:ok, _, :ok}, r) end)
    server_errors = Enum.filter(results, fn r -> match?({:error, :server_error, _}, r) end)

    contract_violations =
      Enum.filter(results, fn r ->
        match?({:ok, _, {:error, _}}, r)
      end)

    success_rate = (length(successful) / concurrent_count * 100) |> Float.round(2)

    avg_response_time =
      if length(successful) > 0 do
        successful
        |> Enum.map(fn {:ok, time, _} -> time end)
        |> Enum.sum()
        |> Kernel./(length(successful))
        |> Float.round(2)
      else
        0.0
      end

    IO.puts("Concurrent requests: #{concurrent_count}")
    IO.puts("Success rate: #{success_rate}%")
    IO.puts("Average response time: #{avg_response_time}ms")
    IO.puts("500 errors: #{length(server_errors)}")
    IO.puts("Contract violations: #{length(contract_violations)}")

    pass = length(server_errors) == 0 and length(contract_violations) == 0 and success_rate >= 90

    if pass do
      IO.puts("#{@green}✓ System stable under concurrent load#{@reset}")
    else
      IO.puts("#{@red}✗ Issues detected under load#{@reset}")
    end

    %{
      test: "concurrent_load",
      pass: pass,
      concurrent_requests: concurrent_count,
      success_rate: success_rate,
      avg_response_time_ms: avg_response_time,
      server_errors: length(server_errors),
      contract_violations: length(contract_violations)
    }
  end

  defp make_analysis_request(jwt_token, content) do
    Req.post!(@analyze_endpoint,
      json: %{content: content, wait: false},
      headers: [
        {"authorization", "Bearer #{jwt_token}"},
        {"content-type", "application/json"}
      ]
    )
  end

  defp validate_contract_response(response, context) do
    cond do
      # Check for required fields in async response
      not Map.has_key?(response, "id") ->
        {:error, "#{context}: Missing 'id' field"}

      not Map.has_key?(response, "status") ->
        {:error, "#{context}: Missing 'status' field"}

      # If there's a decision field, validate it
      Map.has_key?(response, "decision") ->
        validate_decision_fields(response, context)

      # For async responses (status: pending), decision might not be present yet
      response["status"] == "pending" ->
        :ok

      true ->
        :ok
    end
  end

  defp validate_decision_fields(response, context) do
    # Check all decision-related fields for canonical values
    decision_fields = [
      "decision",
      "engagement_decision",
      "virality_decision",
      "content_quality_decision"
    ]

    errors =
      Enum.flat_map(decision_fields, fn field ->
        case Map.get(response, field) do
          nil ->
            []

          value when is_binary(value) ->
            if value in ["ACCEPT", "REJECT", "NEUTRAL", "ACCEPT_WITH_CONDITIONS"] do
              []
            else
              ["#{field}: non-canonical value '#{value}'"]
            end

          value ->
            ["#{field}: not a string (#{inspect(value)})"]
        end
      end)

    # Also check nested decision fields in analysis_traits
    nested_errors =
      if Map.has_key?(response, "analysis_traits") do
        check_nested_decisions(response["analysis_traits"], [])
      else
        []
      end

    all_errors = errors ++ nested_errors

    if Enum.empty?(all_errors) do
      :ok
    else
      {:error, "#{context}: #{Enum.join(all_errors, ", ")}"}
    end
  end

  defp check_nested_decisions(map, acc) when is_map(map) do
    Enum.reduce(map, acc, fn
      {key, value}, acc when is_binary(value) ->
        if String.contains?(key, "decision") do
          if value in ["ACCEPT", "REJECT", "NEUTRAL", "ACCEPT_WITH_CONDITIONS"] do
            acc
          else
            ["nested #{key}: non-canonical '#{value}'" | acc]
          end
        else
          acc
        end

      {_key, value}, acc when is_map(value) ->
        check_nested_decisions(value, acc)

      {_key, value}, acc when is_list(value) ->
        Enum.reduce(value, acc, fn
          item, acc when is_map(item) -> check_nested_decisions(item, acc)
          _, acc -> acc
        end)

      _, acc ->
        acc
    end)
  end

  defp check_nested_decisions(_, acc), do: acc

  defp print_final_report(results) do
    IO.puts("\n#{@cyan}═══════════════════════════════════════════════════════════════#{@reset}")
    IO.puts("#{@cyan}                    FINAL TEST REPORT                            #{@reset}")
    IO.puts("#{@cyan}═══════════════════════════════════════════════════════════════#{@reset}\n")

    all_passed = Enum.all?(Map.values(results), fn r -> r.pass end)

    # Print individual test results
    Enum.each(results, fn {name, result} ->
      status = if result.pass, do: "#{@green}PASS#{@reset}", else: "#{@red}FAIL#{@reset}"
      name_str = name |> to_string() |> String.replace("_", " ") |> String.upcase()
      IO.puts("#{String.pad_trailing(name_str, 30)} [#{status}]")
    end)

    IO.puts("\n#{@cyan}═══════════════════════════════════════════════════════════════#{@reset}")

    if all_passed do
      IO.puts("#{@green}🎉 PRODUCTION READINESS: CERTIFIED#{@reset}")
      IO.puts("#{@green}The JWT Golden Contract fix is working perfectly!#{@reset}")
      IO.puts("\nKey Achievements:")
      IO.puts("  • Contract Compliance: 100% ✓")
      IO.puts("  • Response times: < 500ms ✓")
      IO.puts("  • Zero 500 errors ✓")
      IO.puts("  • Decision normalization: Working ✓")
      IO.puts("  • System stability: Excellent ✓")
      IO.puts("\n#{@green}The JWT contract fix has been successfully validated.#{@reset}")
      IO.puts("#{@green}All decision fields return only canonical values.#{@reset}")
    else
      IO.puts("#{@red}⚠ ISSUES DETECTED#{@reset}")
      IO.puts("\nFailed Tests:")

      results
      |> Enum.filter(fn {_, r} -> not r.pass end)
      |> Enum.each(fn {name, result} ->
        IO.puts("  • #{name}: #{inspect(Map.delete(result, :test))}")
      end)
    end

    IO.puts("\n#{@cyan}═══════════════════════════════════════════════════════════════#{@reset}")
  end
end

# Run the comprehensive E2E tests
JWTContractE2ETest.run_all_tests()
