# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure value object
defmodule Prismatic.PrismaticUI.VisualContract do
  @moduledoc """
  Declarative spec describing a visualization frame.

  Used by `empty_visualization_frame/1` and downstream widgets (Chart.js,
  Cytoscape, p5, three) to hydrate JS hooks deterministically from the
  server. Acts as the contract LiveView <-> hook.

  ## Example

      iex> Prismatic.PrismaticUI.VisualContract.new(%{
      ...>   id: "system-health",
      ...>   kind: :chart,
      ...>   title: "Latency p95",
      ...>   data: %{series: []}
      ...> })
      %Prismatic.PrismaticUI.VisualContract{
        id: "system-health",
        kind: :chart,
        title: "Latency p95",
        description: nil,
        data: %{series: []},
        options: %{},
        hook: nil
      }
  """

  @enforce_keys [:id, :kind]
  defstruct [
    :id,
    :kind,
    :title,
    :description,
    :hook,
    data: %{},
    options: %{}
  ]

  @type kind :: Prismatic.PrismaticUI.visual_kind()

  @type t :: %__MODULE__{
          id: String.t(),
          kind: kind(),
          title: String.t() | nil,
          description: String.t() | nil,
          data: map(),
          options: map(),
          hook: String.t() | nil
        }

  @doc "Builds a visual contract from a map or keyword list."
  @spec new(map() | keyword()) :: t()
  def new(attrs) when is_list(attrs), do: new(Map.new(attrs))

  def new(%{} = attrs) do
    %__MODULE__{
      id: Map.fetch!(attrs, :id),
      kind: Map.fetch!(attrs, :kind),
      title: Map.get(attrs, :title),
      description: Map.get(attrs, :description),
      data: Map.get(attrs, :data, %{}),
      options: Map.get(attrs, :options, %{}),
      hook: Map.get(attrs, :hook)
    }
    |> validate!()
  end

  @doc """
  Returns the default phx-hook name for the given kind.

  Hooks themselves are not built in this foundation pass — these names
  reserve the integration point.
  """
  @spec default_hook(kind()) :: String.t()
  def default_hook(:chart), do: "Chart"
  def default_hook(:graph), do: "RelationshipGraph"
  def default_hook(:cytoscape), do: "PowerGraphCytoscape"
  def default_hook(:p5), do: "AcademyP5GenericHook"
  def default_hook(:three), do: "LandingHero3D"

  defp validate!(%__MODULE__{kind: kind} = contract) do
    if kind in Prismatic.PrismaticUI.visual_kinds() do
      contract
    else
      raise ArgumentError,
            "invalid kind #{inspect(kind)} for VisualContract; expected one of #{inspect(Prismatic.PrismaticUI.visual_kinds())}"
    end
  end
end
