defmodule Mix.Tasks.Llm.Health do
  @shortdoc "Check LLM backend health and configuration"

  @moduledoc """
  Check LLM backend health and configuration.

  Verifies that configured LLM backend (Ollama or LM Studio) is accessible,
  lists available models, and validates that the configured model exists.

  ## Usage

      mix llm.health

  ## Example Output

      🔍 LLM Health Check

      Backend: ollama
      Host: http://127.0.0.1:11434
      Model: llama3.1:8b
      OpenAI Compatible: true

      ✅ Ollama is running

      Available models (5):
        - llama3.1:8b
        - mistral:latest
        - codellama:7b
        - gemma2:9b
        - qwen2.5:7b

      ✅ Configured model 'llama3.1:8b' is available

  ## Configuration

  Set environment variables before running:

      export LLM_BACKEND=ollama
      export OLLAMA_MODEL=llama3.1:8b

  Or for LM Studio:

      export LLM_BACKEND=lmstudio
      export LMSTUDIO_MODEL=<your-model>
  """

  use Mix.Task

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(_args) do
    Mix.Task.run("app.start")

    backend = System.get_env("LLM_BACKEND")

    IO.puts("\n🔍 LLM Health Check\n")
    IO.puts("Backend: #{backend || "NOT CONFIGURED"}\n")

    case backend do
      "ollama" ->
        check_ollama()

      "lmstudio" ->
        check_lmstudio()

      nil ->
        IO.puts("❌ LLM_BACKEND not set\n")

        IO.puts("""
        Set environment variable:

          export LLM_BACKEND=ollama    # for Ollama
          export LLM_BACKEND=lmstudio  # for LM Studio

        Then run this command again.
        """)

      invalid ->
        IO.puts("❌ Invalid backend: #{invalid}\n")
        IO.puts("Valid values: ollama, lmstudio\n")
    end
  end

  defp check_ollama do
    host = System.get_env("OLLAMA_HOST", "http://127.0.0.1:11434")
    model = System.get_env("OLLAMA_MODEL")
    openai_compat = System.get_env("OLLAMA_OPENAI_COMPAT", "true") == "true"

    IO.puts("Host: #{host}")
    IO.puts("Model: #{model || "NOT CONFIGURED"}")
    IO.puts("OpenAI Compatible: #{openai_compat}\n")

    endpoint = if openai_compat, do: "/v1/models", else: "/api/tags"
    url = "#{host}#{endpoint}"

    case http_get(url, 5_000) do
      {:ok, 200, body} ->
        models = extract_ollama_models(body, openai_compat)

        IO.puts("✅ Ollama is running\n")
        IO.puts("Available models (#{length(models)}):")
        Enum.each(models, fn m -> IO.puts("  - #{m}") end)

        if model && model in models do
          IO.puts("\n✅ Configured model '#{model}' is available\n")
        else
          IO.puts("\n⚠️  Configured model '#{model}' NOT FOUND\n")

          IO.puts("""
          To download this model:

            ollama pull #{model}

          Or choose an available model from the list above and set:

            export OLLAMA_MODEL=<model-name>
          """)
        end

      {:ok, status, _body} ->
        IO.puts("❌ Ollama returned HTTP #{status}\n")

      {:error, :econnrefused} ->
        IO.puts("""
        ❌ Cannot connect to Ollama at #{host}

        Is Ollama running?

          ollama serve

        Check Ollama status:

          curl #{host}/api/tags
        """)

      {:error, reason} ->
        IO.puts("❌ Error: #{inspect(reason)}\n")
    end
  end

  defp check_lmstudio do
    host = System.get_env("LMSTUDIO_HOST", "http://127.0.0.1:1234")
    model = System.get_env("LMSTUDIO_MODEL")
    api_key = System.get_env("LMSTUDIO_API_KEY")

    IO.puts("Host: #{host}")
    IO.puts("Model: #{model || "NOT CONFIGURED"}")
    IO.puts("API Key: #{if api_key, do: "configured", else: "none"}\n")

    url = "#{host}/v1/models"
    headers = if api_key, do: [{"Authorization", "Bearer #{api_key}"}], else: []

    case http_get(url, 5_000, headers) do
      {:ok, 200, body} ->
        models = extract_lmstudio_models(body)

        IO.puts("✅ LM Studio is running\n")
        IO.puts("Available models (#{length(models)}):")
        Enum.each(models, fn m -> IO.puts("  - #{m}") end)

        if model && model in models do
          IO.puts("\n✅ Configured model '#{model}' is available\n")
        else
          IO.puts("\n⚠️  Configured model '#{model}' NOT FOUND\n")

          IO.puts("""
          Make sure a model is loaded in LM Studio, then set:

            export LMSTUDIO_MODEL=<model-name>

          Choose from the available models listed above.
          """)
        end

      {:ok, 401, _body} ->
        IO.puts("""
        ❌ Authentication failed

        LM Studio requires an API key. Set:

          export LMSTUDIO_API_KEY=<your-key>
        """)

      {:ok, status, _body} ->
        IO.puts("❌ LM Studio returned HTTP #{status}\n")

      {:error, :econnrefused} ->
        IO.puts("""
        ❌ Cannot connect to LM Studio at #{host}

        Is LM Studio running?

        1. Open LM Studio application
        2. Load a model
        3. Start the local server

        Check LM Studio status:

          curl #{host}/v1/models
        """)

      {:error, reason} ->
        IO.puts("❌ Error: #{inspect(reason)}\n")
    end
  end

  # HTTP helpers using Req (already in dependencies)

  defp http_get(url, timeout, headers \\ []) do
    case Req.get(url, headers: headers, receive_timeout: timeout) do
      {:ok, %{status: status, body: body}} ->
        {:ok, status, body}

      {:error, %{reason: reason}} ->
        {:error, reason}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    _error in [RuntimeError, ArgumentError] ->
      {:error, :connection_error}
  end

  # Model parsing helpers

  defp extract_ollama_models(body, true = _openai_compat) do
    # OpenAI-compatible format: {"data": [{"id": "model-name"}, ...]}
    case body do
      %{"data" => models} when is_list(models) ->
        Enum.map(models, & &1["id"])

      _ ->
        []
    end
  end

  defp extract_ollama_models(body, false = _openai_compat) do
    # Native Ollama format: {"models": [{"name": "model-name"}, ...]}
    case body do
      %{"models" => models} when is_list(models) ->
        Enum.map(models, & &1["name"])

      _ ->
        []
    end
  end

  defp extract_lmstudio_models(body) do
    # OpenAI-compatible format: {"data": [{"id": "model-name"}, ...]}
    case body do
      %{"data" => models} when is_list(models) ->
        Enum.map(models, & &1["id"])

      _ ->
        []
    end
  end
end
