# Configure mock HTTP client for all tests -- no real Ollama needed
Application.put_env(:prismatic_ollama, :http_client, PrismaticOllama.HttpClient.Mock)
Application.put_env(:prismatic_ollama, :base_url, "http://localhost:0")
Application.put_env(:prismatic_ollama, :default_model, "qwen2.5-coder:7b")
Application.put_env(:prismatic_ollama, :embedding_model, "bge-m3")
Application.put_env(:prismatic_ollama, :timeout_ms, 5_000)

ExUnit.start(exclude: [:ollama_available])
