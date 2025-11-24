# Stub modules for Prismatic infrastructure components
# Only compile if the real modules are not available

unless Code.ensure_loaded?(Prismatic.Kernel.Blackboard) do
  defmodule Prismatic.Kernel.Blackboard do
    @moduledoc """
    Stub implementation for Prismatic.Kernel.Blackboard.
    """

    @compile {:autoload, false}

    def put(_namespace, _key, _value) do
      :ok
    end

    def get(_namespace, _key) do
      {:error, :not_found}
    end

    def delete(_namespace, _key) do
      :ok
    end
  end
end

unless Code.ensure_loaded?(Prismatic.Mycelium.DirectChannel) do
  defmodule Prismatic.Mycelium.DirectChannel do
    @moduledoc """
    Stub implementation for Prismatic.Mycelium.DirectChannel.
    """

    @compile {:autoload, false}

    def broadcast(_channel, _message) do
      :ok
    end

    def subscribe(_channel) do
      {:ok, self()}
    end
  end
end

unless Code.ensure_loaded?(Prismatic.LLM.Client) do
  defmodule Prismatic.LLM.Client do
    @moduledoc """
    Stub implementation for Prismatic.LLM.Client.
    """

    @compile {:autoload, false}

    def run(_provider, _prompt, _opts \\ []) do
      {:error, :not_implemented}
    end
  end
end

unless Code.ensure_loaded?(Prismatic.LLM.Router) do
  defmodule Prismatic.LLM.Router do
    @moduledoc """
    Stub implementation for Prismatic.LLM.Router.
    """

    @compile {:autoload, false}

    def route_request(_request) do
      {:error, :not_implemented}
    end

    def select_provider(_criteria) do
      {:error, :no_providers}
    end

    def list_providers() do
      []
    end

    def health_check(_provider) do
      {:error, :not_implemented}
    end
  end
end

unless Code.ensure_loaded?(Prismatic.MCP.Exec.Server) do
  defmodule Prismatic.MCP.Exec.Server do
    @moduledoc """
    Stub implementation for Prismatic.MCP.Exec.Server.
    """

    @compile {:autoload, false}

    def start_link(_opts \\ []) do
      {:error, :not_implemented}
    end

    def stats() do
      %{requests: 0, errors: 0, uptime: 0}
    end
  end
end

unless Code.ensure_loaded?(Prismatic.MCP.Tools) do
  defmodule Prismatic.MCP.Tools do
    @moduledoc """
    Stub implementation for Prismatic.MCP.Tools.
    """

    @compile {:autoload, false}

    def list_all() do
      []
    end
  end
end
