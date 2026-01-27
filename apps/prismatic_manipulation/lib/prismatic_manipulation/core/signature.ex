defmodule PrismaticManipulation.Core.Signature do
  @moduledoc """
  Manipulation technique signature.

  A signature is a definitive pattern that identifies a specific
  manipulation technique when matched.
  """

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          pattern: Regex.t() | (term() -> boolean()),
          confidence_boost: float(),
          description: String.t()
        }

  defstruct [:id, :name, :pattern, :confidence_boost, :description]

  @doc """
  Check if signature matches content.

  Returns `{matched?, strength_data}`.
  """
  @spec check(t(), content :: term()) :: {boolean(), map()}
  def check(%__MODULE__{pattern: pattern}, content) when is_struct(pattern, Regex) do
    text = extract_text(content)

    if Regex.match?(pattern, text) do
      {true, %{pattern: inspect(pattern), matched: true}}
    else
      {false, %{pattern: inspect(pattern), matched: false}}
    end
  end

  def check(%__MODULE__{pattern: pattern}, content) when is_function(pattern, 1) do
    if pattern.(content) do
      {true, %{matched: true}}
    else
      {false, %{matched: false}}
    end
  end

  def check(%__MODULE__{}, _content) do
    {false, %{matched: false}}
  end

  defp extract_text(content) when is_binary(content), do: content
  defp extract_text(%{text: text}), do: text
  defp extract_text(%{raw: raw}), do: raw
  defp extract_text(content), do: inspect(content)
end
