defmodule Prismatic.Prompts.Library do
  @moduledoc """
  Contract for prompt storage/search. Real storage intentionally unspecified.
  """

  @type prompt :: map()
  @type id :: term()
  @type opts :: Keyword.t()

  @spec search(String.t(), opts) :: {:ok, list(prompt)} | {:error, term()}
  def search(_query, _opts \\ []) do
    raise "Prompts.Library.search/2 NOT IMPLEMENTED"
  end

  @spec get!(id) :: prompt
  def get!(_id) do
    raise "Prompts.Library.get!/1 NOT IMPLEMENTED"
  end

  @spec upsert(prompt) :: {:ok, prompt} | {:error, term()}
  def upsert(_prompt) do
    raise "Prompts.Library.upsert/1 NOT IMPLEMENTED"
  end
end
