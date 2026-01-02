defmodule PrismaticClaude.Runtime.Adapter do
  @moduledoc """
  Runtime Adapter v2:
  - `dry_run/2` (unchanged) - no network calls.
  - `run/2` - real provider calls (Ollama, LM Studio, Anthropic) via Finch.
  Configuration via `Application.get_env(:prismatic_claude, ...)`.

  ## Providers

  - **Local**: Simple echo (no HTTP)
  - **Ollama**: Local LLM server (http://localhost:11434)
  - **LMStudio**: Local LLM server (http://localhost:1234)
  - **Anthropic**: Claude API (https://api.anthropic.com)

  ## Configuration

      config :prismatic_claude,
        ollama_base_url: "http://localhost:11434",
        lmstudio_base_url: "http://localhost:1234",
        anthropic_api_key: "sk-ant-..."
  """
  alias PrismaticClaude.Canon.AgentSpec

  @type run_opts :: %{
          vars: map(),
          messages: list(),
          stream?: boolean()
        }
  @type plan :: %{
          run_id: String.t(),
          provider: String.t(),
          model: String.t() | nil,
          input: %{system: String.t(), user: String.t(), vars: map()},
          policy: map()
        }
  @type provider_req :: %{provider: String.t(), model: String.t() | nil, payload: map()}

  # ========== v1 unchanged ==========
  @spec plan(term(), term()) :: term()
  @doc """
  Executes plan.

    iex> Anthropic.plan(match_1, [])
    result

    iex> Anthropic.plan(match_2, [])
    result

    iex> Anthropic.plan(match_3, [])
    result
  """
  def plan(%AgentSpec{} = a, opts) do
    vars = Map.new(Map.get(opts, :vars, %{}))
    run_id = "run_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))

    %{
      run_id: run_id,
      provider: a.provider_hint || "local",
      model: a.model_hint,
      input: %{system: a.prompt.system, user: a.prompt.user, vars: vars},
      policy: %{
        max_tokens: a.policy.max_tokens,
        temperature: a.policy.temperature,
        top_p: a.policy.top_p,
        stop: a.policy.stop
      }
    }
  end

  @spec build_request(term()) :: map() | struct()
  @doc """
  Builds request.

    iex> Anthropic.build_request(match_1)
    %{...}

    iex> Anthropic.build_request(match_2)
    %{...}

    iex> Anthropic.build_request(match_3)
    %{...}
  """
  def build_request(%{provider: "ollama"} = p), do: __MODULE__.Ollama.build(p)
  def build_request(%{provider: "lmstudio"} = p), do: __MODULE__.LMStudio.build(p)
  def build_request(%{provider: "anthropic"} = p), do: __MODULE__.Anthropic.build(p)
  def build_request(p), do: __MODULE__.Local.build(p)

  @spec dry_run(term(), term()) :: term()
  @doc """
  Executes dry run.

    iex> Anthropic.dry_run(arg_1, arg_1)
    result

    iex> Anthropic.dry_run(arg_2, arg_2)
    result

    iex> Anthropic.dry_run(arg_3, arg_3)
    result
  """
  def dry_run(agent, opts \\ %{}) do
    p = plan(agent, opts)
    :telemetry.execute([:prismatic_claude, :run, :start], %{at: System.monotonic_time()}, p)
    req = build_request(p)

    fake = %{
      "run_id" => p.run_id,
      "summary" => "dry-run only; no provider call",
      "first_tokens" => "…",
      "latency_ms" => 0
    }

    :telemetry.execute(
      [:prismatic_claude, :run, :finish],
      %{ok: true},
      Map.put(p, :provider_req, req)
    )

    {p, req, fake}
  end

  # ========== v2: real run ==========
  @doc """
  Performs actual request to provider and returns {plan, req, result_map}.
  No streaming (MVP), with simple latency measurement.
  """
  @spec run(term(), term()) :: term()
  def run(agent, opts \\ %{}) do
    p = plan(agent, opts)
    :telemetry.execute([:prismatic_claude, :run, :start], %{at: System.monotonic_time()}, p)
    req = build_request(p)

    t0 = System.monotonic_time()

    result =
      case req.provider do
        "ollama" -> __MODULE__.Ollama.call(req)
        "lmstudio" -> __MODULE__.LMStudio.call(req)
        "anthropic" -> __MODULE__.Anthropic.call(req)
        _local -> __MODULE__.Local.call(req)
      end

    latency_ms = System.convert_time_unit(System.monotonic_time() - t0, :native, :millisecond)
    out = Map.put(result, "latency_ms", latency_ms)

    :telemetry.execute(
      [:prismatic_claude, :run, :finish],
      %{ok: true},
      Map.merge(p, %{provider_req: req, latency_ms: latency_ms})
    )

    {p, req, out}
  end

  # ===== Providers =====

  defmodule Local do
    @moduledoc """
    Local provider adapter for runtime LLM interactions.

    Handles local LLM model configurations and payload building
    for local inference engines like Ollama.
    """

    @spec build(term()) :: term()
    def build(p) do
      %{
        provider: "local",
        model: p.model || "llama3.1",
        payload: base_payload(p)
      }
    end

    @spec base_payload(term()) :: term()
    @doc """
    Executes base payload.

    iex> Anthropic.base_payload(arg_1)
    result

    iex> Anthropic.base_payload(arg_2)
    result

    iex> Anthropic.base_payload(arg_3)
    result
    """
    def base_payload(p) do
      %{"prompt" => prompt(p), "options" => p.policy}
    end

    @spec prompt(term()) :: term()
    @doc """
    Executes prompt.

    iex> Anthropic.prompt(arg_1)
    result

    iex> Anthropic.prompt(arg_2)
    result

    iex> Anthropic.prompt(arg_3)
    result
    """
    def prompt(p) do
      p.input.system <> "\n\n" <> render_user(p.input.user, p.input.vars)
    end

    @spec render_user(term(), term()) :: term()
    @doc """
    Executes render user.

    iex> Anthropic.render_user(arg_1, arg_1)
    result

    iex> Anthropic.render_user(arg_2, arg_2)
    result

    iex> Anthropic.render_user(arg_3, arg_3)
    result
    """
    def render_user(tpl, vars) do
      Enum.reduce(vars, tpl, fn {k, v}, acc ->
        String.replace(acc, "<#{k}>", to_string(v))
      end)
    end

    @spec call(term()) :: term()
    @doc """
    Executes call.

    iex> Anthropic.call(arg_1)
    result

    iex> Anthropic.call(arg_2)
    result

    iex> Anthropic.call(arg_3)
    result
    """
    def call(req) do
      %{"output" => "[LOCAL] " <> String.slice(req.payload["prompt"], 0, 80)}
    end
  end

  defmodule Ollama do
    @moduledoc """
    Ollama adapter for local LLM execution.
    """

    @spec build(term()) :: term()
    def build(p) do
      %{
        provider: "ollama",
        model: p.model || "llama3.1",
        payload: %{
          "model" => p.model || "llama3.1",
          "prompt" => PrismaticClaude.Runtime.Adapter.Local.prompt(p),
          "options" => %{
            "temperature" => p.policy.temperature,
            "num_predict" => p.policy.max_tokens
          }
        }
      }
    end

    @spec call(term()) :: term()
    def call(%{payload: payload} = _req) do
      base = Application.get_env(:prismatic_claude, :ollama_base_url, "http://localhost:11434")
      url = base <> "/api/generate"
      PrismaticClaude.Runtime.Adapter.http_post_json(url, payload)
    end
  end

  defmodule LMStudio do
    @moduledoc """
    LM Studio adapter for local LLM inference via OpenAI-compatible API.
    """

    @spec build(term()) :: term()
    def build(p) do
      %{
        provider: "lmstudio",
        model: p.model || "local",
        payload: %{
          "messages" => [
            %{"role" => "system", "content" => p.input.system},
            %{
              "role" => "user",
              "content" =>
                PrismaticClaude.Runtime.Adapter.Local.render_user(p.input.user, p.input.vars)
            }
          ],
          "temperature" => p.policy.temperature,
          "max_tokens" => p.policy.max_tokens
        }
      }
    end

    @spec call(term()) :: term()
    def call(%{payload: payload} = _req) do
      base = Application.get_env(:prismatic_claude, :lmstudio_base_url, "http://localhost:1234")
      url = base <> "/v1/chat/completions"
      PrismaticClaude.Runtime.Adapter.http_post_json(url, payload)
    end
  end

  defmodule Anthropic do
    @moduledoc """
    Anthropic Claude API adapter for production LLM inference.
    """

    @spec build(term()) :: term()
    def build(p) do
      %{
        provider: "anthropic",
        model: p.model || "claude-3-5-haiku-latest",
        payload: %{
          "model" => p.model || "claude-3-5-haiku-latest",
          "system" => p.input.system,
          "messages" => [
            %{
              "role" => "user",
              "content" =>
                PrismaticClaude.Runtime.Adapter.Local.render_user(p.input.user, p.input.vars)
            }
          ],
          "max_tokens" => p.policy.max_tokens
        }
      }
    end

    @spec call(term()) :: term()
    def call(%{payload: payload} = _req) do
      url = "https://api.anthropic.com/v1/messages"
      key = Application.fetch_env!(:prismatic_claude, :anthropic_api_key)

      hdrs = [
        {"content-type", "application/json"},
        {"x-api-key", key},
        {"anthropic-version", "2023-06-01"}
      ]

      PrismaticClaude.Runtime.Adapter.http_post_json(url, payload, hdrs)
    end
  end

  # ========== HTTP helper (Finch) ==========
  @spec http_post_json(term(), term(), term()) :: term()
  @doc """
  Executes http post json.

    iex> Anthropic.http_post_json("https://example.com/1", arg_1, arg_1)
    result

    iex> Anthropic.http_post_json("https://example.com/2", arg_2, arg_2)
    result

    iex> Anthropic.http_post_json("https://example.com/3", arg_3, arg_3)
    result
  """
  def http_post_json(url, payload, extra_headers \\ []) do
    body = Jason.encode!(payload)
    headers = [{"content-type", "application/json"} | extra_headers]
    req = Finch.build(:post, url, headers, body)

    case Finch.request(req, PrismaticClaude.Finch) do
      {:ok, %Finch.Response{status: s, body: b}} when s in 200..299 ->
        case Jason.decode(b) do
          {:ok, j} -> j
          _ -> %{"raw" => b}
        end

      {:ok, %Finch.Response{status: s, body: b}} ->
        %{"error" => %{"status" => s, "body" => b}}

      {:error, reason} ->
        %{"error" => to_string(reason)}
    end
  end
end
