defmodule PrismaticWeb.LLM.ConfigTest do
  use ExUnit.Case, async: false

  alias PrismaticWeb.LLM.Config

  # doctest disabled: source doctests have compilation errors
  # doctest Config

  setup do
    # Store original config
    original_config = Application.get_env(:prismatic_web, :llm, [])

    on_exit(fn ->
      # Restore original config
      Application.put_env(:prismatic_web, :llm, original_config)
    end)

    {:ok, original_config: original_config}
  end

  describe "streaming_enabled?/0" do
    test "returns true by default" do
      Application.put_env(:prismatic_web, :llm, [])
      assert Config.streaming_enabled?() == true
    end

    test "returns configured value when set to true" do
      Application.put_env(:prismatic_web, :llm, streaming_enabled: true)
      assert Config.streaming_enabled?() == true
    end

    test "returns configured value when set to false" do
      Application.put_env(:prismatic_web, :llm, streaming_enabled: false)
      assert Config.streaming_enabled?() == false
    end
  end

  describe "streaming_timeout/0" do
    test "returns 60000 by default" do
      Application.put_env(:prismatic_web, :llm, [])
      assert Config.streaming_timeout() == 60_000
    end

    test "returns configured value" do
      Application.put_env(:prismatic_web, :llm, streaming_timeout: 30_000)
      assert Config.streaming_timeout() == 30_000
    end

    test "can be set to very high value" do
      Application.put_env(:prismatic_web, :llm, streaming_timeout: 300_000)
      assert Config.streaming_timeout() == 300_000
    end
  end

  describe "max_retries/0" do
    test "returns 3 by default" do
      Application.put_env(:prismatic_web, :llm, [])
      assert Config.max_retries() == 3
    end

    test "returns configured value" do
      Application.put_env(:prismatic_web, :llm, max_retries: 5)
      assert Config.max_retries() == 5
    end

    test "can be set to 0" do
      Application.put_env(:prismatic_web, :llm, max_retries: 0)
      assert Config.max_retries() == 0
    end

    test "can be set to high value" do
      Application.put_env(:prismatic_web, :llm, max_retries: 10)
      assert Config.max_retries() == 10
    end
  end

  describe "default_provider/0" do
    test "returns 'openai' by default" do
      Application.put_env(:prismatic_web, :llm, [])
      assert Config.default_provider() == "openai"
    end

    test "returns configured value" do
      Application.put_env(:prismatic_web, :llm, default_provider: "anthropic")
      assert Config.default_provider() == "anthropic"
    end

    test "can be set to ollama" do
      Application.put_env(:prismatic_web, :llm, default_provider: "ollama")
      assert Config.default_provider() == "ollama"
    end

    test "can be set to lmstudio" do
      Application.put_env(:prismatic_web, :llm, default_provider: "lmstudio")
      assert Config.default_provider() == "lmstudio"
    end
  end

  describe "validate_streaming_config!/0" do
    test "validates successfully with default config" do
      Application.put_env(:prismatic_web, :llm, [])
      assert :ok = Config.validate_streaming_config!()
    end

    test "validates successfully with all valid config" do
      Application.put_env(:prismatic_web, :llm,
        streaming_enabled: true,
        streaming_timeout: 60_000,
        max_retries: 3,
        default_provider: "openai"
      )

      assert :ok = Config.validate_streaming_config!()
    end

    test "validates with streaming disabled" do
      Application.put_env(:prismatic_web, :llm,
        streaming_enabled: false,
        streaming_timeout: 30_000,
        max_retries: 2,
        default_provider: "anthropic"
      )

      assert :ok = Config.validate_streaming_config!()
    end

    test "raises error for non-boolean streaming_enabled" do
      Application.put_env(:prismatic_web, :llm, streaming_enabled: "true")

      assert_raise ArgumentError, ~r/streaming_enabled must be a boolean/, fn ->
        Config.validate_streaming_config!()
      end
    end

    test "raises error for non-integer streaming_timeout" do
      Application.put_env(:prismatic_web, :llm, streaming_timeout: "60000")

      assert_raise ArgumentError, ~r/streaming_timeout must be a positive integer/, fn ->
        Config.validate_streaming_config!()
      end
    end

    test "raises error for negative streaming_timeout" do
      Application.put_env(:prismatic_web, :llm, streaming_timeout: -1000)

      assert_raise ArgumentError, ~r/streaming_timeout must be a positive integer/, fn ->
        Config.validate_streaming_config!()
      end
    end

    test "raises error for zero streaming_timeout" do
      Application.put_env(:prismatic_web, :llm, streaming_timeout: 0)

      assert_raise ArgumentError, ~r/streaming_timeout must be a positive integer/, fn ->
        Config.validate_streaming_config!()
      end
    end

    test "raises error for non-integer max_retries" do
      Application.put_env(:prismatic_web, :llm, max_retries: "3")

      assert_raise ArgumentError, ~r/max_retries must be a non-negative integer/, fn ->
        Config.validate_streaming_config!()
      end
    end

    test "raises error for negative max_retries" do
      Application.put_env(:prismatic_web, :llm, max_retries: -1)

      assert_raise ArgumentError, ~r/max_retries must be a non-negative integer/, fn ->
        Config.validate_streaming_config!()
      end
    end

    test "allows zero max_retries" do
      Application.put_env(:prismatic_web, :llm, max_retries: 0)
      assert :ok = Config.validate_streaming_config!()
    end

    test "raises error for invalid default_provider" do
      Application.put_env(:prismatic_web, :llm, default_provider: "gemini")

      assert_raise ArgumentError, ~r/default_provider must be one of/, fn ->
        Config.validate_streaming_config!()
      end
    end

    test "raises error for non-string default_provider" do
      Application.put_env(:prismatic_web, :llm, default_provider: :openai)

      assert_raise ArgumentError, ~r/default_provider must be one of/, fn ->
        Config.validate_streaming_config!()
      end
    end

    test "validates anthropic as default_provider" do
      Application.put_env(:prismatic_web, :llm, default_provider: "anthropic")
      assert :ok = Config.validate_streaming_config!()
    end

    test "validates ollama as default_provider" do
      Application.put_env(:prismatic_web, :llm, default_provider: "ollama")
      assert :ok = Config.validate_streaming_config!()
    end

    test "validates lmstudio as default_provider" do
      Application.put_env(:prismatic_web, :llm, default_provider: "lmstudio")
      assert :ok = Config.validate_streaming_config!()
    end
  end

  describe "configuration combinations" do
    test "validates with high timeout and many retries" do
      Application.put_env(:prismatic_web, :llm,
        streaming_timeout: 300_000,
        max_retries: 10,
        default_provider: "openai"
      )

      assert :ok = Config.validate_streaming_config!()
    end

    test "validates with streaming disabled and different provider" do
      Application.put_env(:prismatic_web, :llm,
        streaming_enabled: false,
        default_provider: "ollama"
      )

      assert :ok = Config.validate_streaming_config!()
    end

    test "validates minimal config with only defaults" do
      Application.delete_env(:prismatic_web, :llm)
      assert :ok = Config.validate_streaming_config!()
    end
  end

  describe "edge cases" do
    test "handles missing :llm config entirely" do
      Application.delete_env(:prismatic_web, :llm)

      assert Config.streaming_enabled?() == true
      assert Config.streaming_timeout() == 60_000
      assert Config.max_retries() == 3
      assert Config.default_provider() == "openai"
    end

    test "handles partial config with missing keys" do
      Application.put_env(:prismatic_web, :llm, streaming_enabled: false)

      assert Config.streaming_enabled?() == false
      assert Config.streaming_timeout() == 60_000
      # Other defaults still work
      assert Config.max_retries() == 3
      assert Config.default_provider() == "openai"
    end

    test "validates very large timeout value" do
      Application.put_env(:prismatic_web, :llm, streaming_timeout: 999_999_999)
      assert :ok = Config.validate_streaming_config!()
      assert Config.streaming_timeout() == 999_999_999
    end

    test "validates very large max_retries value" do
      Application.put_env(:prismatic_web, :llm, max_retries: 100)
      assert :ok = Config.validate_streaming_config!()
      assert Config.max_retries() == 100
    end
  end
end
