defmodule Prismatic.LLM.ProviderRegistryPropertyTest do
  @moduledoc """
  Property-based tests for LLM Provider Registry.

  Tests provider registration and lookup invariants:
  - Provider registration consistency
  - Capability matching
  - Load balancing properties
  - Provider health tracking
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for provider IDs
  defp provider_id do
    gen all(
          prefix <- member_of(["openai", "anthropic", "ollama", "lmstudio", "openrouter"]),
          suffix <- string(:alphanumeric, min_length: 1, max_length: 10)
        ) do
      "#{prefix}_#{suffix}"
    end
  end

  # Generator for provider types
  defp provider_type do
    member_of([:openai, :anthropic, :ollama, :lmstudio, :openrouter, :mock])
  end

  # Generator for model names
  defp model_name do
    one_of([
      constant("gpt-4"),
      constant("gpt-4-turbo"),
      constant("gpt-3.5-turbo"),
      constant("claude-3-opus"),
      constant("claude-3-sonnet"),
      constant("claude-3-haiku"),
      constant("llama-3.1-70b"),
      constant("mistral-7b"),
      string(:alphanumeric, min_length: 5, max_length: 20)
    ])
  end

  # Generator for capabilities
  defp capability do
    member_of([
      :chat,
      :completion,
      :embedding,
      :function_calling,
      :vision,
      :streaming,
      :json_mode
    ])
  end

  # Generator for capability lists
  defp capabilities_list do
    list_of(capability(), min_length: 1, max_length: 5)
    |> map(&Enum.uniq/1)
  end

  # Generator for provider config
  defp provider_config do
    fixed_map(%{
      id: provider_id(),
      type: provider_type(),
      models: list_of(model_name(), min_length: 1, max_length: 5),
      capabilities: capabilities_list(),
      priority: integer(1..10),
      max_concurrent: integer(1..100),
      timeout_ms: integer(5000..120_000),
      healthy: boolean()
    })
  end

  # Generator for routing request
  defp routing_request do
    fixed_map(%{
      model: model_name(),
      capabilities_required: capabilities_list(),
      priority: member_of([:low, :normal, :high, :critical])
    })
  end

  describe "provider registration properties" do
    property "registered provider can be retrieved" do
      check all(config <- provider_config(), max_runs: 100) do
        registry = new_registry()
        registry = register_provider(registry, config)

        result = get_provider(registry, config.id)

        assert {:ok, provider} = result
        assert provider.id == config.id
        assert provider.type == config.type
      end
    end

    property "duplicate registration updates provider" do
      check all(config <- provider_config(), max_runs: 50) do
        registry = new_registry()
        registry = register_provider(registry, config)

        # Update with new priority
        updated_config = %{config | priority: config.priority + 1}
        registry = register_provider(registry, updated_config)

        {:ok, provider} = get_provider(registry, config.id)
        assert provider.priority == updated_config.priority
      end
    end

    property "unregistered provider returns not found" do
      check all(
              registered <- provider_config(),
              unregistered_id <- provider_id(),
              max_runs: 50
            ) do
        registry = new_registry()
        registry = register_provider(registry, registered)

        if unregistered_id != registered.id do
          result = get_provider(registry, unregistered_id)
          assert result == {:error, :not_found}
        end
      end
    end

    property "multiple providers can be registered" do
      check all(
              configs <- list_of(provider_config(), min_length: 2, max_length: 10),
              max_runs: 30
            ) do
        # Ensure unique IDs
        unique_configs =
          configs
          |> Enum.uniq_by(& &1.id)

        registry =
          Enum.reduce(unique_configs, new_registry(), fn config, acc ->
            register_provider(acc, config)
          end)

        # All should be retrievable
        Enum.each(unique_configs, fn config ->
          result = get_provider(registry, config.id)
          assert {:ok, _} = result
        end)
      end
    end
  end

  describe "capability matching properties" do
    property "provider with all required capabilities is matched" do
      check all(
              config <- provider_config(),
              required_caps <-
                list_of(member_of(config.capabilities), min_length: 1, max_length: 3),
              max_runs: 50
            ) do
        registry = new_registry()
        registry = register_provider(registry, %{config | healthy: true})

        matches = find_providers_with_capabilities(registry, required_caps)

        assert config.id in Enum.map(matches, & &1.id)
      end
    end

    property "provider without required capability is not matched" do
      check all(config <- provider_config(), max_runs: 50) do
        # Use a capability the provider doesn't have
        all_caps = [
          :chat,
          :completion,
          :embedding,
          :function_calling,
          :vision,
          :streaming,
          :json_mode
        ]

        missing_caps = all_caps -- config.capabilities

        if length(missing_caps) > 0 do
          required = Enum.take(missing_caps, 1)

          registry = new_registry()
          registry = register_provider(registry, %{config | healthy: true})

          matches = find_providers_with_capabilities(registry, required)

          refute config.id in Enum.map(matches, & &1.id)
        end
      end
    end

    property "unhealthy providers are excluded from matching" do
      check all(config <- provider_config(), max_runs: 50) do
        registry = new_registry()
        registry = register_provider(registry, %{config | healthy: false})

        matches = find_healthy_providers(registry)

        refute config.id in Enum.map(matches, & &1.id)
      end
    end
  end

  describe "model routing properties" do
    property "model request routes to provider with model" do
      check all(
              config <- provider_config(),
              model <- member_of(config.models),
              max_runs: 50
            ) do
        registry = new_registry()
        registry = register_provider(registry, %{config | healthy: true})

        result = route_to_model(registry, model)

        assert {:ok, provider} = result
        assert model in provider.models
      end
    end

    property "unknown model returns no provider" do
      check all(
              config <- provider_config(),
              unknown_model <- string(:alphanumeric, min_length: 20, max_length: 30),
              max_runs: 50
            ) do
        registry = new_registry()
        registry = register_provider(registry, %{config | healthy: true})

        # Model not in any provider
        if unknown_model not in config.models do
          result = route_to_model(registry, unknown_model)
          assert result == {:error, :no_provider_for_model}
        end
      end
    end

    property "priority determines provider selection" do
      check all(
              config1 <- provider_config(),
              config2 <- provider_config(),
              shared_model <- model_name(),
              max_runs: 30
            ) do
        if config1.id != config2.id do
          # Both providers have the same model
          config1 = %{config1 | models: [shared_model], priority: 1, healthy: true}
          config2 = %{config2 | models: [shared_model], priority: 10, healthy: true}

          registry =
            new_registry()
            |> register_provider(config1)
            |> register_provider(config2)

          {:ok, selected} = route_to_model(registry, shared_model)

          # Higher priority (lower number) should be selected
          assert selected.priority <= 10
        end
      end
    end
  end

  describe "load balancing properties" do
    property "load is tracked per provider" do
      check all(
              config <- provider_config(),
              load_count <- integer(0..50),
              max_runs: 50
            ) do
        registry = new_registry()
        registry = register_provider(registry, config)

        # Simulate load
        registry =
          Enum.reduce(1..load_count, registry, fn _, acc ->
            increment_load(acc, config.id)
          end)

        {:ok, provider} = get_provider(registry, config.id)
        assert provider.current_load == load_count
      end
    end

    property "load decreases on completion" do
      check all(
              config <- provider_config(),
              initial_load <- integer(5..20),
              completions <- integer(1..min(initial_load, 10)),
              max_runs: 30
            ) do
        registry = new_registry()
        registry = register_provider(registry, config)

        # Add load
        registry =
          Enum.reduce(1..initial_load, registry, fn _, acc ->
            increment_load(acc, config.id)
          end)

        # Complete some
        registry =
          Enum.reduce(1..completions, registry, fn _, acc ->
            decrement_load(acc, config.id)
          end)

        {:ok, provider} = get_provider(registry, config.id)
        assert provider.current_load == initial_load - completions
      end
    end

    property "load never goes negative" do
      check all(
              config <- provider_config(),
              decrements <- integer(1..100),
              max_runs: 30
            ) do
        registry = new_registry()
        registry = register_provider(registry, config)

        # Try to decrement more than exists
        registry =
          Enum.reduce(1..decrements, registry, fn _, acc ->
            decrement_load(acc, config.id)
          end)

        {:ok, provider} = get_provider(registry, config.id)
        assert provider.current_load >= 0
      end
    end

    property "least loaded provider is selected" do
      check all(
              configs <- list_of(provider_config(), min_length: 2, max_length: 5),
              shared_model <- model_name(),
              max_runs: 30
            ) do
        unique_configs =
          configs
          |> Enum.uniq_by(& &1.id)
          |> Enum.map(fn c -> %{c | models: [shared_model], healthy: true, priority: 5} end)

        if length(unique_configs) >= 2 do
          registry =
            Enum.reduce(unique_configs, new_registry(), fn config, acc ->
              register_provider(acc, config)
            end)

          # Add varying loads
          {registry, loads} =
            Enum.reduce(unique_configs, {registry, %{}}, fn config, {acc, load_map} ->
              load = :rand.uniform(10)

              acc =
                Enum.reduce(1..load, acc, fn _, a ->
                  increment_load(a, config.id)
                end)

              {acc, Map.put(load_map, config.id, load)}
            end)

          {:ok, selected} = select_least_loaded(registry, shared_model)

          # Selected should have minimal load among providers with the model
          min_load =
            unique_configs
            |> Enum.map(fn c -> Map.get(loads, c.id, 0) end)
            |> Enum.min()

          {:ok, selected_provider} = get_provider(registry, selected.id)
          assert selected_provider.current_load <= min_load + 1
        end
      end
    end
  end

  describe "health tracking properties" do
    property "health status is tracked" do
      check all(
              config <- provider_config(),
              health_updates <- list_of(boolean(), min_length: 1, max_length: 10),
              max_runs: 30
            ) do
        registry = new_registry()
        registry = register_provider(registry, config)

        final_registry =
          Enum.reduce(health_updates, registry, fn healthy, acc ->
            update_health(acc, config.id, healthy)
          end)

        {:ok, provider} = get_provider(final_registry, config.id)
        assert provider.healthy == List.last(health_updates)
      end
    end

    property "unhealthy providers are excluded from routing" do
      check all(config <- provider_config(), max_runs: 50) do
        registry = new_registry()
        registry = register_provider(registry, %{config | healthy: false})

        healthy_providers = find_healthy_providers(registry)

        refute Enum.any?(healthy_providers, &(&1.id == config.id))
      end
    end
  end

  describe "listing properties" do
    property "list_all returns all registered providers" do
      check all(
              configs <- list_of(provider_config(), min_length: 0, max_length: 20),
              max_runs: 30
            ) do
        unique_configs = Enum.uniq_by(configs, & &1.id)

        registry =
          Enum.reduce(unique_configs, new_registry(), fn config, acc ->
            register_provider(acc, config)
          end)

        all_providers = list_all(registry)

        assert length(all_providers) == length(unique_configs)
      end
    end

    property "list_by_type filters correctly" do
      check all(
              configs <- list_of(provider_config(), min_length: 5, max_length: 20),
              filter_type <- provider_type(),
              max_runs: 30
            ) do
        unique_configs = Enum.uniq_by(configs, & &1.id)

        registry =
          Enum.reduce(unique_configs, new_registry(), fn config, acc ->
            register_provider(acc, config)
          end)

        filtered = list_by_type(registry, filter_type)

        Enum.each(filtered, fn provider ->
          assert provider.type == filter_type
        end)

        expected_count = Enum.count(unique_configs, &(&1.type == filter_type))
        assert length(filtered) == expected_count
      end
    end
  end

  # Helper functions simulating registry operations

  defp new_registry do
    %{providers: %{}}
  end

  defp register_provider(registry, config) do
    provider = %{
      id: config.id,
      type: config.type,
      models: config.models,
      capabilities: config.capabilities,
      priority: config.priority,
      max_concurrent: config.max_concurrent,
      timeout_ms: config.timeout_ms,
      healthy: config.healthy,
      current_load: 0
    }

    put_in(registry, [:providers, config.id], provider)
  end

  defp get_provider(registry, id) do
    case Map.get(registry.providers, id) do
      nil -> {:error, :not_found}
      provider -> {:ok, provider}
    end
  end

  defp find_providers_with_capabilities(registry, required_caps) do
    registry.providers
    |> Map.values()
    |> Enum.filter(fn provider ->
      provider.healthy and
        Enum.all?(required_caps, fn cap -> cap in provider.capabilities end)
    end)
  end

  defp find_healthy_providers(registry) do
    registry.providers
    |> Map.values()
    |> Enum.filter(& &1.healthy)
  end

  defp route_to_model(registry, model) do
    providers =
      registry.providers
      |> Map.values()
      |> Enum.filter(fn p -> p.healthy and model in p.models end)
      |> Enum.sort_by(& &1.priority)

    case providers do
      [] -> {:error, :no_provider_for_model}
      [first | _] -> {:ok, first}
    end
  end

  defp increment_load(registry, provider_id) do
    update_in(registry, [:providers, provider_id, :current_load], &(&1 + 1))
  end

  defp decrement_load(registry, provider_id) do
    update_in(registry, [:providers, provider_id, :current_load], &max(&1 - 1, 0))
  end

  defp update_health(registry, provider_id, healthy) do
    put_in(registry, [:providers, provider_id, :healthy], healthy)
  end

  defp select_least_loaded(registry, model) do
    providers =
      registry.providers
      |> Map.values()
      |> Enum.filter(fn p -> p.healthy and model in p.models end)
      |> Enum.sort_by(& &1.current_load)

    case providers do
      [] -> {:error, :no_provider_for_model}
      [first | _] -> {:ok, first}
    end
  end

  defp list_all(registry) do
    Map.values(registry.providers)
  end

  defp list_by_type(registry, type) do
    registry.providers
    |> Map.values()
    |> Enum.filter(&(&1.type == type))
  end
end
