defmodule PrismaticOllama.ModelsTest do
  use ExUnit.Case, async: true

  alias PrismaticOllama.Models

  doctest PrismaticOllama.Models

  # ── list/0 ───────────────────────────────────────────────────────────

  describe "list/0" do
    test "returns {:ok, models} as list" do
      {:ok, models} = Models.list()
      assert is_list(models)
    end

    test "returns 2 models from mock" do
      {:ok, models} = Models.list()
      assert length(models) == 2
    end

    test "models have name field" do
      {:ok, models} = Models.list()
      assert Enum.all?(models, fn m -> is_binary(m.name) end)
    end

    test "models have size field as integer" do
      {:ok, models} = Models.list()
      assert Enum.all?(models, fn m -> is_integer(m.size) end)
    end

    test "models have digest field" do
      {:ok, models} = Models.list()
      assert Enum.all?(models, fn m -> is_binary(m.digest) end)
    end

    test "models have modified_at field" do
      {:ok, models} = Models.list()
      assert Enum.all?(models, fn m -> is_binary(m.modified_at) end)
    end

    test "models have details field as map" do
      {:ok, models} = Models.list()
      assert Enum.all?(models, fn m -> is_map(m.details) end)
    end

    test "first model is qwen2.5-coder:7b" do
      {:ok, [first | _]} = Models.list()
      assert first.name == "qwen2.5-coder:7b"
      assert first.size == 4_700_000_000
    end

    test "second model is llama3:8b" do
      {:ok, [_, second]} = Models.list()
      assert second.name == "llama3:8b"
      assert second.size == 4_600_000_000
    end

    test "returns {:error, {:unexpected_response, _}} for unexpected response format" do
      Process.put(:mock_get_mode, :tags_unexpected)

      {:error, {:unexpected_response, unexpected}} = Models.list()
      assert is_map(unexpected)
    after
      Process.delete(:mock_get_mode)
    end

    test "returns {:error, reason} when HTTP client returns error" do
      Process.put(:mock_get_mode, :error)

      {:error, reason} = Models.list()
      assert reason == "mock_error"
    after
      Process.delete(:mock_get_mode)
    end
  end

  # ── info/1 ───────────────────────────────────────────────────────────

  describe "info/1" do
    test "returns {:ok, info} with modelfile" do
      {:ok, info} = Models.info("qwen2.5-coder:7b")
      assert is_binary(info.modelfile)
      assert info.modelfile == "FROM qwen2.5-coder:7b"
    end

    test "returns parameters as binary" do
      {:ok, info} = Models.info("test-model")
      assert is_binary(info.parameters)
      assert info.parameters == "temperature 0.7"
    end

    test "returns template as binary" do
      {:ok, info} = Models.info("test-model")
      assert is_binary(info.template)
      assert info.template == "{{ .Prompt }}"
    end

    test "returns details as map" do
      {:ok, info} = Models.info("test-model")
      assert is_map(info.details)
      assert info.details["format"] == "gguf"
      assert info.details["family"] == "llama"
    end

    test "returns model_info as map" do
      {:ok, info} = Models.info("test-model")
      assert is_map(info.model_info)
      assert info.model_info["general.architecture"] == "llama"
    end

    test "modelfile includes the model name" do
      {:ok, info} = Models.info("my-custom-model")
      assert info.modelfile == "FROM my-custom-model"
    end

    test "raises FunctionClauseError for non-binary model name" do
      assert_raise FunctionClauseError, fn ->
        Models.info(:not_a_string)
      end
    end

    test "returns {:error, reason} when HTTP client returns error" do
      {:error, reason} = Models.info("__error__")
      assert reason == "mock_error"
    end
  end

  # ── pull/1 ───────────────────────────────────────────────────────────

  describe "pull/1" do
    test "returns {:ok, result} with success status" do
      {:ok, result} = Models.pull("llama3:8b")
      assert result.status == "success"
    end

    test "returns model name in result" do
      {:ok, result} = Models.pull("llama3:8b")
      assert result.model == "llama3:8b"
    end

    test "works with any model name" do
      {:ok, result} = Models.pull("phi3:mini")
      assert result.status == "success"
      assert result.model == "phi3:mini"
    end

    test "raises FunctionClauseError for non-binary model name" do
      assert_raise FunctionClauseError, fn ->
        Models.pull(123)
      end
    end

    test "returns {:error, {:unexpected_response, _}} for unexpected response format" do
      {:error, {:unexpected_response, unexpected}} = Models.pull("__unexpected__")
      assert is_map(unexpected)
    end

    test "returns {:error, reason} when HTTP client returns error" do
      {:error, reason} = Models.pull("__error__")
      assert reason == "mock_error"
    end
  end

  # ── parse_model/1 ───────────────────────────────────────────────────

  describe "parse_model/1" do
    test "parses a complete model map" do
      raw = %{
        "name" => "llama3:8b",
        "size" => 4_000_000,
        "digest" => "abc123",
        "modified_at" => "2025-01-01T00:00:00Z",
        "details" => %{"format" => "gguf"}
      }

      parsed = Models.parse_model(raw)
      assert parsed.name == "llama3:8b"
      assert parsed.size == 4_000_000
      assert parsed.digest == "abc123"
      assert parsed.modified_at == "2025-01-01T00:00:00Z"
      assert parsed.details == %{"format" => "gguf"}
    end

    test "uses defaults for missing fields" do
      parsed = Models.parse_model(%{})
      assert parsed.name == "unknown"
      assert parsed.size == 0
      assert parsed.digest == ""
      assert parsed.modified_at == ""
      assert parsed.details == %{}
    end

    test "handles partial map" do
      parsed = Models.parse_model(%{"name" => "partial-model"})
      assert parsed.name == "partial-model"
      assert parsed.size == 0
    end

    test "preserves details map content" do
      details = %{"format" => "gguf", "family" => "qwen2", "parameter_size" => "7B"}
      parsed = Models.parse_model(%{"details" => details})
      assert parsed.details == details
    end
  end
end
