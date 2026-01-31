defmodule PrismaticApi.Discovery.EndpointDef do
  @moduledoc """
  Struct representing a discovered API endpoint.

  Built from introspection of a module's public function,
  including its typespec, documentation, and parameter metadata.
  """

  @type param_spec :: %{
          name: atom(),
          type: atom(),
          type_schema: map(),
          required: boolean(),
          doc: String.t() | nil,
          default: term()
        }

  @type t :: %__MODULE__{
          module: module(),
          function: atom(),
          arity: non_neg_integer(),
          app_name: String.t(),
          action_name: String.t(),
          http_method: :get | :post,
          doc: String.t() | nil,
          spec_ast: term(),
          param_specs: [param_spec()],
          parameters: [map()],
          return_spec: term(),
          has_opts_param: boolean()
        }

  @enforce_keys [:module, :function, :arity, :app_name, :action_name, :http_method]
  defstruct [
    :module,
    :function,
    :arity,
    :app_name,
    :action_name,
    :http_method,
    :doc,
    :spec_ast,
    :return_spec,
    param_specs: [],
    parameters: [],
    has_opts_param: false
  ]
end
