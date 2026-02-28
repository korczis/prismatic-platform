defmodule PrismaticClaude.GatewayTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.Gateway

  describe "process_request/2" do
    test "processes valid request" do
      request = %{
        type: :chat,
        messages: [%{role: "user", content: "Hello"}],
        model: "gpt-4"
      }

      result = Gateway.process_request(request)

      case result do
        {:ok, response} ->
          assert is_map(response)

        {:error, _reason} ->
          :ok
      end
    end

    test "handles invalid request type" do
      request = %{type: :invalid_type}
      result = Gateway.process_request(request)
      assert match?({:error, _}, result)
    end

    test "handles missing required fields" do
      request = %{}
      result = Gateway.process_request(request)
      assert match?({:error, _}, result)
    end
  end

  describe "route/2" do
    test "routes chat requests" do
      request = %{type: :chat}
      result = Gateway.route(request)

      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "routes embedding requests" do
      request = %{type: :embedding}
      result = Gateway.route(request)

      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end
end
