# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure value object
defmodule Prismatic.PrismaticUI.WidgetState do
  @moduledoc """
  Envelope describing the runtime state of a UI widget / panel.

  Allows LiveViews to push a single struct into a component's assigns and
  let the component decide whether to render content, a skeleton, an empty
  state, or an error banner.

  ## Lifecycle

      :initial -> :loading -> :ready
                          \\-> :empty
                          \\-> :error
  """

  @enforce_keys [:status]
  defstruct [
    :status,
    :error,
    :last_updated_at,
    :hint,
    payload: nil
  ]

  @type status :: :initial | :loading | :ready | :empty | :error

  @type t :: %__MODULE__{
          status: status(),
          payload: any(),
          error: term() | nil,
          last_updated_at: DateTime.t() | nil,
          hint: String.t() | nil
        }

  @valid_statuses [:initial, :loading, :ready, :empty, :error]

  @doc "Builds a widget state envelope."
  @spec new(map() | keyword()) :: t()
  def new(attrs) when is_list(attrs), do: new(Map.new(attrs))

  def new(%{} = attrs) do
    %__MODULE__{
      status: Map.get(attrs, :status, :initial),
      payload: Map.get(attrs, :payload),
      error: Map.get(attrs, :error),
      last_updated_at: Map.get(attrs, :last_updated_at),
      hint: Map.get(attrs, :hint)
    }
    |> validate!()
  end

  @doc "Returns true when the widget should render its content."
  @spec ready?(t()) :: boolean()
  def ready?(%__MODULE__{status: :ready}), do: true
  def ready?(_), do: false

  @doc "Returns true when the widget should render a loading skeleton."
  @spec loading?(t()) :: boolean()
  def loading?(%__MODULE__{status: status}) when status in [:initial, :loading], do: true
  def loading?(_), do: false

  @doc "Returns true when the widget should render its empty state."
  @spec empty?(t()) :: boolean()
  def empty?(%__MODULE__{status: :empty}), do: true
  def empty?(_), do: false

  @doc "Returns true when the widget should render an error banner."
  @spec error?(t()) :: boolean()
  def error?(%__MODULE__{status: :error}), do: true
  def error?(_), do: false

  defp validate!(%__MODULE__{status: status} = state) do
    if status in @valid_statuses do
      state
    else
      raise ArgumentError,
            "invalid status #{inspect(status)} for WidgetState; expected one of #{inspect(@valid_statuses)}"
    end
  end
end
