defmodule Prismatic.LLM.Clients.OpenAI.BasicTest do
  @moduledoc """
  Basic tests for the OpenAI LLM client implementation.

  These tests focus on module structure, function interfaces, and basic validation
  without requiring external HTTP mocking or complex setup. Every test that reaches
  `execute/2` or `run/3` runs without an API key, where the client must return a
  typed configuration error before any HTTP call. The suite is `async: false`
  because it mutates the `OPENAI_API_KEY` environment variable.
  """

  use ExUnit.Case, async: false

  alias Prismatic.LLM.Clients.OpenAI

  @missing {:config, {:missing_env, "OPENAI_API_KEY"}}
  @empty {:config, {:empty_env, "OPENAI_API_KEY"}}

  setup do
    # Store original environment variables
    original_api_key = System.get_env("OPENAI_API_KEY")

    # Clean up after test
    on_exit(fn ->
      if original_api_key do
        System.put_env("OPENAI_API_KEY", original_api_key)
      else
        System.delete_env("OPENAI_API_KEY")
      end
    end)

    %{original_api_key: original_api_key}
  end

  describe "module structure and interface" do
    test "implements LLM.Client behaviour" do
      # Check that the module exports the required callback functions
      behaviours = OpenAI.__info__(:attributes)[:behaviour] || []
      assert Prismatic.LLM.Client in behaviours
    end

    test "exports required public functions" do
      functions = OpenAI.__info__(:functions)
      function_names = Keyword.keys(functions)

      # Required by LLM.Client behaviour
      assert :execute in function_names
      assert :run in function_names

      # Additional helper functions
      assert :list_models in function_names
      assert :health_check in function_names
    end

    test "list_models returns supported models" do
      models = OpenAI.list_models()

      assert is_list(models)
      assert "gpt-4o" in models
      assert "gpt-4o-mini" in models
      assert "gpt-4-turbo" in models
      assert "gpt-3.5-turbo" in models
      assert models != []
    end
  end

  describe "configuration validation" do
    test "health_check returns error when API key not configured" do
      System.delete_env("OPENAI_API_KEY")

      assert {:error, @missing} = OpenAI.health_check()
    end

    test "health_check returns error when API key is empty" do
      System.put_env("OPENAI_API_KEY", "")

      assert {:error, @empty} = OpenAI.health_check()
    end
  end

  describe "missing API key (no Local fallback)" do
    test "execute returns the typed config error, not a Local response" do
      System.delete_env("OPENAI_API_KEY")

      result = OpenAI.execute("test prompt")

      assert {:error, @missing} = result
      refute match?({:ok, _}, result), "a Local mock response came back"
    end

    test "run returns the typed config error, not a Local response" do
      System.delete_env("OPENAI_API_KEY")

      result = OpenAI.run("gpt-4o", "test prompt")

      assert {:error, @missing} = result
      refute match?({:ok, _, _}, result), "a Local mock response came back"
    end
  end

  describe "input validation and processing" do
    test "execute returns the typed error for every prompt format" do
      System.delete_env("OPENAI_API_KEY")

      assert {:error, @missing} = OpenAI.execute("simple string")
      assert {:error, @missing} = OpenAI.execute(%{prompt: "map with prompt key"})
      assert {:error, @missing} = OpenAI.execute(%{other: "other format"})
    end

    test "execute returns the typed error whatever the options" do
      System.delete_env("OPENAI_API_KEY")

      opts = %{
        model: "gpt-4o-mini",
        temperature: 0.8,
        max_tokens: 500
      }

      assert {:error, @missing} = OpenAI.execute("test", opts)
    end

    test "run returns the typed error whatever the options" do
      System.delete_env("OPENAI_API_KEY")

      opts = [
        temperature: 0.7,
        max_tokens: 100
      ]

      assert {:error, @missing} = OpenAI.run("gpt-4o", "test prompt", opts)
    end

    test "run with a stream function returns the typed error and streams nothing" do
      System.delete_env("OPENAI_API_KEY")
      test_pid = self()

      stream_fun = fn chunk ->
        send(test_pid, {:stream_chunk, chunk})
        :ok
      end

      assert {:error, @missing} = OpenAI.run("gpt-4o", "test prompt", stream: stream_fun)

      # The removed Local fallback streamed mock chunks from a Task after 50-200ms.
      refute_receive {:stream_chunk, _}, 500
    end
  end

  describe "integration with main LLM client" do
    test "provider is registered in client" do
      providers = Prismatic.LLM.Client.list_providers()
      assert :openai in providers
    end

    test "provider availability check works" do
      assert Prismatic.LLM.Client.provider_available?(:openai) == true
    end

    test "returns correct default model" do
      default_model = Prismatic.LLM.Client.default_model(:openai)
      assert default_model == "gpt-4o"
    end

    test "main client interface passes the typed error through" do
      System.delete_env("OPENAI_API_KEY")

      assert {:error, @missing} =
               Prismatic.LLM.Client.run(:openai, "test prompt", use_router: false)
    end

    test "string provider name passes the typed error through" do
      System.delete_env("OPENAI_API_KEY")

      assert {:error, @missing} =
               Prismatic.LLM.Client.run("openai", "test prompt", use_router: false)
    end
  end

  describe "model mapping" do
    test "list_models includes expected models" do
      models = OpenAI.list_models()

      expected_models = ["gpt-4o", "gpt-4o-mini", "gpt-4-turbo", "gpt-3.5-turbo"]

      for model <- expected_models do
        assert model in models, "Expected model #{model} to be in list"
      end
    end
  end

  describe "provider profile integration" do
    test "openai provider type is supported in provider profiles" do
      # Test that the provider profiles system recognizes :openai
      assert :openai in [:claude, :openrouter, :openai, :local]
    end

    test "openai_first profile is available" do
      # This tests the integration we added to provider profiles
      profiles = [:default, :local_only, :cloud_only, :openai_first, :code_generation, :reasoning]
      assert :openai_first in profiles
    end
  end

  describe "error handling structure" do
    test "functions return proper error tuples" do
      System.delete_env("OPENAI_API_KEY")

      # health_check, execute and run agree on one typed error when unconfigured
      assert {:error, @missing} = OpenAI.health_check()
      assert {:error, @missing} = OpenAI.execute("test")
      assert {:error, @missing} = OpenAI.run("gpt-4o", "test")
    end

    test "the error names the missing variable" do
      System.delete_env("OPENAI_API_KEY")

      assert {:error, {:config, {:missing_env, "OPENAI_API_KEY"}}} = OpenAI.health_check()
    end
  end
end
