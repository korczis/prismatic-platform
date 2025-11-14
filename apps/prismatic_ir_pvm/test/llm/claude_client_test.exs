defmodule LLM.ClaudeClientTest do
  use ExUnit.Case, async: false

  alias LLM.{ClaudeClient, Config}

  describe "generate/2" do
    test "returns error when API key not configured" do
      # Clear environment variables
      System.delete_env("ANTHROPIC_API_KEY")

      assert {:error, error_msg} = ClaudeClient.generate("test prompt")
      assert error_msg =~ "Anthropic API key not configured"
    end

    @tag :integration
    @tag :skip
    test "generates IR from prompt with real API" do
      # This test requires ANTHROPIC_API_KEY to be set
      # Skip by default, run with: mix test --only integration

      case System.get_env("ANTHROPIC_API_KEY") do
        nil ->
          IO.puts("Skipping: ANTHROPIC_API_KEY not set")

        _key ->
          prompt = """
          Generate a simple IR for: "Fetch email data and analyze it"
          Return only JSON, no markdown.
          """

          assert {:ok, response} = ClaudeClient.generate(prompt, timeout: 30_000)
          assert is_binary(response)
          assert String.length(response) > 0
      end
    end
  end

  describe "test_connection/0" do
    test "returns error when API key not configured" do
      System.delete_env("ANTHROPIC_API_KEY")

      assert {:error, error_msg} = ClaudeClient.test_connection()
      assert error_msg =~ "Anthropic API key not configured"
    end

    @tag :integration
    @tag :skip
    test "connects to Claude API with valid key" do
      # This test requires ANTHROPIC_API_KEY to be set
      case System.get_env("ANTHROPIC_API_KEY") do
        nil ->
          IO.puts("Skipping: ANTHROPIC_API_KEY not set")

        _key ->
          assert :ok = ClaudeClient.test_connection()
      end
    end
  end

  describe "configuration" do
    test "loads Claude configuration" do
      config = Config.get(:claude)

      assert config[:endpoint] == "https://api.anthropic.com/v1/messages"
      assert config[:model] == "claude-3-5-sonnet-20241022"
      assert config[:max_tokens] == 4096
      assert is_list(config[:headers])
    end

    test "validates API key presence" do
      # Set a test API key
      System.put_env("ANTHROPIC_API_KEY", "sk-ant-test-key")

      assert :ok = Config.validate_api_key(:claude)

      # Clear it
      System.delete_env("ANTHROPIC_API_KEY")
    end
  end

  describe "error handling" do
    test "handles invalid responses gracefully" do
      # Without API key, should get configuration error
      System.delete_env("ANTHROPIC_API_KEY")

      assert {:error, _} = ClaudeClient.generate("test")
    end
  end
end
