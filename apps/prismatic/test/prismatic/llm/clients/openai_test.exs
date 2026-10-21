defmodule Prismatic.LLM.Clients.OpenAITest do
  @moduledoc """
  Tests for the OpenAI LLM client implementation.

  Every HTTP request is served by a `Req.Test` stub injected through
  `config :prismatic, Prismatic.LLM.Clients.OpenAI, req_options: [...]`; no test
  opens a socket. The suite is `async: false` because it mutates the
  `OPENAI_API_KEY` environment variable and application env; `setup` restores both.

  This suite covers:
  - Chat completions through `execute/2` and `run/3` (success, 4xx, 5xx, transport
    and decode failures)
  - Request mapping (model, prompt, bearer token)
  - The typed configuration error for a missing or empty API key, with no fallback
    to `Prismatic.LLM.Clients.Local` and no HTTP call
  - Health checks
  """

  use ExUnit.Case, async: false

  alias Prismatic.LLM.Clients.OpenAI

  @stub OpenAI

  @valid_response %{
    "choices" => [
      %{"message" => %{"content" => "Hello! How can I help you today?", "role" => "assistant"}}
    ],
    "usage" => %{"prompt_tokens" => 10, "completion_tokens" => 8, "total_tokens" => 18},
    "model" => "gpt-4o"
  }

  @missing {:config, {:missing_env, "OPENAI_API_KEY"}}
  @empty {:config, {:empty_env, "OPENAI_API_KEY"}}

  setup do
    original_api_key = System.get_env("OPENAI_API_KEY")
    original_app_env = Application.fetch_env(:prismatic, OpenAI)

    Application.put_env(:prismatic, OpenAI, req_options: [plug: {Req.Test, @stub}])

    on_exit(fn ->
      if original_api_key do
        System.put_env("OPENAI_API_KEY", original_api_key)
      else
        System.delete_env("OPENAI_API_KEY")
      end

      case original_app_env do
        {:ok, value} -> Application.put_env(:prismatic, OpenAI, value)
        :error -> Application.delete_env(:prismatic, OpenAI)
      end
    end)

    :ok
  end

  describe "execute/2 with an API key" do
    setup do
      System.put_env("OPENAI_API_KEY", "sk-test-key")
      :ok
    end

    test "returns the completion and sends model, prompt and bearer token" do
      stub_json(200, @valid_response)

      assert {:ok, result} = OpenAI.execute("Hello, world!", %{temperature: 0.7})
      assert result.response == "Hello! How can I help you today?"
      assert result.model == "gpt-4o"
      assert result.usage["total_tokens"] == 18

      assert_received {:openai_request, "POST", "/v1/chat/completions", body, auth}
      assert body["model"] == "gpt-4o"
      assert body["messages"] == [%{"role" => "user", "content" => "Hello, world!"}]
      assert auth == ["Bearer sk-test-key"]
    end

    test "accepts a map with a :prompt key and a mapped model" do
      stub_json(200, @valid_response)

      assert {:ok, _result} = OpenAI.execute(%{prompt: "from map"}, %{model: "gpt-4o-mini"})

      assert_received {:openai_request, "POST", _path, body, _auth}
      assert body["model"] == "gpt-4o-mini"
      assert [%{"content" => "from map"}] = body["messages"]
    end

    test "returns the OpenAI error message for a 4xx response" do
      stub_json(400, error_body("invalid_request_error", "Invalid model specified"))

      assert {:error, reason} = OpenAI.execute("test")
      assert reason =~ "OpenAI API error 400 (invalid_request_error)"
      assert reason =~ "Invalid model specified"
    end

    test "returns the rate-limit error for a 429 response" do
      stub_json(429, error_body("rate_limit_exceeded", "Rate limit exceeded."))

      assert {:error, reason} = OpenAI.execute("test")
      assert reason =~ "OpenAI API error 429 (rate_limit_exceeded)"
    end

    test "returns the server error for a 5xx response" do
      stub_json(500, error_body("server_error", "The server is currently overloaded."))

      assert {:error, reason} = OpenAI.execute("test")
      assert reason =~ "OpenAI API error 500 (server_error)"
    end

    test "keeps a non-JSON error body in the error string" do
      Req.Test.stub(@stub, fn conn ->
        conn |> Plug.Conn.put_status(502) |> Req.Test.text("Bad Gateway")
      end)

      assert {:error, "OpenAI API error 502: Bad Gateway"} = OpenAI.execute("test")
    end

    test "returns a decode error for an invalid JSON 200 body" do
      Req.Test.stub(@stub, &Req.Test.text(&1, "invalid json"))

      assert {:error, reason} = OpenAI.execute("test")
      assert reason =~ "JSON decode failed"
    end

    test "returns a transport error without retrying" do
      test_pid = self()

      # :timeout is a transient transport error, so any retry setting that retries
      # a POST (retry: :transient, a custom fun) would hit the stub again. Counting
      # the hits is what makes "without retrying" an assertion.
      Req.Test.stub(@stub, fn conn ->
        send(test_pid, :openai_hit)
        Req.Test.transport_error(conn, :timeout)
      end)

      assert {:error, reason} = OpenAI.execute("test")
      assert reason =~ "HTTP request failed"
      assert_received :openai_hit
      refute_received :openai_hit
    end
  end

  describe "run/3 with an API key" do
    setup do
      System.put_env("OPENAI_API_KEY", "sk-test-key")
      :ok
    end

    test "returns text and normalized usage" do
      stub_json(200, @valid_response)

      assert {:ok, response, usage} =
               OpenAI.run("gpt-4o", "Capital of France?", temperature: 0.5, max_tokens: 50)

      assert response == "Hello! How can I help you today?"
      assert usage == %{input_tokens: 10, output_tokens: 8, total_tokens: 18}

      assert_received {:openai_request, "POST", _path, body, _auth}
      assert body["stream"] == false
      assert body["max_tokens"] == 50
    end

    test "passes an unknown model through unchanged" do
      stub_json(200, @valid_response)

      assert {:ok, _response, _usage} = OpenAI.run("custom-fine-tuned-model", "test")

      assert_received {:openai_request, "POST", _path, body, _auth}
      assert body["model"] == "custom-fine-tuned-model"
    end

    test "returns the error string for a 5xx response" do
      stub_json(503, error_body("server_error", "Service unavailable"))

      assert {:error, reason} = OpenAI.run("gpt-4o", "test")
      assert reason =~ "OpenAI API error 503 (server_error)"
    end

    test "is reachable through Prismatic.LLM.Client.run/3 on the legacy path" do
      stub_json(200, @valid_response)

      opts = [model: "gpt-4o", use_router: false]

      assert {:ok, "Hello! How can I help you today?", %{total_tokens: 18}} =
               Prismatic.LLM.Client.run(:openai, "test prompt", opts)
    end
  end

  describe "missing or empty API key" do
    setup do
      test_pid = self()

      Req.Test.stub(@stub, fn conn ->
        send(test_pid, :unexpected_openai_request)
        Req.Test.json(conn, @valid_response)
      end)

      :ok
    end

    test "execute/2 returns the typed config error when the key is unset" do
      System.delete_env("OPENAI_API_KEY")

      result = OpenAI.execute("test")

      assert {:error, @missing} = result
      refute match?({:ok, %{response: _}}, result), "a Local mock response came back"
      refute_received :unexpected_openai_request
    end

    test "execute/2 returns the typed config error when the key is empty" do
      System.put_env("OPENAI_API_KEY", "")

      result = OpenAI.execute(%{prompt: "test"}, %{model: "gpt-4o-mini"})

      assert {:error, @empty} = result
      refute match?({:ok, _}, result), "a Local mock response came back"
      refute_received :unexpected_openai_request
    end

    test "run/3 returns the typed config error and never streams" do
      System.put_env("OPENAI_API_KEY", "")
      test_pid = self()

      stream_fun = fn chunk -> send(test_pid, {:chunk, chunk}) end

      result = OpenAI.run("gpt-4o", "test", stream: stream_fun)

      assert {:error, @empty} = result
      refute match?({:ok, _, _}, result), "a Local mock response came back"
      refute_receive {:chunk, _}, 300
      refute_received :unexpected_openai_request
    end

    test "Prismatic.LLM.Client.run/3 passes the typed error through" do
      System.delete_env("OPENAI_API_KEY")

      assert {:error, @missing} = Prismatic.LLM.Client.run(:openai, "test", use_router: false)
    end
  end

  describe "health_check/1" do
    test "returns :ok when the key is configured, without an HTTP call" do
      System.put_env("OPENAI_API_KEY", "sk-test-key")
      assert :ok = OpenAI.health_check()
    end

    test "returns the same typed config error as execute/2 and run/3" do
      System.delete_env("OPENAI_API_KEY")
      assert {:error, @missing} = OpenAI.health_check()

      System.put_env("OPENAI_API_KEY", "")
      assert {:error, @empty} = OpenAI.health_check([])
    end
  end

  describe "list_models/0" do
    test "returns the supported models" do
      models = OpenAI.list_models()

      for model <- ["gpt-4o", "gpt-4o-mini", "gpt-4-turbo", "gpt-3.5-turbo"] do
        assert model in models
      end
    end
  end

  defp stub_json(status, body) do
    test_pid = self()

    Req.Test.stub(@stub, fn conn ->
      {:ok, raw, conn} = Plug.Conn.read_body(conn)
      auth = Plug.Conn.get_req_header(conn, "authorization")
      send(test_pid, {:openai_request, conn.method, conn.request_path, Jason.decode!(raw), auth})

      conn
      |> Plug.Conn.put_status(status)
      |> Req.Test.json(body)
    end)
  end

  defp error_body(type, message), do: %{"error" => %{"type" => type, "message" => message}}
end
