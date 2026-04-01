defmodule Prismatic.LLM.Response do
  @moduledoc """
  Normalized LLM response struct returned by all provider adapters.

  Every adapter must translate its provider-specific response format
  into this struct before returning. This ensures uniform handling in
  the router, telemetry, and consumer layers.

  ## Examples

      iex> Prismatic.LLM.Response.success("Hello!", provider: :ollama, model: "llama3:8b")
      %Prismatic.LLM.Response{status: :ok, content: "Hello!", provider: :ollama, ...}

      iex> Prismatic.LLM.Response.error(:timeout, "Request timed out after 30s")
      %Prismatic.LLM.Response{status: :error, error: %Prismatic.LLM.Error{...}}
  """

  alias Prismatic.LLM.Error

  @type t :: %__MODULE__{
          status: :ok | :error,
          content: String.t() | nil,
          embeddings: [float()] | [[float()]] | nil,
          provider: atom() | nil,
          model: String.t() | nil,
          request_id: String.t() | nil,
          usage: usage() | nil,
          latency_ms: non_neg_integer() | nil,
          metadata: map(),
          error: Error.t() | nil,
          created_at: integer()
        }

  @type usage :: %{
          optional(:input_tokens) => non_neg_integer(),
          optional(:output_tokens) => non_neg_integer(),
          optional(:total_tokens) => non_neg_integer()
        }

  defstruct [
    :status,
    :content,
    :embeddings,
    :provider,
    :model,
    :request_id,
    :usage,
    :latency_ms,
    :error,
    metadata: %{},
    created_at: 0
  ]

  @doc "Create a successful response."
  @spec success(String.t(), keyword()) :: t()
  def success(content, opts \\ []) do
    %__MODULE__{
      status: :ok,
      content: content,
      provider: Keyword.get(opts, :provider),
      model: Keyword.get(opts, :model),
      request_id: Keyword.get(opts, :request_id),
      usage: Keyword.get(opts, :usage),
      latency_ms: Keyword.get(opts, :latency_ms),
      metadata: Keyword.get(opts, :metadata, %{}),
      created_at: System.monotonic_time(:millisecond)
    }
  end

  @doc "Create a successful embedding response."
  @spec embedding(float() | [float()] | [[float()]], keyword()) :: t()
  def embedding(embeddings, opts \\ []) do
    %__MODULE__{
      status: :ok,
      embeddings: embeddings,
      provider: Keyword.get(opts, :provider),
      model: Keyword.get(opts, :model),
      request_id: Keyword.get(opts, :request_id),
      latency_ms: Keyword.get(opts, :latency_ms),
      metadata: Keyword.get(opts, :metadata, %{}),
      created_at: System.monotonic_time(:millisecond)
    }
  end

  @doc "Create an error response from an `Error` struct or raw error data."
  @spec error(Error.t() | atom(), String.t() | nil) :: t()
  def error(err_or_code, message \\ nil)

  def error(%Error{} = err, _msg) do
    %__MODULE__{
      status: :error,
      error: err,
      provider: err.provider,
      created_at: System.monotonic_time(:millisecond)
    }
  end

  def error(code, message) when is_atom(code) do
    %__MODULE__{
      status: :error,
      error: Error.new(code, message),
      created_at: System.monotonic_time(:millisecond)
    }
  end

  @doc "Check if the response indicates success."
  @spec ok?(t()) :: boolean()
  def ok?(%__MODULE__{status: :ok}), do: true
  def ok?(_), do: false
end
