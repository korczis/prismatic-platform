defmodule PrismaticManipulation.Core.Indicator do
  @moduledoc """
  Manipulation indicator definition.

  An indicator is a specific signal that may suggest manipulation,
  such as linguistic patterns, behavioral cues, or structural elements.
  """

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          type: :linguistic | :behavioral | :structural | :temporal,
          check_fn: (term() -> {boolean(), float()}),
          weight: float(),
          description: String.t()
        }

  defstruct [:id, :name, :type, :check_fn, :weight, :description]

  @doc """
  Check if indicator matches content.

  Returns `{matched?, strength}` where strength is 0.0-1.0.
  """
  @spec check(t(), content :: term()) :: {boolean(), map()}
  def check(%__MODULE__{check_fn: check_fn}, content) when is_function(check_fn, 1) do
    {matched, strength} = check_fn.(content)
    {matched, %{strength: strength}}
  end

  def check(%__MODULE__{}, _content) do
    {false, %{strength: 0.0}}
  end
end
