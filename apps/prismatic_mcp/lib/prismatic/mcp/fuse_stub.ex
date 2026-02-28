defmodule Prismatic.MCP.FuseStub do
  @moduledoc """
  Stub/fallback implementation for :fuse Erlang circuit breaker API in case
  it's unavailable or fails to load in certain environments.

  This allows `:fuse.ok/1`, `:fuse.blow/1`, etc. to be called without compilation warnings or runtime crash.
  Intended as a compile-time/deployment workaround, NOT for production fault tolerance.

  Usage:
    - Add the following in MCP code where :fuse is uncertain:
      require Prismatic.MCP.FuseStub
      Prismatic.MCP.FuseStub.stub_fuse()

    - All :fuse.* calls will be defined as no-ops unless :fuse is available.

  Remove when :fuse is reliably available.
  """

  # inject this macro at the top-level of a module:
  defmacro stub_fuse do
    quote do
      unless Code.ensure_loaded?(:fuse) do
        defmodule :fuse do
          @moduledoc false

          def ok(_), do: :ok
          def blow(_), do: :ok
          def melt(_), do: :ok
          def ask(_, _), do: :ok
          def reset(_), do: :ok
          def install(_, _), do: :ok
          def remove(_), do: :ok
        end
      end
    end
  end
end
