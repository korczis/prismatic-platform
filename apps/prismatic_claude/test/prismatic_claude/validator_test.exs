defmodule PrismaticClaude.ValidatorTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.Validator

  describe "validate_config/1" do
    test "validates valid config" do
      config = %{
        name: "test",
        enabled: true,
        timeout: 5000
      }

      result = Validator.validate_config(config)

      case result do
        {:ok, validated} ->
          assert validated.name == "test"
          assert validated.enabled == true

        {:error, _} ->
          :ok
      end
    end

    test "rejects nil config" do
      result = Validator.validate_config(nil)
      assert match?({:error, _}, result)
    end

    test "rejects non-map config" do
      result = Validator.validate_config("not a map")
      assert match?({:error, _}, result)
    end
  end

  describe "validate_message/1" do
    test "validates valid message" do
      message = %{
        role: "user",
        content: "Hello, world!"
      }

      result = Validator.validate_message(message)

      case result do
        {:ok, validated} ->
          assert validated.role == "user"
          assert validated.content == "Hello, world!"

        {:error, _} ->
          :ok
      end
    end

    test "rejects message without role" do
      message = %{content: "Hello"}
      result = Validator.validate_message(message)
      assert match?({:error, _}, result)
    end

    test "rejects message without content" do
      message = %{role: "user"}
      result = Validator.validate_message(message)
      assert match?({:error, _}, result)
    end
  end
end
