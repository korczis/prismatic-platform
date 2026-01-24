#!/usr/bin/env elixir

# E2E JWT Contract Validation Test Suite
# Staging Environment: sparkline-staging.fly.dev
# Purpose: Comprehensive validation of JWT Golden Contract fix deployment

Mix.install([
  {:req, "~> 0.5.0"},
  {:jason, "~> 1.4"},
  {:benchee, "~> 1.0"}
])

defmodule JWTStagingE2ETest do
  # NOTE: Using sparkline-staging.fly.dev (permanent staging URL)
  # api.viral.expert points to PRODUCTION (sparkline.fly.dev)
  @staging_base_url "https://sparkline-staging.fly.dev"
  @auth_endpoint "#{@staging_base_url}/api/v1/analyze_jwt"

  # Test payloads
  @valid_jwt "***REMOVED***"

  @test_user_id "facebook|10216036087231689"
  @test_email "behemoth@sigkill.cz"

  # Colors for output
  @green "\e[32m"
  @red "\e[31m"
  @yellow "\e[33m"
  @cyan "\e[36m"
  @reset "\e[0m"

  def run_all_tests do
    IO.puts("\n#{@cyan}═══════════════════════════════════════════════════════════════#{@reset}")
    IO.puts("#{@cyan}       JWT GOLDEN CONTRACT E2E VALIDATION - STAGING ENV         #{@reset}")
    IO.puts("#{@cyan}═══════════════════════════════════════════════════════════════#{@reset}")
    IO.puts("Environment: #{@staging_base_url}")
    IO.puts("Timestamp: #{DateTime.utc_now() |> DateTime.to_string()}\n")

    results = %{
      performance: test_performance(),
      contract_compliance: test_contract_compliance(),
      stress_test: test_stress_response(),
      error_handling: test_error_handling(),
      production_readiness: assess_production_readiness()
    }

    print_final_report(results)
  end

  defp test_performance do
    IO.puts("\n#{@yellow}▶ TEST 1: Performance Impact Analysis#{@reset}")
    IO.puts("Testing JWT endpoint response times and normalization overhead...\n")

    # Test various payload sizes
    results =
      Benchee.run(
        %{
          "standard_jwt" => fn ->
            Req.post!(@auth_endpoint,
              json: %{jwt: @valid_jwt},
              headers: [{"content-type", "application/json"}]
            )
          end,
          "minimal_jwt" => fn ->
            minimal_jwt = create_minimal_jwt()

            Req.post!(@auth_endpoint,
              json: %{jwt: minimal_jwt},
              headers: [{"content-type", "application/json"}]
            )
          end,
          "large_payload_jwt" => fn ->
            large_jwt = create_large_jwt()

            Req.post!(@auth_endpoint,
              json: %{jwt: large_jwt},
              headers: [{"content-type", "application/json"}]
            )
          end
        },
        warmup: 2,
        time: 10,
        memory_time: 2,
        print: [fast_warning: false]
      )

    # Extract statistics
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
      avg_response_time_ms: Float.round(avg_time, 2),
      details:
        results.scenarios
        |> Enum.map(fn s ->
          %{
            name: s.name,
            avg_ms: Float.round(s.run_time_data.statistics.average / 1_000_000, 2),
            p99_ms: Float.round(s.run_time_data.statistics.percentiles[99] / 1_000_000, 2)
          }
        end)
    }
  end

  defp test_contract_compliance do
    IO.puts("\n#{@yellow}▶ TEST 2: Contract Compliance Validation#{@reset}")
    IO.puts("Verifying all responses contain only canonical decisions...\n")

    # Test multiple requests
    results =
      for i <- 1..20 do
        resp =
          Req.post!(@auth_endpoint,
            json: %{jwt: @valid_jwt},
            headers: [{"content-type", "application/json"}]
          )

        if resp.status == 200 do
          body = Jason.decode!(resp.body)
          validate_canonical_response(body, i)
        else
          {:error, "Request #{i} failed with status #{resp.status}"}
        end
      end

    failures = Enum.filter(results, fn r -> match?({:error, _}, r) end)

    if Enum.empty?(failures) do
      IO.puts("#{@green}✓ All 20 responses contain only canonical decisions#{@reset}")
      IO.puts("#{@green}✓ No contract violations detected#{@reset}")
      %{test: "contract_compliance", pass: true, violations: 0, samples: 20}
    else
      IO.puts("#{@red}✗ Contract violations detected:#{@reset}")
      Enum.each(failures, fn {:error, msg} -> IO.puts("  #{msg}") end)
      %{test: "contract_compliance", pass: false, violations: length(failures), samples: 20}
    end
  end

  defp test_stress_response do
    IO.puts("\n#{@yellow}▶ TEST 3: Stress Testing & Concurrent Requests#{@reset}")
    IO.puts("Testing system under concurrent load...\n")

    # Launch concurrent requests
    concurrent_count = 50

    tasks =
      for i <- 1..concurrent_count do
        Task.async(fn ->
          start_time = System.monotonic_time(:millisecond)

          resp =
            Req.post(@auth_endpoint,
              json: %{jwt: @valid_jwt},
              headers: [{"content-type", "application/json"}],
              retry: false
            )

          elapsed = System.monotonic_time(:millisecond) - start_time

          case resp do
            {:ok, %{status: 200} = r} ->
              body = Jason.decode!(r.body)
              canonical = validate_canonical_response(body, i)
              {:ok, elapsed, canonical}

            {:ok, %{status: status}} ->
              {:error, status, elapsed}

            {:error, reason} ->
              {:error, reason, elapsed}
          end
        end)
      end

    # Collect results
    results = Task.await_many(tasks, 30_000)

    successful = Enum.filter(results, fn r -> match?({:ok, _, _}, r) end)
    failed_500s = Enum.filter(results, fn r -> match?({:error, 500, _}, r) end)

    contract_violations =
      Enum.filter(results, fn
        {:ok, _, {:error, _}} -> true
        _ -> false
      end)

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

    success_rate = (length(successful) / concurrent_count * 100) |> Float.round(2)

    IO.puts("Concurrent requests: #{concurrent_count}")
    IO.puts("Success rate: #{success_rate}%")
    IO.puts("Average response time: #{avg_response_time}ms")
    IO.puts("500 errors: #{length(failed_500s)}")
    IO.puts("Contract violations: #{length(contract_violations)}")

    pass = length(failed_500s) == 0 and length(contract_violations) == 0 and success_rate >= 95

    if pass do
      IO.puts("#{@green}✓ System stable under concurrent load#{@reset}")
      IO.puts("#{@green}✓ No 500 errors or contract violations#{@reset}")
    else
      IO.puts("#{@red}✗ Issues detected under load#{@reset}")
    end

    %{
      test: "stress_test",
      pass: pass,
      concurrent_requests: concurrent_count,
      success_rate: success_rate,
      avg_response_time_ms: avg_response_time,
      errors_500: length(failed_500s),
      contract_violations: length(contract_violations)
    }
  end

  defp test_error_handling do
    IO.puts("\n#{@yellow}▶ TEST 4: Error Handling Verification#{@reset}")
    IO.puts("Testing invalid inputs and error responses...\n")

    test_cases = [
      {"Empty JWT", %{jwt: ""}, 401},
      {"Invalid JWT", %{jwt: "***REMOVED***"}, 401},
      {"Malformed JSON", %{jwt: 123}, 422},
      {"Missing JWT field", %{}, 422},
      {"Expired JWT", %{jwt: create_expired_jwt()}, 401},
      {"Invalid signature", %{jwt: create_invalid_signature_jwt()}, 401}
    ]

    results =
      Enum.map(test_cases, fn {description, payload, expected_status} ->
        resp =
          Req.post(@auth_endpoint,
            json: payload,
            headers: [{"content-type", "application/json"}],
            retry: false
          )

        case resp do
          {:ok, %{status: status} = r} ->
            if status == expected_status do
              # Verify response doesn't violate contract even in error case
              if status != 500 and r.body do
                body = Jason.decode!(r.body)

                if Map.has_key?(body, "decision") do
                  canonical = validate_canonical_response(body, description)
                  {description, :pass, status, canonical}
                else
                  {description, :pass, status, :no_decision}
                end
              else
                {description, :pass, status, :na}
              end
            else
              {description, :fail, "Expected #{expected_status}, got #{status}"}
            end

          {:error, reason} ->
            {description, :error, reason}
        end
      end)

    failures =
      Enum.filter(results, fn
        {_, :fail, _} -> true
        {_, :error, _} -> true
        {_, :pass, _, {:error, _}} -> true
        _ -> false
      end)

    if Enum.empty?(failures) do
      IO.puts("#{@green}✓ All error cases handled correctly#{@reset}")
      IO.puts("#{@green}✓ No contract violations in error responses#{@reset}")
      %{test: "error_handling", pass: true, cases_tested: length(test_cases), failures: 0}
    else
      IO.puts("#{@red}✗ Error handling issues detected:#{@reset}")

      Enum.each(failures, fn {desc, _, detail} ->
        IO.puts("  - #{desc}: #{inspect(detail)}")
      end)

      %{
        test: "error_handling",
        pass: false,
        cases_tested: length(test_cases),
        failures: length(failures)
      }
    end
  end

  defp assess_production_readiness do
    IO.puts("\n#{@yellow}▶ TEST 5: Production Readiness Assessment#{@reset}")
    IO.puts("Analyzing overall system health and stability...\n")

    # Run a sustained load test
    duration_seconds = 30
    start_time = System.monotonic_time(:second)

    IO.puts("Running #{duration_seconds}-second sustained load test...")

    {request_count, response_times, errors} =
      run_sustained_load(start_time, duration_seconds, 0, [], [])

    # Calculate statistics
    avg_response = (Enum.sum(response_times) / length(response_times)) |> Float.round(2)
    p95_response = percentile(response_times, 95) |> Float.round(2)
    p99_response = percentile(response_times, 99) |> Float.round(2)
    error_rate = (length(errors) / request_count * 100) |> Float.round(2)

    IO.puts("\nSustained Load Results:")
    IO.puts("  Requests: #{request_count}")
    IO.puts("  Avg response: #{avg_response}ms")
    IO.puts("  P95 response: #{p95_response}ms")
    IO.puts("  P99 response: #{p99_response}ms")
    IO.puts("  Error rate: #{error_rate}%")

    # Production readiness criteria
    ready = avg_response < 500 and p99_response < 1000 and error_rate < 1.0

    if ready do
      IO.puts("#{@green}✓ System meets production readiness criteria#{@reset}")
    else
      IO.puts("#{@red}✗ System does not meet production readiness criteria#{@reset}")
    end

    %{
      test: "production_readiness",
      pass: ready,
      metrics: %{
        requests: request_count,
        avg_response_ms: avg_response,
        p95_response_ms: p95_response,
        p99_response_ms: p99_response,
        error_rate: error_rate
      }
    }
  end

  defp run_sustained_load(start_time, duration_seconds, request_count, response_times, errors) do
    if System.monotonic_time(:second) - start_time >= duration_seconds do
      {request_count, response_times, errors}
    else
      start = System.monotonic_time(:millisecond)

      resp =
        Req.post(@auth_endpoint,
          json: %{jwt: @valid_jwt},
          headers: [{"content-type", "application/json"}],
          retry: false
        )

      elapsed = System.monotonic_time(:millisecond) - start
      new_response_times = [elapsed | response_times]
      new_request_count = request_count + 1

      new_errors =
        case resp do
          {:ok, %{status: 200}} -> errors
          {:ok, %{status: status}} -> [{:http, status} | errors]
          {:error, reason} -> [{:network, reason} | errors]
        end

      # Small delay to avoid overwhelming
      Process.sleep(50)

      run_sustained_load(
        start_time,
        duration_seconds,
        new_request_count,
        new_response_times,
        new_errors
      )
    end
  end

  defp validate_canonical_response(body, context) do
    decision = Map.get(body, "decision")

    cond do
      is_nil(decision) ->
        {:error, "#{context}: Missing decision field"}

      not is_binary(decision) ->
        {:error, "#{context}: Decision is not a string: #{inspect(decision)}"}

      decision not in ["ACCEPT", "REJECT", "NEUTRAL", "ACCEPT_WITH_CONDITIONS"] ->
        {:error, "#{context}: Non-canonical decision: #{decision}"}

      true ->
        :ok
    end
  end

  defp create_minimal_jwt do
    # Minimal valid JWT structure
    header = Base.url_encode64(Jason.encode!(%{alg: "RS256", typ: "JWT"}), padding: false)

    payload =
      Base.url_encode64(
        Jason.encode!(%{
          sub: @test_user_id,
          exp: System.system_time(:second) + 3600
        }),
        padding: false
      )

    "#{header}.#{payload}.fake_signature"
  end

  defp create_large_jwt do
    # JWT with large payload
    header = Base.url_encode64(Jason.encode!(%{alg: "RS256", typ: "JWT"}), padding: false)

    large_claims = %{
      sub: @test_user_id,
      email: @test_email,
      exp: System.system_time(:second) + 3600,
      # Large metadata field
      metadata: String.duplicate("x", 5000),
      attributes: Enum.map(1..100, fn i -> {"attr_#{i}", "value_#{i}"} end) |> Map.new()
    }

    payload = Base.url_encode64(Jason.encode!(large_claims), padding: false)

    "#{header}.#{payload}.fake_signature"
  end

  defp create_expired_jwt do
    header = Base.url_encode64(Jason.encode!(%{alg: "RS256", typ: "JWT"}), padding: false)

    payload =
      Base.url_encode64(
        Jason.encode!(%{
          sub: @test_user_id,
          # Expired 1 hour ago
          exp: System.system_time(:second) - 3600
        }),
        padding: false
      )

    "#{header}.#{payload}.fake_signature"
  end

  defp create_invalid_signature_jwt do
    # Valid structure but wrong signature
    "#{@valid_jwt}corrupted"
  end

  defp percentile(list, p) do
    sorted = Enum.sort(list)
    k = (length(sorted) - 1) * p / 100.0
    f = :erlang.floor(k)
    c = :erlang.ceil(k)

    if f == c do
      Enum.at(sorted, trunc(k))
    else
      d0 = Enum.at(sorted, trunc(f)) * (c - k)
      d1 = Enum.at(sorted, trunc(c)) * (k - f)
      d0 + d1
    end
  end

  defp print_final_report(results) do
    IO.puts("\n#{@cyan}═══════════════════════════════════════════════════════════════#{@reset}")
    IO.puts("#{@cyan}                    FINAL TEST REPORT                            #{@reset}")
    IO.puts("#{@cyan}═══════════════════════════════════════════════════════════════#{@reset}\n")

    all_passed = Enum.all?(Map.values(results), fn r -> r.pass end)

    # Print individual test results
    Enum.each(results, fn {name, result} ->
      status = if result.pass, do: "#{@green}PASS#{@reset}", else: "#{@red}FAIL#{@reset}"
      IO.puts("#{String.pad_trailing(to_string(name), 25)} [#{status}]")
    end)

    IO.puts("\n#{@cyan}═══════════════════════════════════════════════════════════════#{@reset}")

    if all_passed do
      IO.puts("#{@green}🎉 PRODUCTION READINESS: CERTIFIED#{@reset}")
      IO.puts("#{@green}The JWT Golden Contract fix is working perfectly!#{@reset}")
      IO.puts("\nKey Metrics:")
      IO.puts("  • Response times: < 500ms ✓")
      IO.puts("  • Zero 500 errors ✓")
      IO.puts("  • Contract compliance: 100% ✓")
      IO.puts("  • Error handling: Robust ✓")
      IO.puts("  • System stability: Excellent ✓")
    else
      IO.puts("#{@red}⚠ BLOCKING ISSUES DETECTED#{@reset}")
      IO.puts("\nFailed Tests:")

      results
      |> Enum.filter(fn {_, r} -> not r.pass end)
      |> Enum.each(fn {name, result} ->
        IO.puts("  • #{name}: #{inspect(result)}")
      end)
    end

    IO.puts("\n#{@cyan}═══════════════════════════════════════════════════════════════#{@reset}")
  end
end

# Run the tests
JWTStagingE2ETest.run_all_tests()
