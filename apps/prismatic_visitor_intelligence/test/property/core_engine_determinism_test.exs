defmodule PrismaticVisitorIntelligence.Property.CoreEngineDeterminismTest do
  @moduledoc """
  Property-based testing for CORE engine determinism.

  Uses StreamData to generate random inputs and verify:
  - Deterministic behavior with fixed seeds
  - Output consistency across runs
  - Valid output ranges and types
  - No crashes on random inputs
  """

  use ExUnit.Case
  use ExUnitProperties

  alias PrismaticVisitorIntelligence.Core.CoreOrchestrator

  @moduletag :property

  property "same seed always produces same output" do
    check all(
            seed <- integer(1..999_999),
            visitor <- visitor_generator(),
            max_runs: 100
          ) do
      # Run multiple times with same seed
      results =
        for _ <- 1..5 do
          :rand.seed(:exsss, {seed, seed, seed})
          CoreOrchestrator.process(visitor, mode: :core, seed: seed)
        end

      # All results should be identical
      first = hd(results)

      assert Enum.all?(tl(results), &(&1 == first)),
             "Non-deterministic output for seed #{seed}"
    end
  end

  property "different seeds produce different but valid outputs" do
    check all(
            visitor <- visitor_generator(),
            seeds <- list_of(integer(1..999_999), min_length: 5, max_length: 10),
            max_runs: 50
          ) do
      results =
        for seed <- seeds do
          :rand.seed(:exsss, {seed, seed, seed})
          CoreOrchestrator.process(visitor, mode: :core, seed: seed)
        end

      # All results should be valid
      for result <- results do
        assert_valid_result(result)
      end

      # At least some results should differ (unless visitor has no events)
      if visitor.events != [] do
        scores = Enum.map(results, & &1.score)
        unique_scores = Enum.uniq(scores)

        assert length(unique_scores) > 1 or length(seeds) < 3,
               "All seeds produced identical scores: #{inspect(scores)}"
      end
    end
  end

  property "LITE mode is deterministic with fixed seed" do
    check all(
            seed <- integer(1..999_999),
            visitor <- visitor_generator(),
            max_runs: 100
          ) do
      # Multiple runs with same seed
      results =
        for _ <- 1..3 do
          :rand.seed(:exsss, {seed, seed, seed})
          CoreOrchestrator.process(visitor, mode: :lite, seed: seed)
        end

      # All should be identical
      first = hd(results)
      assert Enum.all?(tl(results), &(&1 == first))
      assert first.mode == :lite
    end
  end

  property "CORE mode is deterministic with fixed seed" do
    check all(
            seed <- integer(1..999_999),
            visitor <- visitor_generator(),
            max_runs: 100
          ) do
      # Multiple runs with same seed
      results =
        for _ <- 1..3 do
          :rand.seed(:exsss, {seed, seed, seed})
          CoreOrchestrator.process(visitor, mode: :core, seed: seed)
        end

      # All should be identical including CORE components
      first = hd(results)

      assert Enum.all?(tl(results), fn result ->
               result == first and
                 result.distribution == first.distribution and
                 result.platform_gates == first.platform_gates and
                 result.counterfactuals == first.counterfactuals and
                 result.audience_resonance == first.audience_resonance and
                 result.epistemic == first.epistemic
             end)
    end
  end

  property "output values stay within valid ranges" do
    check all(
            visitor <- visitor_generator(),
            mode <- member_of([:lite, :core]),
            max_runs: 200
          ) do
      result = CoreOrchestrator.process(visitor, mode: mode)

      # Score range
      assert result.score >= 0 and result.score <= 100,
             "Score out of range: #{result.score}"

      # Confidence range
      assert result.confidence >= 0 and result.confidence <= 1,
             "Confidence out of range: #{result.confidence}"

      # Mode-specific checks
      if mode == :core do
        # Distribution parameters
        if result.distribution do
          assert result.distribution.beta_params.alpha > 0
          assert result.distribution.beta_params.beta > 0
        end

        # Platform gates
        if result.platform_gates do
          assert result.platform_gates.composite_score >= 0
          assert result.platform_gates.composite_score <= 100
        end

        # Epistemic confidence
        if result.epistemic do
          assert result.epistemic.confidence_level in [
                   :very_low,
                   :low,
                   :medium,
                   :high,
                   :very_high
                 ]
        end
      end
    end
  end

  property "never crashes on random valid input" do
    check all(visitor <- visitor_generator(), max_runs: 500) do
      # Should not raise
      result = CoreOrchestrator.process(visitor, mode: :core)
      assert is_map(result)
      assert Map.has_key?(result, :score)
    end
  end

  property "never crashes on random invalid input" do
    check all(malformed <- malformed_visitor_generator(), max_runs: 200) do
      # Should handle gracefully without crashing
      result = CoreOrchestrator.process(malformed, mode: :core)

      # Should either return error or fallback result
      assert is_map(result)
      assert Map.has_key?(result, :score) or Map.has_key?(result, :error)
    end
  end

  property "processing time is consistent for similar inputs" do
    check all(
            visitor <- visitor_generator(),
            mode <- member_of([:lite, :core]),
            max_runs: 50
          ) do
      # Run multiple times and measure
      times =
        for _ <- 1..10 do
          {time, _} =
            :timer.tc(fn ->
              CoreOrchestrator.process(visitor, mode: mode)
            end)

          # Convert to ms
          time / 1000.0
        end

      avg_time = Enum.sum(times) / length(times)
      std_dev = calculate_std_dev(times, avg_time)

      # Standard deviation should be low (consistent performance)
      # Allow higher variance for CORE mode
      max_std_dev = if mode == :core, do: 10.0, else: 5.0

      assert std_dev < max_std_dev,
             "Performance variance too high for #{mode}: std_dev=#{std_dev}ms"
    end
  end

  property "concurrent processing maintains determinism" do
    check all(
            visitors <- list_of(visitor_generator(), min_length: 5, max_length: 20),
            seed <- integer(1..999_999),
            max_runs: 30
          ) do
      # Process concurrently with same seeds
      results1 =
        visitors
        |> Task.async_stream(
          fn visitor ->
            :rand.seed(:exsss, {seed, seed, seed})
            CoreOrchestrator.process(visitor, mode: :core, seed: seed)
          end,
          max_concurrency: 5
        )
        |> Enum.map(fn {:ok, result} -> result end)

      # Process again concurrently
      results2 =
        visitors
        |> Task.async_stream(
          fn visitor ->
            :rand.seed(:exsss, {seed, seed, seed})
            CoreOrchestrator.process(visitor, mode: :core, seed: seed)
          end,
          max_concurrency: 5
        )
        |> Enum.map(fn {:ok, result} -> result end)

      # Results should be identical despite concurrent execution
      assert results1 == results2
    end
  end

  property "incremental events produce monotonic scores" do
    check all(
            base_visitor <- simple_visitor_generator(),
            event_count <- integer(1..20),
            max_runs: 50
          ) do
      # Build visitors with increasing event counts
      visitors =
        for i <- 1..event_count do
          events =
            for j <- 1..i do
              %{type: "pageview", url: "/page#{j}", timestamp: DateTime.utc_now()}
            end

          Map.put(base_visitor, :events, events)
        end

      # Process all visitors
      results = Enum.map(visitors, &CoreOrchestrator.process(&1, mode: :lite))
      scores = Enum.map(results, & &1.score)

      # Scores should generally increase (or stay same) with more events
      # Allow for some variation but trend should be upward
      score_pairs = Enum.zip(scores, tl(scores))
      decreases = Enum.count(score_pairs, fn {s1, s2} -> s2 < s1 - 5 end)

      # Less than 20% significant decreases
      assert decreases < length(score_pairs) * 0.2,
             "Non-monotonic score progression: #{inspect(scores)}"
    end
  end

  # Generators for property tests
  defp visitor_generator do
    gen all(
          id <- string(:alphanumeric, min_length: 1, max_length: 20),
          ip <- ip_generator(),
          user_agent <- user_agent_generator(),
          events <- list_of(event_generator(), max_length: 50),
          session_id <- string(:alphanumeric, min_length: 5, max_length: 15)
        ) do
      %{
        id: id,
        ip: ip,
        user_agent: user_agent,
        events: events,
        session_id: session_id,
        timestamp: DateTime.utc_now()
      }
    end
  end

  defp simple_visitor_generator do
    gen all(id <- string(:alphanumeric, min_length: 1, max_length: 20)) do
      %{
        id: id,
        ip: "192.168.1.1",
        user_agent: "Test Browser",
        events: [],
        timestamp: DateTime.utc_now()
      }
    end
  end

  defp event_generator do
    gen all(
          type <- member_of(["pageview", "click", "scroll", "form", "input"]),
          url <- url_generator(),
          element <- string(:alphanumeric, min_length: 0, max_length: 20),
          timestamp <- timestamp_generator()
        ) do
      base = %{type: type, timestamp: timestamp}

      case type do
        "pageview" -> Map.put(base, :url, url)
        "click" -> Map.put(base, :element, element)
        "form" -> Map.merge(base, %{form: element, action: "submit"})
        _ -> base
      end
    end
  end

  defp malformed_visitor_generator do
    one_of([
      # Missing required fields
      gen all(id <- string(:alphanumeric)) do
        %{id: id}
      end,

      # Wrong types
      gen all(id <- integer()) do
        %{id: id, events: "not a list"}
      end,

      # Nil values
      constant(%{id: nil, events: nil}),

      # Empty map
      constant(%{}),

      # Events with wrong structure
      gen all(id <- string(:alphanumeric)) do
        %{id: id, events: [nil, "string", 123, %{wrong: "structure"}]}
      end,

      # Deeply nested invalid structure
      gen all(id <- string(:alphanumeric)) do
        %{
          id: id,
          events: [%{type: %{nested: %{invalid: nil}}}],
          metadata: %{deep: %{deeper: %{invalid: true}}}
        }
      end
    ])
  end

  defp ip_generator do
    gen all(
          a <- integer(1..254),
          b <- integer(0..255),
          c <- integer(0..255),
          d <- integer(1..254)
        ) do
      "#{a}.#{b}.#{c}.#{d}"
    end
  end

  defp user_agent_generator do
    member_of([
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/91.0",
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) Safari/14.1.2",
      "Mozilla/5.0 (X11; Linux x86_64) Firefox/89.0",
      "Mozilla/5.0 (compatible; Bot/1.0)",
      "Custom User Agent String"
    ])
  end

  defp url_generator do
    gen all(
          path <- member_of(["/", "/about", "/products", "/pricing", "/contact", "/demo"]),
          query <- one_of([constant(""), constant("?ref=test"), constant("?utm_source=google")])
        ) do
      path <> query
    end
  end

  defp timestamp_generator do
    gen all(
          days_ago <- integer(0..30),
          hours <- integer(0..23),
          minutes <- integer(0..59)
        ) do
      DateTime.utc_now()
      |> DateTime.add(-days_ago * 24 * 60 * 60)
      |> DateTime.add(-hours * 60 * 60)
      |> DateTime.add(-minutes * 60)
    end
  end

  # Helper to assert valid result structure
  defp assert_valid_result(result) do
    assert is_map(result)
    assert is_atom(result.mode)
    assert is_number(result.score)
    assert is_number(result.confidence)
    assert is_list(result.signals)
    assert is_binary(result.visitor_id)
    assert %DateTime{} = result.timestamp
  end

  # Helper to calculate standard deviation
  defp calculate_std_dev(values, mean) do
    variance =
      values
      |> Enum.map(fn v -> :math.pow(v - mean, 2) end)
      |> Enum.sum()
      |> Kernel./(length(values))

    :math.sqrt(variance)
  end
end
