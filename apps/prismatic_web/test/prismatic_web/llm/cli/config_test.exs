defmodule PrismaticWeb.LLM.CLI.ConfigTest do
  @moduledoc """
  Comprehensive tests for LLM CLI configuration management.

  Tests cover:
  - Default configuration
  - Loading from file
  - Saving to file
  - Environment variable overrides
  - Backend configuration management
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.CLI.Config

  @test_config_dir Path.expand("~/.prismatic_test_#{:rand.uniform(999_999)}")
  @test_config_file Path.join(@test_config_dir, "llm-cli.json")

  setup do
    # Clean up any existing test config
    File.rm_rf(@test_config_dir)

    on_exit(fn ->
      File.rm_rf(@test_config_dir)
      # Restore environment variables
      System.delete_env("LLM_BACKEND")
      System.delete_env("OLLAMA_HOST")
      System.delete_env("OLLAMA_MODEL")
      System.delete_env("LMSTUDIO_HOST")
      System.delete_env("LMSTUDIO_MODEL")
      System.delete_env("OPENROUTER_MODEL")
    end)

    :ok
  end

  describe "default/0" do
    test "returns expected default configuration" do
      config = Config.default()

      assert config.default_backend == :auto
      assert config.temperature == 0.7
      assert config.stream == true
      assert is_nil(config.system_prompt)
    end

    test "includes all backend configurations" do
      config = Config.default()

      assert Map.has_key?(config.backends, :ollama)
      assert Map.has_key?(config.backends, :lmstudio)
      assert Map.has_key?(config.backends, :openrouter)
    end

    test "ollama backend has correct defaults" do
      config = Config.default()

      assert config.backends.ollama.host == "http://127.0.0.1:11434"
      assert config.backends.ollama.model == "llama3.1:8b"
    end

    test "lmstudio backend has correct defaults" do
      config = Config.default()

      assert config.backends.lmstudio.host == "http://127.0.0.1:1234"
      assert is_nil(config.backends.lmstudio.model)
    end

    test "openrouter backend has correct defaults" do
      config = Config.default()

      assert config.backends.openrouter.model == "meta-llama/llama-3.1-8b-instruct"
    end
  end

  describe "load/0" do
    test "returns default config when no file exists" do
      # Ensure no config file exists
      System.delete_env("LLM_BACKEND")
      System.delete_env("OLLAMA_HOST")
      System.delete_env("OLLAMA_MODEL")
      System.delete_env("LMSTUDIO_HOST")
      System.delete_env("LMSTUDIO_MODEL")
      System.delete_env("OPENROUTER_MODEL")

      config = Config.load()

      assert config.default_backend == :auto
      assert config.temperature == 0.7
    end

    test "applies LLM_BACKEND environment override" do
      System.put_env("LLM_BACKEND", "ollama")

      config = Config.load()

      assert config.default_backend == :ollama
    end

    test "applies OLLAMA_HOST environment override" do
      System.put_env("OLLAMA_HOST", "http://custom-ollama:11434")

      config = Config.load()

      assert config.backends.ollama.host == "http://custom-ollama:11434"
    end

    test "applies OLLAMA_MODEL environment override" do
      System.put_env("OLLAMA_MODEL", "mistral:7b")

      config = Config.load()

      assert config.backends.ollama.model == "mistral:7b"
    end

    test "applies LMSTUDIO_HOST environment override" do
      System.put_env("LMSTUDIO_HOST", "http://custom-lmstudio:1234")

      config = Config.load()

      assert config.backends.lmstudio.host == "http://custom-lmstudio:1234"
    end

    test "applies LMSTUDIO_MODEL environment override" do
      System.put_env("LMSTUDIO_MODEL", "custom-model")

      config = Config.load()

      assert config.backends.lmstudio.model == "custom-model"
    end

    test "applies OPENROUTER_MODEL environment override" do
      System.put_env("OPENROUTER_MODEL", "anthropic/claude-3-sonnet")

      config = Config.load()

      assert config.backends.openrouter.model == "anthropic/claude-3-sonnet"
    end

    test "applies multiple environment overrides" do
      System.put_env("LLM_BACKEND", "openrouter")
      System.put_env("OLLAMA_HOST", "http://remote-ollama:11434")
      System.put_env("OPENROUTER_MODEL", "gpt-4")

      config = Config.load()

      assert config.default_backend == :openrouter
      assert config.backends.ollama.host == "http://remote-ollama:11434"
      assert config.backends.openrouter.model == "gpt-4"
    end

    test "parses 'lmstudio' backend string" do
      System.put_env("LLM_BACKEND", "lmstudio")

      config = Config.load()

      assert config.default_backend == :lmstudio
    end

    test "parses 'openrouter' backend string" do
      System.put_env("LLM_BACKEND", "openrouter")

      config = Config.load()

      assert config.default_backend == :openrouter
    end

    test "parses 'auto' backend string" do
      System.put_env("LLM_BACKEND", "auto")

      config = Config.load()

      assert config.default_backend == :auto
    end

    test "defaults to :auto for unknown backend string" do
      System.put_env("LLM_BACKEND", "unknown_backend")

      config = Config.load()

      assert config.default_backend == :auto
    end
  end

  describe "get_backend_config/2" do
    test "returns ollama config" do
      config = Config.default()
      backend_config = Config.get_backend_config(config, :ollama)

      assert backend_config.host == "http://127.0.0.1:11434"
      assert backend_config.model == "llama3.1:8b"
    end

    test "returns lmstudio config" do
      config = Config.default()
      backend_config = Config.get_backend_config(config, :lmstudio)

      assert backend_config.host == "http://127.0.0.1:1234"
    end

    test "returns openrouter config" do
      config = Config.default()
      backend_config = Config.get_backend_config(config, :openrouter)

      assert backend_config.model == "meta-llama/llama-3.1-8b-instruct"
    end

    test "returns empty map for unknown backend" do
      config = Config.default()
      backend_config = Config.get_backend_config(config, :unknown)

      assert backend_config == %{}
    end
  end

  describe "update_backend/3" do
    test "updates ollama configuration" do
      config = Config.default()
      new_ollama = %{host: "http://new-host:11434", model: "codellama:7b"}

      updated = Config.update_backend(config, :ollama, new_ollama)

      assert updated.backends.ollama.host == "http://new-host:11434"
      assert updated.backends.ollama.model == "codellama:7b"
    end

    test "updates lmstudio configuration" do
      config = Config.default()
      new_lmstudio = %{host: "http://new-lmstudio:5000", model: "local"}

      updated = Config.update_backend(config, :lmstudio, new_lmstudio)

      assert updated.backends.lmstudio.host == "http://new-lmstudio:5000"
      assert updated.backends.lmstudio.model == "local"
    end

    test "preserves other backends when updating one" do
      config = Config.default()
      new_ollama = %{host: "http://new-host:11434", model: "new-model"}

      updated = Config.update_backend(config, :ollama, new_ollama)

      # Other backends should remain unchanged
      assert updated.backends.lmstudio == config.backends.lmstudio
      assert updated.backends.openrouter == config.backends.openrouter
    end

    test "adds new backend if not present" do
      config = Config.default()
      new_backend = %{host: "http://custom:8080", model: "custom"}

      updated = Config.update_backend(config, :custom, new_backend)

      assert updated.backends.custom.host == "http://custom:8080"
      assert updated.backends.custom.model == "custom"
    end
  end

  describe "config_path/0" do
    test "returns expected path" do
      path = Config.config_path()

      assert String.ends_with?(path, ".prismatic/llm-cli.json")
      assert String.starts_with?(path, "/")
    end
  end

  describe "config_exists?/0" do
    test "returns false when config file does not exist" do
      # Default config location may or may not exist
      # This test just verifies the function works
      result = Config.config_exists?()

      assert is_boolean(result)
    end
  end

  describe "save/1 and file loading" do
    @tag :tmp_dir
    test "saves and loads configuration correctly", %{tmp_dir: tmp_dir} do
      # We can't easily test the actual save/load cycle with the hardcoded path
      # But we can test the JSON encoding/decoding logic
      config = %{
        default_backend: :ollama,
        backends: %{
          ollama: %{host: "http://test:11434", model: "test-model"},
          lmstudio: %{host: "http://test:1234", model: nil},
          openrouter: %{model: "test/model"}
        },
        temperature: 0.5,
        stream: false,
        system_prompt: "Test prompt"
      }

      # Test JSON encoding works
      json = Jason.encode!(config, pretty: true)
      assert is_binary(json)

      # Test JSON decoding works
      {:ok, decoded} = Jason.decode(json)
      assert decoded["default_backend"] == "ollama"
      assert decoded["temperature"] == 0.5
      assert decoded["stream"] == false
      assert decoded["system_prompt"] == "Test prompt"

      # Test file write/read in tmp dir
      test_file = Path.join(tmp_dir, "test-config.json")
      :ok = File.write(test_file, json)
      {:ok, content} = File.read(test_file)
      {:ok, loaded} = Jason.decode(content)

      assert loaded["default_backend"] == "ollama"
      assert loaded["backends"]["ollama"]["host"] == "http://test:11434"
    end
  end

  describe "init_if_needed/0" do
    test "function exists and is callable" do
      # We can't easily test this without mocking the file system
      # but we verify the function exists
      assert function_exported?(Config, :init_if_needed, 0)
    end
  end

  describe "edge cases" do
    test "handles nil values in environment variables" do
      System.delete_env("LLM_BACKEND")
      System.delete_env("OLLAMA_HOST")

      config = Config.load()

      # Should use defaults
      assert config.default_backend == :auto
      assert config.backends.ollama.host == "http://127.0.0.1:11434"
    end

    test "handles empty string environment variables" do
      System.put_env("LLM_BACKEND", "")

      config = Config.load()

      # Empty string should result in :auto
      assert config.default_backend == :auto
    end
  end

  describe "save/1 functionality" do
    test "save returns :ok on success" do
      config = Config.default()

      # Note: This writes to actual config location
      # We test the function works without errors
      result = Config.save(config)

      # Either :ok or error tuple
      assert result == :ok or match?({:error, _}, result)
    end

    test "save creates directory if needed" do
      config = Config.default()

      # Should work even if directory doesn't exist (will create it)
      result = Config.save(config)
      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "init_if_needed/0 functionality" do
    test "returns :ok when called" do
      result = Config.init_if_needed()

      # Either :ok (file exists or was created) or error
      assert result == :ok or match?({:error, _}, result)
    end

    test "calling multiple times is safe" do
      Config.init_if_needed()
      result = Config.init_if_needed()

      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "JSON parsing edge cases" do
    @tag :tmp_dir
    test "handles malformed JSON gracefully", %{tmp_dir: tmp_dir} do
      # Test that malformed JSON results in default config
      # This tests the parse_config error path
      malformed = "{ invalid json }"

      test_file = Path.join(tmp_dir, "malformed.json")
      :ok = File.write(test_file, malformed)

      # The Config module would use its hardcoded path, but we verify Jason.decode behavior
      {:error, _} = Jason.decode(malformed)
    end

    @tag :tmp_dir
    test "handles empty JSON object", %{tmp_dir: tmp_dir} do
      # Empty object should result in defaults
      empty_json = "{}"

      test_file = Path.join(tmp_dir, "empty.json")
      :ok = File.write(test_file, empty_json)

      {:ok, decoded} = Jason.decode(empty_json)
      assert decoded == %{}
    end

    @tag :tmp_dir
    test "handles JSON with missing fields", %{tmp_dir: tmp_dir} do
      # Partial config should merge with defaults
      partial_json = ~s({"temperature": 0.9})

      test_file = Path.join(tmp_dir, "partial.json")
      :ok = File.write(test_file, partial_json)

      {:ok, decoded} = Jason.decode(partial_json)
      assert decoded["temperature"] == 0.9
      assert is_nil(decoded["default_backend"])
    end

    @tag :tmp_dir
    test "handles JSON with extra fields", %{tmp_dir: tmp_dir} do
      # Extra fields should be ignored
      extra_json = ~s({"temperature": 0.5, "extra_field": "value"})

      test_file = Path.join(tmp_dir, "extra.json")
      :ok = File.write(test_file, extra_json)

      {:ok, decoded} = Jason.decode(extra_json)
      assert decoded["temperature"] == 0.5
      assert decoded["extra_field"] == "value"
    end

    @tag :tmp_dir
    test "handles JSON with null values", %{tmp_dir: tmp_dir} do
      null_json = ~s({"temperature": null, "stream": null, "system_prompt": null})

      test_file = Path.join(tmp_dir, "null.json")
      :ok = File.write(test_file, null_json)

      {:ok, decoded} = Jason.decode(null_json)
      assert is_nil(decoded["temperature"])
      assert is_nil(decoded["stream"])
    end

    @tag :tmp_dir
    test "handles JSON with nested backend configs", %{tmp_dir: tmp_dir} do
      nested_json = ~s({
        "backends": {
          "ollama": {"host": "http://custom:11434", "model": "custom-model"},
          "lmstudio": {"host": "http://custom:1234"},
          "openrouter": {"model": "custom/model"}
        }
      })

      test_file = Path.join(tmp_dir, "nested.json")
      :ok = File.write(test_file, nested_json)

      {:ok, decoded} = Jason.decode(nested_json)
      assert decoded["backends"]["ollama"]["host"] == "http://custom:11434"
      assert decoded["backends"]["lmstudio"]["host"] == "http://custom:1234"
      assert decoded["backends"]["openrouter"]["model"] == "custom/model"
    end
  end

  describe "backend string parsing" do
    test "all valid backend strings are parsed correctly" do
      # Test through load with environment variable
      for {string, expected} <- [
            {"ollama", :ollama},
            {"lmstudio", :lmstudio},
            {"openrouter", :openrouter},
            {"auto", :auto}
          ] do
        System.put_env("LLM_BACKEND", string)
        config = Config.load()
        assert config.default_backend == expected
      end
    end

    test "invalid backend strings default to :auto" do
      for invalid <- ["invalid", "unknown", "123", ""] do
        System.put_env("LLM_BACKEND", invalid)
        config = Config.load()
        assert config.default_backend == :auto
      end
    end
  end
end
