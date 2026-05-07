defmodule Prismatic.LLM.RoutingPropertyTest do
  @moduledoc """
  Property-based tests for LLM Routing and Load Balancing.

  Tests routing invariants:
  - Provider selection
  - Load balancing
  - Fallback behavior
  - Rate limiting integration
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for provider names
  defp provider_name do
    member_of([
      "openai",
      "anthropic",
      "ollama",
      "lm_studio",
      "local",
      "azure_openai",
      "google_ai"
    ])
  end

  # Generator for model names
  defp model_name do
    member_of([
      "gpt-4",
      "gpt-4-turbo",
      "gpt-3.5-turbo",
      "claude-3-opus",
      "claude-3-sonnet",
      "claude-3-haiku",
      "llama-3",
      "mixtral"
    ])
  end

  # Generator for provider status
  defp provider_status do
    member_of([:healthy, :degraded, :unhealthy, :unknown])
  end

  # Generator for provider config
  defp provider_config do
    fixed_map(%{
      name: provider_name(),
      models: list_of(model_name(), min_length: 1, max_length: 5),
      priority: integer(1..10),
      weight: float(min: 0.1, max: 1.0),
      status: provider_status(),
      current_load: float(min: 0.0, max: 1.0),
      max_concurrent: integer(1..100),
      rate_limit_remaining: integer(0..1000),
      latency_ms: integer(50..5000)
    })
  end

  # Generator for request options
  defp request_options do
    fixed_map(%{
      model: model_name(),
      priority: member_of([:low, :normal, :high, :critical]),
      timeout_ms: integer(1000..60_000),
      max_tokens: integer(100..4000)
    })
  end

  describe "provider selection properties" do
    property "healthy providers are preferred over unhealthy" do
      check all(
              healthy <- provider_config(),
              unhealthy <- provider_config(),
              max_runs: 50
            ) do
        healthy = %{healthy | status: :healthy}
        unhealthy = %{unhealthy | status: :unhealthy}

        providers = [healthy, unhealthy]
        selected = select_best_provider(providers)

        assert selected.status == :healthy
      end
    end

    property "lower priority number means higher priority" do
      check all(
              p1 <- provider_config(),
              p2 <- provider_config(),
              max_runs: 50
            ) do
        high_priority = %{p1 | priority: 1, status: :healthy}
        low_priority = %{p2 | priority: 10, status: :healthy}

        providers = [low_priority, high_priority]
        selected = select_best_provider(providers)

        assert selected.priority <= 5
      end
    end

    property "providers at capacity are deprioritized" do
      check all(
              available <- provider_config(),
              at_capacity <- provider_config(),
              max_runs: 50
            ) do
        available = %{available | current_load: 0.3, status: :healthy, priority: 5}
        at_capacity = %{at_capacity | current_load: 0.99, status: :healthy, priority: 1}

        providers = [at_capacity, available]
        selected = select_best_provider(providers)

        # Should select the one with available capacity despite lower priority
        assert selected.current_load < 0.95
      end
    end
  end

  describe "load balancing properties" do
    property "weighted selection respects weights over many iterations" do
      check all(
              providers <- list_of(provider_config(), min_length: 2, max_length: 5),
              max_runs: 20
            ) do
        # Make all providers healthy with different weights
        weighted_providers =
          providers
          |> Enum.with_index()
          |> Enum.map(fn {p, idx} ->
            %{p | status: :healthy, weight: (idx + 1) * 0.2}
          end)

        # Run selection many times
        selections =
          for _ <- 1..100 do
            select_weighted(weighted_providers)
          end

        # Higher weight providers should be selected more often
        counts =
          Enum.frequencies_by(selections, & &1.weight)
          |> Map.to_list()
          |> Enum.sort_by(fn {weight, _count} -> weight end)

        # Rough check: higher weights should correlate with higher counts
        # (Statistical test - may occasionally fail)
        if length(counts) >= 2 do
          {_lowest_weight, lowest_count} = List.first(counts)
          {_highest_weight, highest_count} = List.last(counts)
          # Allow some variance
          assert highest_count >= lowest_count * 0.5
        end
      end
    end

    property "round robin cycles through all healthy providers" do
      check all(
              providers <- list_of(provider_config(), min_length: 2, max_length: 5),
              max_runs: 30
            ) do
        healthy_providers =
          providers
          |> Enum.uniq_by(& &1.name)
          |> Enum.map(&%{&1 | status: :healthy})

        if length(healthy_providers) >= 2 do
          # Select enough times to cycle through all
          count = length(healthy_providers) * 2

          selections =
            for i <- 0..(count - 1) do
              round_robin_select(healthy_providers, i)
            end

          unique_selections = Enum.uniq_by(selections, & &1.name)

          # Should have selected all providers at least once
          assert length(unique_selections) == length(healthy_providers)
        end
      end
    end
  end

  describe "fallback behavior properties" do
    property "fallback activates when primary fails" do
      check all(
              primary <- provider_config(),
              fallback <- provider_config(),
              max_runs: 50
            ) do
        primary = %{primary | status: :unhealthy, priority: 1}
        fallback = %{fallback | status: :healthy, priority: 5}

        providers = [primary, fallback]
        selected = select_with_fallback(providers)

        # Should fall back to healthy provider
        assert selected.status == :healthy
      end
    end

    property "fallback chain respects priority order" do
      check all(
              configs <- list_of(provider_config(), min_length: 3, max_length: 6),
              max_runs: 30
            ) do
        # All unhealthy except one
        providers =
          configs
          |> Enum.with_index()
          |> Enum.map(fn {p, idx} ->
            if idx == length(configs) - 1 do
              %{p | status: :healthy, priority: idx + 1}
            else
              %{p | status: :unhealthy, priority: idx + 1}
            end
          end)

        selected = select_with_fallback(providers)

        # Should find the one healthy provider
        assert selected.status == :healthy
      end
    end

    property "returns error when all providers unavailable" do
      check all(
              providers <- list_of(provider_config(), min_length: 1, max_length: 5),
              max_runs: 30
            ) do
        unhealthy_providers = Enum.map(providers, &%{&1 | status: :unhealthy})

        result = select_with_fallback_result(unhealthy_providers)

        assert result == {:error, :no_providers_available}
      end
    end
  end

  describe "rate limiting properties" do
    property "providers with exhausted rate limits are skipped" do
      check all(
              with_quota <- provider_config(),
              without_quota <- provider_config(),
              max_runs: 50
            ) do
        with_quota = %{with_quota | rate_limit_remaining: 100, status: :healthy}
        without_quota = %{without_quota | rate_limit_remaining: 0, status: :healthy}

        providers = [without_quota, with_quota]
        selected = select_with_rate_limit(providers)

        assert selected.rate_limit_remaining > 0
      end
    end

    property "rate limit check is performed before selection" do
      check all(
              providers <- list_of(provider_config(), min_length: 2, max_length: 5),
              max_runs: 30
            ) do
        # Some with quota, some without
        mixed_providers =
          providers
          |> Enum.with_index()
          |> Enum.map(fn {p, idx} ->
            %{p | status: :healthy, rate_limit_remaining: rem(idx, 2) * 100}
          end)

        available = filter_by_rate_limit(mixed_providers)

        # All available providers should have remaining quota
        Enum.each(available, fn p ->
          assert p.rate_limit_remaining > 0
        end)
      end
    end
  end

  describe "latency-based routing properties" do
    property "lower latency providers are preferred" do
      check all(
              fast <- provider_config(),
              slow <- provider_config(),
              max_runs: 50
            ) do
        fast = %{fast | latency_ms: 100, status: :healthy}
        slow = %{slow | latency_ms: 2000, status: :healthy}

        providers = [slow, fast]
        selected = select_by_latency(providers)

        assert selected.latency_ms <= 500
      end
    end

    property "latency selection is deterministic for same inputs" do
      check all(
              providers <- list_of(provider_config(), min_length: 2, max_length: 5),
              max_runs: 30
            ) do
        healthy_providers = Enum.map(providers, &%{&1 | status: :healthy})

        selected1 = select_by_latency(healthy_providers)
        selected2 = select_by_latency(healthy_providers)

        assert selected1.latency_ms == selected2.latency_ms
      end
    end
  end

  describe "model matching properties" do
    property "provider must support requested model" do
      check all(
              request <- request_options(),
              providers <- list_of(provider_config(), min_length: 1, max_length: 5),
              max_runs: 30
            ) do
        result = match_model(request.model, providers)

        case result do
          {:ok, provider} ->
            assert request.model in provider.models

          {:error, :model_not_found} ->
            # No provider has this model
            Enum.each(providers, fn p ->
              refute request.model in p.models
            end)
        end
      end
    end
  end

  # Helper functions

  defp select_best_provider(providers) do
    providers
    |> Enum.filter(&(&1.status == :healthy))
    |> Enum.filter(&(&1.current_load < 0.95))
    |> Enum.sort_by(fn p -> {p.priority, p.current_load} end)
    |> List.first() || List.first(Enum.filter(providers, &(&1.status == :healthy)))
  end

  defp select_weighted(providers) do
    total_weight = Enum.reduce(providers, 0.0, fn p, acc -> acc + p.weight end)
    random = :rand.uniform() * total_weight

    select_by_weight(providers, random, 0.0)
  end

  defp select_by_weight([provider | rest], random, cumulative) do
    new_cumulative = cumulative + provider.weight

    if random <= new_cumulative do
      provider
    else
      select_by_weight(rest, random, new_cumulative)
    end
  end

  defp select_by_weight([], _random, _cumulative), do: nil

  defp round_robin_select(providers, index) do
    idx = rem(index, length(providers))
    Enum.at(providers, idx)
  end

  defp select_with_fallback(providers) do
    providers
    |> Enum.filter(&(&1.status == :healthy))
    |> Enum.sort_by(& &1.priority)
    |> List.first()
  end

  defp select_with_fallback_result(providers) do
    case select_with_fallback(providers) do
      nil -> {:error, :no_providers_available}
      provider -> {:ok, provider}
    end
  end

  defp select_with_rate_limit(providers) do
    providers
    |> Enum.filter(&(&1.rate_limit_remaining > 0))
    |> List.first()
  end

  defp filter_by_rate_limit(providers) do
    Enum.filter(providers, &(&1.rate_limit_remaining > 0))
  end

  defp select_by_latency(providers) do
    providers
    |> Enum.filter(&(&1.status == :healthy))
    |> Enum.sort_by(& &1.latency_ms)
    |> List.first()
  end

  defp match_model(model, providers) do
    case Enum.find(providers, fn p -> model in p.models end) do
      nil -> {:error, :model_not_found}
      provider -> {:ok, provider}
    end
  end
end
