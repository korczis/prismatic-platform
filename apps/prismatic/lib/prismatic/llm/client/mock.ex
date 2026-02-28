defmodule Prismatic.LLM.Client.Mock do
  @moduledoc """
  Mock LLM client for testing and development.

  Wraps `Prismatic.LLM.Clients.Local` to provide the interface expected by
  the `Prismatic.LLM` facade. Returns deterministic responses without external API calls.
  """

  require Logger

  @doc """
  Send a mock chat request.

  Delegates to `Prismatic.LLM.Clients.Local.run/3` and wraps the response
  in the format expected by the facade.
  """
  @spec chat(list(map()), keyword()) ::
          {:ok, %{content: String.t(), model: String.t(), usage: map()}} | {:error, term()}
  def chat(messages, opts \\ []) do
    prompt = extract_user_message(messages)

    {:ok, response_text, usage} = Prismatic.LLM.Clients.Local.run("local-mock-v1.0", prompt, opts)

    {:ok,
     %{
       content: response_text,
       model: "local-mock-v1.0",
       usage: %{
         input_tokens: Map.get(usage, :input_tokens, 0),
         output_tokens: Map.get(usage, :output_tokens, 0),
         total_tokens: Map.get(usage, :total_tokens, 0)
       }
     }}
  end

  @doc "Streaming is not supported by the mock client."
  @spec stream_chat(list(map()), keyword()) :: {:error, :not_supported}
  def stream_chat(_messages, _opts \\ []), do: {:error, :not_supported}

  @doc "Returns a fixed-dimension zero embedding vector."
  @spec embed(String.t() | list(String.t()), keyword()) :: {:ok, [float()]}
  def embed(_text, _opts \\ []) do
    {:ok, List.duplicate(0.0, 384)}
  end

  @doc "Mock health check always returns `:ok`."
  @spec health_check() :: :ok
  def health_check, do: :ok

  @doc "Mock health check always returns `:ok` (with options)."
  @spec health_check(keyword()) :: :ok
  def health_check(_opts), do: :ok

  @doc "Returns the mock model."
  @spec list_models() :: {:ok, [map()]}
  def list_models, do: {:ok, [%{id: "local-mock-v1.0", name: "Local Mock"}]}

  @doc "Returns the mock model (with options)."
  @spec list_models(keyword()) :: {:ok, [map()]}
  def list_models(_opts), do: list_models()

  @doc "Estimate token count."
  @spec count_tokens(String.t(), keyword()) :: non_neg_integer()
  def count_tokens(text, _opts \\ []) do
    div(String.length(text), 4)
  end

  defp extract_user_message(messages) when is_list(messages) do
    messages
    |> Enum.filter(fn msg ->
      role = Map.get(msg, :role) || Map.get(msg, "role")
      role in ["user", :user]
    end)
    |> List.last()
    |> case do
      nil -> ""
      msg -> Map.get(msg, :content) || Map.get(msg, "content") || ""
    end
  end
end
