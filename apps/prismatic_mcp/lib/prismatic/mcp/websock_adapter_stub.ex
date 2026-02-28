defmodule Prismatic.MCP.WebSockAdapterStub do
  @moduledoc """
  Stub/fallback implementation for the :websock_adapter Erlang module.
  Enables compilation and development in environments where :websock_adapter
  is missing, broken, or incompatible.

  All core calls (connect, send_frame, close) become no-ops or Mocks.

  ## Usage

      # At the top of your module that references :websock_adapter
      require Prismatic.MCP.WebSockAdapterStub
      Prismatic.MCP.WebSockAdapterStub.stub_websock_adapter()

  This macro will define a fallback :websock_adapter module with dummy methods
  preventing undefined warning/errors during compilation.

  Remove once :websock_adapter is reliably available.

  DO NOT use this in prod – for local/dev/test/sandbox builds only!
  """

  defmacro stub_websock_adapter do
    quote do
      unless Code.ensure_loaded?(:websock_adapter) do
        defmodule :websock_adapter do
          @moduledoc false

          def connect(_url, _headers, _opts), do: {:ok, make_ref()}
          def send_frame(_conn, _frame), do: :ok
          def close(_conn), do: :ok
        end
      end
    end
  end
end
