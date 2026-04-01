defmodule Prismatic.LLM.ConfigTest do
  use ExUnit.Case, async: true

  alias Prismatic.LLM.Config

  describe "load/0" do
    test "returns a Config struct with defaults" do
      config = Config.load()

      assert %Config{} = config
      assert is_atom(config.default_provider)
      assert is_boolean(config.local_first)
      assert is_boolean(config.disable_remote)
      assert is_boolean(config.privacy_mode)
      assert is_integer(config.timeout_ms)
      assert config.timeout_ms > 0
      assert is_list(config.provider_priorities)
      assert is_map(config.providers)
    end

    test "includes all known providers in priorities" do
      config = Config.load()

      assert :ollama in config.provider_priorities
      assert :anthropic in config.provider_priorities
      assert :openai in config.provider_priorities
    end

    test "loads provider configs for all providers" do
      config = Config.load()

      assert Map.has_key?(config.providers, :ollama)
      assert Map.has_key?(config.providers, :anthropic)
      assert Map.has_key?(config.providers, :openai)
      assert Map.has_key?(config.providers, :llm_cpp)
      assert Map.has_key?(config.providers, :lm_studio)
    end

    test "ollama provider has base_url and default_model" do
      config = Config.load()
      ollama = config.providers[:ollama]

      assert is_binary(ollama.base_url)
      assert is_binary(ollama.default_model)
    end

    test "anthropic provider has default_model" do
      config = Config.load()
      anthropic = config.providers[:anthropic]

      assert is_binary(anthropic.default_model)
    end
  end

  describe "provider_enabled?/2" do
    test "enables local providers regardless of disable_remote" do
      config = %Config{disable_remote: true}

      assert Config.provider_enabled?(config, :ollama) == true
      assert Config.provider_enabled?(config, :llm_cpp) == true
      assert Config.provider_enabled?(config, :lm_studio) == true
    end

    test "disables remote providers when disable_remote is true" do
      config = %Config{disable_remote: true}

      assert Config.provider_enabled?(config, :anthropic) == false
      assert Config.provider_enabled?(config, :openai) == false
    end

    test "enables all providers when disable_remote is false" do
      config = %Config{disable_remote: false}

      assert Config.provider_enabled?(config, :ollama) == true
      assert Config.provider_enabled?(config, :anthropic) == true
      assert Config.provider_enabled?(config, :openai) == true
    end
  end

  describe "effective_priorities/1" do
    test "returns all providers when none disabled" do
      config = %Config{
        disable_remote: false,
        provider_priorities: [:ollama, :llm_cpp, :lm_studio, :anthropic, :openai]
      }

      priorities = Config.effective_priorities(config)

      assert priorities == [:ollama, :llm_cpp, :lm_studio, :anthropic, :openai]
    end

    test "filters out remote providers when disable_remote is true" do
      config = %Config{
        disable_remote: true,
        provider_priorities: [:ollama, :llm_cpp, :lm_studio, :anthropic, :openai]
      }

      priorities = Config.effective_priorities(config)

      assert :ollama in priorities
      assert :llm_cpp in priorities
      assert :lm_studio in priorities
      refute :anthropic in priorities
      refute :openai in priorities
    end

    test "preserves order of remaining providers" do
      config = %Config{
        disable_remote: true,
        provider_priorities: [:anthropic, :ollama, :openai, :llm_cpp]
      }

      priorities = Config.effective_priorities(config)

      assert priorities == [:ollama, :llm_cpp]
    end

    test "returns empty list if all providers are disabled" do
      config = %Config{
        disable_remote: true,
        provider_priorities: [:anthropic, :openai]
      }

      priorities = Config.effective_priorities(config)

      assert priorities == []
    end
  end

  describe "provider_config/2" do
    test "returns provider-specific config" do
      config = Config.load()

      ollama_config = Config.provider_config(config, :ollama)

      assert is_map(ollama_config)
      assert Map.has_key?(ollama_config, :base_url)
    end

    test "returns empty map for unknown provider" do
      config = %Config{providers: %{}}

      assert Config.provider_config(config, :unknown) == %{}
    end

    test "returns correct config for each known provider" do
      config = Config.load()

      for provider <- [:ollama, :llm_cpp, :lm_studio, :anthropic, :openai] do
        provider_cfg = Config.provider_config(config, provider)
        assert is_map(provider_cfg), "Expected map for #{provider}"
      end
    end

    test "anthropic config includes timeout_ms" do
      config = Config.load()
      anthropic = Config.provider_config(config, :anthropic)

      assert Map.has_key?(anthropic, :timeout_ms)
      assert is_integer(anthropic.timeout_ms)
    end
  end
end
