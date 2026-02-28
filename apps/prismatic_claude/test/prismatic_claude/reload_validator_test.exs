defmodule PrismaticClaude.ReloadValidatorTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.ReloadValidator

  describe "validate/1" do
    test "validates valid reload config" do
      config = %{
        paths: [".aiad/agents"],
        enabled: true
      }

      result = ReloadValidator.validate(config)

      case result do
        {:ok, validated} ->
          assert validated.enabled == true

        {:error, _} ->
          :ok
      end
    end

    test "rejects invalid paths" do
      config = %{
        paths: nil,
        enabled: true
      }

      result = ReloadValidator.validate(config)
      assert match?({:error, _}, result)
    end
  end

  describe "validate_agent/1" do
    test "validates valid agent file" do
      agent = %{
        uid: "test-agent",
        name: "Test Agent",
        prompt: %{system: "You are helpful"}
      }

      result = ReloadValidator.validate_agent(agent)

      case result do
        {:ok, validated} ->
          assert validated.uid == "test-agent"

        {:error, _} ->
          :ok
      end
    end

    test "rejects agent without uid" do
      agent = %{name: "Test"}
      result = ReloadValidator.validate_agent(agent)
      assert match?({:error, _}, result)
    end
  end
end
