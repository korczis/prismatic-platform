defmodule Prismatic.PromptLibrary.Evaluation.Case do
  @moduledoc """
  A single golden-dataset evaluation case (Phase 8).

  An evaluation case bundles the *inputs* used to render+execute a prompt with
  the *deterministic assertions* that its output must satisfy. It is the atomic
  unit consumed by `Prismatic.PromptLibrary.Evaluation.Run`.

  This is genuinely new capability: prior to Phase 8 the platform had no
  golden-dataset / deterministic-assertion evaluation framework. The nearest
  prior art scored execution *mechanics* (latency/cost/reliability) or was an
  LLM-as-judge scoped to a single product feature — neither asserts output
  *correctness*, which is exactly what these cases encode.

  ## Fields

  - `:id` — stable identifier for the case (`String.t()`)
  - `:variables` — map of inputs used to render+execute the prompt (`map()`)
  - `:expected` — optional canonical expected value (`term() | nil`); assertions
    may reference it, but the framework does not interpret it directly
  - `:assertions` — list of deterministic assertion specs (`[map()]`), each a
    JSON-ish map like `%{"type" => "contains", "substring" => "hello"}`; see
    `Prismatic.PromptLibrary.Evaluation.Assertions`
  - `:metadata` — free-form context map (`map()`), e.g. tags/source/notes

  ## Construction

  `new/1` treats its input as *untrusted* (cases are frequently built from
  external JSON/data files). It never raises: bad input comes back as
  `{:error, %Prismatic.PromptLibrary.Error{code: :evaluation_error}}`.
  """

  alias Prismatic.PromptLibrary.Error

  @type assertion :: map()

  @type t :: %__MODULE__{
          id: String.t(),
          variables: map(),
          expected: term() | nil,
          assertions: [assertion()],
          metadata: map()
        }

  @enforce_keys [:id, :variables]
  defstruct [:id, :variables, :expected, assertions: [], metadata: %{}]

  @doc """
  Builds an evaluation case from an untrusted attribute map or keyword list.

  Required:

  - `:id` (or `"id"`) — non-empty string
  - `:variables` (or `"variables"`) — a map

  Optional:

  - `:expected` / `"expected"` — any term (default `nil`)
  - `:assertions` / `"assertions"` — a list of maps (default `[]`)
  - `:metadata` / `"metadata"` — a map (default `%{}`)

  Returns `{:ok, t()}` or `{:error, %Prismatic.PromptLibrary.Error{}}`.

  ## Examples

      iex> {:ok, c} = Prismatic.PromptLibrary.Evaluation.Case.new(%{
      ...>   "id" => "greeting-1",
      ...>   "variables" => %{"name" => "Ada"},
      ...>   "assertions" => [%{"type" => "contains", "substring" => "Ada"}]
      ...> })
      iex> c.id
      "greeting-1"

      iex> Prismatic.PromptLibrary.Evaluation.Case.new(%{"variables" => %{}})
      {:error, %Prismatic.PromptLibrary.Error{code: :evaluation_error}} = _
  """
  @spec new(map() | keyword()) :: {:ok, t()} | {:error, Error.t()}
  def new(attrs) when is_list(attrs) do
    if Keyword.keyword?(attrs) do
      new(Map.new(attrs))
    else
      {:error, invalid("evaluation case attributes must be a map or keyword list")}
    end
  end

  def new(attrs) when is_map(attrs) do
    with {:ok, id} <- fetch_id(attrs),
         {:ok, variables} <- fetch_variables(attrs),
         {:ok, assertions} <- fetch_assertions(attrs) do
      {:ok,
       %__MODULE__{
         id: id,
         variables: variables,
         expected: fetch(attrs, :expected, nil),
         assertions: assertions,
         metadata: normalize_metadata(fetch(attrs, :metadata, %{}))
       }}
    end
  end

  def new(_other),
    do: {:error, invalid("evaluation case attributes must be a map or keyword list")}

  # --- validation helpers ---

  defp fetch_id(attrs) do
    case fetch(attrs, :id, nil) do
      id when is_binary(id) ->
        if String.trim(id) == "" do
          {:error, invalid("evaluation case :id must be a non-empty string")}
        else
          {:ok, id}
        end

      _ ->
        {:error, invalid("evaluation case :id is required and must be a string")}
    end
  end

  defp fetch_variables(attrs) do
    case fetch(attrs, :variables, nil) do
      variables when is_map(variables) -> {:ok, variables}
      _ -> {:error, invalid("evaluation case :variables is required and must be a map")}
    end
  end

  defp fetch_assertions(attrs) do
    case fetch(attrs, :assertions, []) do
      assertions when is_list(assertions) -> {:ok, assertions}
      _ -> {:error, invalid("evaluation case :assertions must be a list")}
    end
  end

  defp normalize_metadata(metadata) when is_map(metadata), do: metadata
  defp normalize_metadata(_other), do: %{}

  # Accepts both atom and string keys (untrusted external data may use either).
  defp fetch(attrs, key, default) do
    case Map.fetch(attrs, key) do
      {:ok, value} ->
        value

      :error ->
        case Map.fetch(attrs, Atom.to_string(key)) do
          {:ok, value} -> value
          :error -> default
        end
    end
  end

  defp invalid(message), do: Error.new(:evaluation_error, message)
end
