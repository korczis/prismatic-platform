defmodule Prismatic.Prompts.Core.Types.Version do
  @moduledoc """
  Immutable prompt version with semantic versioning.
  """

  @type t :: %__MODULE__{
          prompt_id: String.t(),
          version: String.t(),
          checksum: String.t(),
          author: String.t(),
          message: String.t(),
          created_at: DateTime.t(),
          content: String.t(),
          metadata: map()
        }

  @enforce_keys [:prompt_id, :version, :checksum, :content]
  defstruct [
    :prompt_id,
    :version,
    :checksum,
    :author,
    :message,
    :content,
    created_at: nil,
    metadata: %{}
  ]

  @doc """
  Generates checksum for prompt content.
  """
  @spec generate_checksum(String.t()) :: String.t()
  def generate_checksum(content) do
    :crypto.hash(:sha256, content)
    |> Base.encode16(case: :lower)
  end
end
