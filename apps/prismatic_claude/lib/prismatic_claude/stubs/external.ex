# Stub modules for external dependencies
# Only compile if the real module is not available

unless Code.ensure_loaded?(Redix) do
  defmodule Redix do
    @moduledoc """
    Stub implementation for Redix (Redis client).

    This stub exists to resolve compilation warnings when Redix is not available.
    """

    @compile {:autoload, false}

    def command(_conn, _command) do
      {:error, :redix_stub_not_available}
    end

    def command!(_conn, _command) do
      raise "Redix.command!/2 is not implemented in prismatic_claude (stub)"
    end

    def pipeline(_conn, _commands) do
      {:error, :redix_stub_not_available}
    end

    def start_link(_opts \\ []) do
      {:error, :redix_stub_not_available}
    end
  end
end
