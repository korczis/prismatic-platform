defmodule PrismaticOllamaTest do
  use ExUnit.Case, async: true

  doctest PrismaticOllama

  # ── chat/2 ───────────────────────────────────────────────────────────

  describe "chat/2" do
    test "returns {:ok, response} with content" do
      {:ok, response} = PrismaticOllama.chat("Hello")
      assert is_binary(response.content)
      assert response.content == "Hello! I'm a local AI assistant."
    end

    test "returns model in response" do
      {:ok, response} = PrismaticOllama.chat("Hello")
      assert is_binary(response.model)
    end

    test "returns latency_ms as integer" do
      {:ok, response} = PrismaticOllama.chat("Hello")
      assert is_integer(response.latency_ms)
      assert response.latency_ms >= 0
    end

    test "accepts model option" do
      {:ok, response} = PrismaticOllama.chat("Hello", model: "llama3")
      assert response.model == "llama3"
    end

    test "returns context for conversation continuity" do
      {:ok, response} = PrismaticOllama.chat("Hello")
      assert response.context == [1, 2, 3]
    end

    test "returns eval_count and eval_duration" do
      {:ok, response} = PrismaticOllama.chat("Hello")
      assert response.eval_count == 42
      assert response.eval_duration == 500_000_000
    end
  end

  # ── generate/2 ───────────────────────────────────────────────────────

  describe "generate/2" do
    test "returns {:ok, response} with text" do
      {:ok, response} = PrismaticOllama.generate("Once upon a time")
      assert is_binary(response.text)
      assert response.text == "Generated text response from local model."
    end

    test "returns model in response" do
      {:ok, response} = PrismaticOllama.generate("Hello")
      assert is_binary(response.model)
    end

    test "returns latency_ms as integer" do
      {:ok, response} = PrismaticOllama.generate("Hello")
      assert is_integer(response.latency_ms)
    end

    test "accepts model option" do
      {:ok, response} = PrismaticOllama.generate("Hello", model: "llama3")
      assert response.model == "llama3"
    end
  end

  # ── embed/2 ──────────────────────────────────────────────────────────

  describe "embed/2" do
    test "returns {:ok, embedding} as list of floats" do
      {:ok, embedding} = PrismaticOllama.embed("hello world")
      assert is_list(embedding)
      assert Enum.all?(embedding, &is_float/1)
    end

    test "returns 10-element vector from mock" do
      {:ok, embedding} = PrismaticOllama.embed("test")
      assert length(embedding) == 10
    end
  end

  # ── list_models/0 ───────────────────────────────────────────────────

  describe "list_models/0" do
    test "returns {:ok, models} as list" do
      {:ok, models} = PrismaticOllama.list_models()
      assert is_list(models)
      assert length(models) == 2
    end

    test "models have expected structure" do
      {:ok, [model | _]} = PrismaticOllama.list_models()
      assert is_binary(model.name)
      assert is_integer(model.size)
      assert is_binary(model.digest)
      assert is_binary(model.modified_at)
      assert is_map(model.details)
    end
  end

  # ── model_info/1 ────────────────────────────────────────────────────

  describe "model_info/1" do
    test "returns {:ok, info} with modelfile" do
      {:ok, info} = PrismaticOllama.model_info("test-model")
      assert is_binary(info.modelfile)
      assert info.modelfile == "FROM test-model"
    end

    test "returns details as map" do
      {:ok, info} = PrismaticOllama.model_info("test-model")
      assert is_map(info.details)
    end

    test "returns parameters and template" do
      {:ok, info} = PrismaticOllama.model_info("test-model")
      assert is_binary(info.parameters)
      assert is_binary(info.template)
    end

    test "returns model_info field" do
      {:ok, info} = PrismaticOllama.model_info("test-model")
      assert is_map(info.model_info)
    end
  end

  # ── pull_model/1 ────────────────────────────────────────────────────

  describe "pull_model/1" do
    test "returns {:ok, result} with success status" do
      {:ok, result} = PrismaticOllama.pull_model("test-model")
      assert result.status == "success"
    end

    test "returns model name in result" do
      {:ok, result} = PrismaticOllama.pull_model("test-model")
      assert result.model == "test-model"
    end
  end

  # ── health/0 ────────────────────────────────────────────────────────

  describe "health/0" do
    test "returns {:ok, health} with :healthy status" do
      {:ok, health} = PrismaticOllama.health()
      assert health.status == :healthy
    end

    test "returns version as binary" do
      {:ok, health} = PrismaticOllama.health()
      assert is_binary(health.version)
      assert health.version == "0.5.4"
    end

    test "returns models_count as integer" do
      {:ok, health} = PrismaticOllama.health()
      assert is_integer(health.models_count)
      assert health.models_count == 2
    end

    test "returns base_url" do
      {:ok, health} = PrismaticOllama.health()
      assert is_binary(health.base_url)
    end
  end

  # ── version/0 ───────────────────────────────────────────────────────

  describe "version/0" do
    test "returns {:ok, version} as binary" do
      {:ok, version} = PrismaticOllama.version()
      assert is_binary(version)
      assert version == "0.5.4"
    end
  end

  # ── supported_operations/0 ──────────────────────────────────────────

  describe "supported_operations/0" do
    test "returns a list of atoms" do
      ops = PrismaticOllama.supported_operations()
      assert is_list(ops)
      assert Enum.all?(ops, &is_atom/1)
    end

    test "includes all expected operations" do
      ops = PrismaticOllama.supported_operations()
      assert :chat in ops
      assert :generate in ops
      assert :embed in ops
      assert :list_models in ops
      assert :model_info in ops
      assert :pull_model in ops
      assert :health in ops
      assert :version in ops
    end

    test "returns exactly 8 operations" do
      assert length(PrismaticOllama.supported_operations()) == 8
    end
  end

  # ── default_model/0 ─────────────────────────────────────────────────

  describe "default_model/0" do
    test "returns a non-empty binary" do
      model = PrismaticOllama.default_model()
      assert is_binary(model)
      assert byte_size(model) > 0
    end

    test "returns configured model" do
      assert PrismaticOllama.default_model() == "qwen2.5-coder:7b"
    end
  end
end
