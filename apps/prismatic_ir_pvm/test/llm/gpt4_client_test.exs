defmodule LLM.GPT4ClientTest do
  use ExUnit.Case, async: false

  alias LLM.{GPT4Client, Config}

  describe "generate/2" do
    test "returns error when API key not configured" do
      # Clear environment variables
      System.delete_env("OPENAI_API_KEY")

      assert {:error, error_msg} = GPT4Client.generate("test prompt")
      assert error_msg =~ "OpenAI API key not configured"
    end

    @tag :integration
    @tag :skip
    test "generates IR from prompt with real API" do
      # This test requires OPENAI_API_KEY to be set
      # Skip by default, run with: mix test --only integration

      case System.get_env("OPENAI_API_KEY") do
        nil ->
          IO.puts("Skipping: OPENAI_API_KEY not set")

        _key ->
          prompt = """
          Generate a simple IR for: "Fetch email data and analyze it"
          Return only JSON, no markdown.
          """

          assert {:ok, response} = GPT4Client.generate(prompt, timeout: 30_000)
          assert is_binary(response)
          assert String.length(response) > 0
      end
    end

    @tag :integration
    @tag :skip
    test "generates with JSON mode enabled" do
      case System.get_env("OPENAI_API_KEY") do
        nil ->
          IO.puts("Skipping: OPENAI_API_KEY not set")

        _key ->
          prompt = "Generate a JSON object with keys: name, age, city"

          assert {:ok, response} = GPT4Client.generate(prompt, json_mode: true, timeout: 30_000)
          assert is_binary(response)

          # Should be valid JSON
          assert {:ok, _parsed} = Jason.decode(response)
      end
    end
  end

  describe "test_connection/0" do
    test "returns error when API key not configured" do
      System.delete_env("OPENAI_API_KEY")

      assert {:error, error_msg} = GPT4Client.test_connection()
      assert error_msg =~ "OpenAI API key not configured"
    end

    @tag :integration
    @tag :skip
    test "connects to GPT-4 API with valid key" do
      # This test requires OPENAI_API_KEY to be set
      case System.get_env("OPENAI_API_KEY") do
        nil ->
          IO.puts("Skipping: OPENAI_API_KEY not set")

        _key ->
          assert :ok = GPT4Client.test_connection()
      end
    end
  end

  describe "configuration" do
    test "loads GPT-4 configuration" do
      config = Config.get(:gpt4)

      assert config[:endpoint] == "https://api.openai.com/v1/chat/completions"
      assert config[:model] == "gpt-4-turbo-preview"
      assert config[:max_tokens] == 4096
      assert is_list(config[:headers])
    end

    test "validates API key presence" do
      # Set a test API key
      System.put_env("OPENAI_API_KEY", "sk-test-key")

      assert :ok = Config.validate_api_key(:gpt4)

      # Clear it
      System.delete_env("OPENAI_API_KEY")
    end
  end

  describe "error handling" do
    test "handles invalid responses gracefully" do
      # Without API key, should get configuration error
      System.delete_env("OPENAI_API_KEY")

      assert {:error, _} = GPT4Client.generate("test")
    end
  end
end
