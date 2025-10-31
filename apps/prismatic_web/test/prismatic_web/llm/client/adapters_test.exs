defmodule PrismaticWeb.LLM.Client.AdaptersTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.Client.LlamaCPP
  alias PrismaticWeb.LLM.Client.LMStudio
  alias PrismaticWeb.LLM.Client.Ollama

  describe "Ollama adapter" do
    setup do
      {:ok, state} = Ollama.init(endpoint: "http://localhost:11434", timeout: 5000)
      {:ok, state: state}
    end

    test "init/1 initializes with correct state", %{state: state} do
      assert state.endpoint == "http://localhost:11434"
      assert state.timeout == 5000
      assert %DateTime{} = state.initialized_at
      assert state.req_client
    end

    test "health/1 returns health status structure", %{state: state} do
      health = Ollama.health(state)

      assert health.status in [:healthy, :degraded, :unhealthy]
      assert %DateTime{} = health.last_check
      assert health.endpoint == "http://localhost:11434"
    end

    test "models/1 returns error when service unavailable", %{state: state} do
      case Ollama.models(state) do
        {:ok, models} when is_list(models) ->
          # Service is running - verify model structure
          assert Enum.all?(models, fn model ->
                   Map.has_key?(model, :id) and
                     Map.has_key?(model, :name) and
                     Map.has_key?(model, :details)
                 end)

        {:error, error} ->
          # Service not running - verify error structure
          assert Map.has_key?(error, :type)
          assert Map.has_key?(error, :message)
          assert Map.has_key?(error, :context)
      end
    end
  end

  describe "LlamaCPP adapter" do
    setup do
      {:ok, state} = LlamaCPP.init(endpoint: "http://localhost:8080", timeout: 5000)
      {:ok, state: state}
    end

    test "init/1 initializes with correct state", %{state: state} do
      assert state.endpoint == "http://localhost:8080"
      assert state.timeout == 5000
      assert %DateTime{} = state.initialized_at
      assert state.req_client
    end

    test "health/1 returns health status structure", %{state: state} do
      health = LlamaCPP.health(state)

      assert health.status in [:healthy, :degraded, :unhealthy]
      assert %DateTime{} = health.last_check
      assert health.endpoint == "http://localhost:8080"
    end

    test "models/1 handles service unavailability", %{state: state} do
      case LlamaCPP.models(state) do
        {:ok, models} when is_list(models) ->
          assert Enum.all?(models, fn model ->
                   Map.has_key?(model, :id) and Map.has_key?(model, :name)
                 end)

        {:error, error} ->
          assert Map.has_key?(error, :type)
          assert Map.has_key?(error, :message)
      end
    end
  end

  describe "LMStudio adapter" do
    setup do
      {:ok, state} = LMStudio.init(endpoint: "http://localhost:1234", timeout: 5000)
      {:ok, state: state}
    end

    test "init/1 initializes with correct state", %{state: state} do
      assert state.endpoint == "http://localhost:1234"
      assert state.timeout == 5000
      assert %DateTime{} = state.initialized_at
      assert state.req_client
    end

    test "health/1 returns health status structure", %{state: state} do
      health = LMStudio.health(state)

      assert health.status in [:healthy, :degraded, :unhealthy]
      assert %DateTime{} = health.last_check
      assert health.endpoint == "http://localhost:1234"
    end

    test "models/1 handles service unavailability", %{state: state} do
      case LMStudio.models(state) do
        {:ok, models} when is_list(models) ->
          assert Enum.all?(models, fn model ->
                   Map.has_key?(model, :id) and Map.has_key?(model, :name)
                 end)

        {:error, error} ->
          assert Map.has_key?(error, :type)
          assert Map.has_key?(error, :message)
      end
    end
  end

  describe "Behavior compliance" do
    test "Ollama implements all required callbacks" do
      assert function_exported?(Ollama, :init, 1)
      assert function_exported?(Ollama, :models, 1)
      assert function_exported?(Ollama, :health, 1)
      assert function_exported?(Ollama, :stream, 3)
      assert function_exported?(Ollama, :complete, 2)
    end

    test "LlamaCPP implements all required callbacks" do
      assert function_exported?(LlamaCPP, :init, 1)
      assert function_exported?(LlamaCPP, :models, 1)
      assert function_exported?(LlamaCPP, :health, 1)
      assert function_exported?(LlamaCPP, :stream, 3)
      assert function_exported?(LlamaCPP, :complete, 2)
    end

    test "LMStudio implements all required callbacks" do
      assert function_exported?(LMStudio, :init, 1)
      assert function_exported?(LMStudio, :models, 1)
      assert function_exported?(LMStudio, :health, 1)
      assert function_exported?(LMStudio, :stream, 3)
      assert function_exported?(LMStudio, :complete, 2)
    end
  end
end
