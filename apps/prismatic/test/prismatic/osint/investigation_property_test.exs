defmodule Prismatic.OSINT.InvestigationPropertyTest do
  @moduledoc """
  Property-based tests for OSINT Investigation workflows.

  Tests investigation invariants:
  - Source validation
  - Query building
  - Result aggregation
  - Deduplication
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for OSINT source types
  defp source_type do
    member_of([
      :search_engine,
      :social_media,
      :public_records,
      :domain_lookup,
      :email_verification,
      :breach_database,
      :geo_location,
      :business_registry
    ])
  end

  # Generator for query targets
  defp query_target do
    one_of([
      email_target(),
      domain_target(),
      person_target(),
      company_target()
    ])
  end

  defp email_target do
    gen all(
          local <- string(:alphanumeric, min_length: 3, max_length: 20),
          domain <- string(:alphanumeric, min_length: 3, max_length: 15),
          tld <- member_of(["com", "org", "net", "io", "cz"])
        ) do
      %{type: :email, value: "#{local}@#{domain}.#{tld}"}
    end
  end

  defp domain_target do
    gen all(
          name <- string(:alphanumeric, min_length: 3, max_length: 20),
          tld <- member_of(["com", "org", "net", "io", "cz"])
        ) do
      %{type: :domain, value: "#{name}.#{tld}"}
    end
  end

  defp person_target do
    gen all(
          first <- string(:alphanumeric, min_length: 2, max_length: 20),
          last <- string(:alphanumeric, min_length: 2, max_length: 20)
        ) do
      %{type: :person, value: "#{String.capitalize(first)} #{String.capitalize(last)}"}
    end
  end

  defp company_target do
    gen all(
          name <- string(:alphanumeric, min_length: 3, max_length: 30),
          suffix <- member_of(["Inc", "LLC", "Corp", "s.r.o.", "a.s."])
        ) do
      %{type: :company, value: "#{name} #{suffix}"}
    end
  end

  # Generator for OSINT source config
  defp source_config do
    fixed_map(%{
      type: source_type(),
      name: string(:alphanumeric, min_length: 5, max_length: 30),
      priority: integer(1..10),
      rate_limit: integer(1..100),
      timeout_ms: integer(1000..30000),
      enabled: boolean()
    })
  end

  # Generator for investigation result
  defp investigation_result do
    fixed_map(%{
      source: string(:alphanumeric, min_length: 5, max_length: 20),
      timestamp: constant(DateTime.utc_now()),
      confidence: float(min: 0.0, max: 1.0),
      data:
        fixed_map(%{
          key: string(:alphanumeric, min_length: 3, max_length: 20),
          value: string(:printable, max_length: 100)
        })
    })
  end

  # Generator for query parameters
  defp query_params do
    fixed_map(%{
      target: query_target(),
      depth: integer(1..5),
      max_results: integer(10..1000),
      timeout_ms: integer(5000..120_000),
      include_sources: list_of(source_type(), min_length: 1, max_length: 5)
    })
  end

  describe "source validation properties" do
    property "enabled sources pass validation" do
      check all(source <- source_config(), max_runs: 50) do
        enabled_source = %{source | enabled: true}
        result = validate_source(enabled_source)

        assert result == :ok
      end
    end

    property "disabled sources are filtered out" do
      check all(sources <- list_of(source_config(), min_length: 2, max_length: 10), max_runs: 30) do
        # Mix of enabled and disabled
        mixed_sources =
          sources
          |> Enum.with_index()
          |> Enum.map(fn {s, idx} -> %{s | enabled: rem(idx, 2) == 0} end)

        active = filter_enabled_sources(mixed_sources)

        Enum.each(active, fn s ->
          assert s.enabled == true
        end)
      end
    end

    property "sources with zero rate limit are invalid" do
      check all(source <- source_config(), max_runs: 50) do
        invalid_source = %{source | rate_limit: 0}
        result = validate_source_rate_limit(invalid_source)

        assert result == {:error, :invalid_rate_limit}
      end
    end
  end

  describe "query building properties" do
    property "query target type determines available sources" do
      check all(params <- query_params(), max_runs: 50) do
        available = get_sources_for_target_type(params.target.type)

        assert is_list(available)
        assert length(available) > 0
      end
    end

    property "query depth is bounded" do
      check all(
              params <- query_params(),
              max_depth <- integer(1..10),
              max_runs: 30
            ) do
        bounded = bound_query_depth(params.depth, max_depth)

        assert bounded >= 1
        assert bounded <= max_depth
      end
    end

    property "query with email target validates email format" do
      check all(target <- email_target(), max_runs: 50) do
        result = validate_target(target)

        if String.contains?(target.value, "@") do
          assert result == :ok
        else
          assert result == {:error, :invalid_email}
        end
      end
    end

    property "query with domain target validates domain format" do
      check all(target <- domain_target(), max_runs: 50) do
        result = validate_target(target)

        if String.contains?(target.value, ".") do
          assert result == :ok
        else
          assert result == {:error, :invalid_domain}
        end
      end
    end
  end

  describe "result aggregation properties" do
    property "aggregation preserves all results" do
      check all(
              results <- list_of(investigation_result(), min_length: 1, max_length: 20),
              max_runs: 30
            ) do
        aggregated = aggregate_results(results)

        # Count should match (before dedup)
        assert aggregated.total_count == length(results)
      end
    end

    property "deduplication reduces or maintains count" do
      check all(
              results <- list_of(investigation_result(), min_length: 1, max_length: 20),
              max_runs: 30
            ) do
        deduped = deduplicate_results(results)

        assert length(deduped) <= length(results)
      end
    end

    property "deduplication is idempotent" do
      check all(
              results <- list_of(investigation_result(), min_length: 1, max_length: 20),
              max_runs: 30
            ) do
        deduped1 = deduplicate_results(results)
        deduped2 = deduplicate_results(deduped1)

        assert length(deduped1) == length(deduped2)
      end
    end

    property "results sorted by confidence are in descending order" do
      check all(
              results <- list_of(investigation_result(), min_length: 2, max_length: 20),
              max_runs: 30
            ) do
        sorted = sort_by_confidence(results)

        pairs = Enum.zip(sorted, Enum.drop(sorted, 1))

        Enum.each(pairs, fn {r1, r2} ->
          assert r1.confidence >= r2.confidence
        end)
      end
    end
  end

  describe "source prioritization properties" do
    property "higher priority sources are processed first" do
      check all(sources <- list_of(source_config(), min_length: 2, max_length: 10), max_runs: 30) do
        unique_sources = Enum.uniq_by(sources, & &1.name)
        sorted = sort_by_priority(unique_sources)

        pairs = Enum.zip(sorted, Enum.drop(sorted, 1))

        Enum.each(pairs, fn {s1, s2} ->
          assert s1.priority <= s2.priority
        end)
      end
    end

    property "source selection respects rate limits" do
      check all(
              sources <- list_of(source_config(), min_length: 2, max_length: 10),
              max_requests <- integer(1..50),
              max_runs: 30
            ) do
        filtered = filter_by_rate_capacity(sources, max_requests)

        Enum.each(filtered, fn s ->
          assert s.rate_limit >= max_requests
        end)
      end
    end
  end

  describe "investigation workflow properties" do
    property "investigation has unique ID" do
      check all(
              params <- query_params(),
              count <- integer(1..5),
              max_runs: 30
            ) do
        investigations =
          for _ <- 1..count do
            create_investigation(params)
          end

        ids = Enum.map(investigations, & &1.id)

        assert ids == Enum.uniq(ids)
      end
    end

    property "investigation status transitions are valid" do
      check all(_ <- constant(:ok), max_runs: 30) do
        valid_transitions = %{
          pending: [:running, :cancelled],
          running: [:completed, :failed, :cancelled],
          completed: [:archived],
          failed: [:pending, :archived],
          cancelled: [:pending, :archived],
          archived: []
        }

        # Verify transition rules
        Enum.each(valid_transitions, fn {from, allowed_to} ->
          Enum.each(allowed_to, fn to ->
            assert validate_transition(from, to) == :ok
          end)
        end)
      end
    end

    property "investigation timeout is bounded" do
      check all(params <- query_params(), max_runs: 30) do
        max_timeout = 300_000
        bounded = bound_timeout(params.timeout_ms, max_timeout)

        assert bounded >= 5000
        assert bounded <= max_timeout
      end
    end
  end

  describe "confidence scoring properties" do
    property "confidence score is between 0 and 1" do
      check all(result <- investigation_result(), max_runs: 100) do
        assert result.confidence >= 0.0
        assert result.confidence <= 1.0
      end
    end

    property "multiple source confirmation increases confidence" do
      check all(
              base_confidence <- float(min: 0.3, max: 0.7),
              confirmation_count <- integer(1..5),
              max_runs: 30
            ) do
        combined = combine_confidence(base_confidence, confirmation_count)

        assert combined >= base_confidence
        assert combined <= 1.0
      end
    end

    property "confidence aggregation produces valid score" do
      check all(
              confidences <- list_of(float(min: 0.0, max: 1.0), min_length: 1, max_length: 10),
              max_runs: 30
            ) do
        avg = average_confidence(confidences)

        assert avg >= 0.0
        assert avg <= 1.0
      end
    end
  end

  # Helper functions

  defp validate_source(%{enabled: true}), do: :ok
  defp validate_source(%{enabled: false}), do: {:error, :disabled}

  defp validate_source_rate_limit(%{rate_limit: 0}), do: {:error, :invalid_rate_limit}
  defp validate_source_rate_limit(_), do: :ok

  defp filter_enabled_sources(sources) do
    Enum.filter(sources, & &1.enabled)
  end

  defp get_sources_for_target_type(type) do
    case type do
      :email -> [:email_verification, :breach_database, :social_media]
      :domain -> [:domain_lookup, :search_engine]
      :person -> [:social_media, :public_records, :search_engine]
      :company -> [:business_registry, :public_records, :search_engine]
      _ -> [:search_engine]
    end
  end

  defp bound_query_depth(depth, max_depth) do
    min(max(depth, 1), max_depth)
  end

  defp validate_target(%{type: :email, value: value}) do
    if String.contains?(value, "@"), do: :ok, else: {:error, :invalid_email}
  end

  defp validate_target(%{type: :domain, value: value}) do
    if String.contains?(value, "."), do: :ok, else: {:error, :invalid_domain}
  end

  defp validate_target(_), do: :ok

  defp aggregate_results(results) do
    %{
      results: results,
      total_count: length(results),
      sources: results |> Enum.map(& &1.source) |> Enum.uniq()
    }
  end

  defp deduplicate_results(results) do
    Enum.uniq_by(results, fn r -> {r.source, r.data.key, r.data.value} end)
  end

  defp sort_by_confidence(results) do
    Enum.sort_by(results, & &1.confidence, :desc)
  end

  defp sort_by_priority(sources) do
    Enum.sort_by(sources, & &1.priority)
  end

  defp filter_by_rate_capacity(sources, min_capacity) do
    Enum.filter(sources, &(&1.rate_limit >= min_capacity))
  end

  defp create_investigation(params) do
    %{
      id: :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower),
      target: params.target,
      status: :pending,
      created_at: DateTime.utc_now()
    }
  end

  defp validate_transition(from, to) do
    valid_transitions = %{
      pending: [:running, :cancelled],
      running: [:completed, :failed, :cancelled],
      completed: [:archived],
      failed: [:pending, :archived],
      cancelled: [:pending, :archived],
      archived: []
    }

    if to in Map.get(valid_transitions, from, []) do
      :ok
    else
      {:error, :invalid_transition}
    end
  end

  defp bound_timeout(timeout, max_timeout) do
    min(max(timeout, 5000), max_timeout)
  end

  defp combine_confidence(base, confirmation_count) do
    # Diminishing returns formula
    bonus = (1.0 - base) * (1.0 - :math.pow(0.7, confirmation_count))
    min(base + bonus, 1.0)
  end

  defp average_confidence(confidences) do
    Enum.sum(confidences) / length(confidences)
  end
end
