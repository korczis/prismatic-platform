# Temporary stub modules for Mycelium components
# These will be replaced with actual implementations

defmodule Prismatic.Mycelium.Signals do
  @moduledoc """
  Temporary stub for Mycelium Signals module.
  """

  def emit(_signal_type, _level, _metadata) do
    {:ok, :stubbed}
  end
end

defmodule Prismatic.Mycelium.AgentSociety do
  @moduledoc """
  Temporary stub for Mycelium AgentSociety module.
  """

  def claim_agent(_capabilities, _coordination_id) do
    {:ok, %{agent_id: "stub-agent", capabilities: []}}
  end

  def release_all_for_investigation(_coordination_id) do
    {:ok, :released}
  end
end

defmodule Prismatic.Mycelium.ResourceOptimizer do
  @moduledoc """
  Temporary stub for Mycelium ResourceOptimizer module.
  """

  def get_investigation_resources(_coordination_id) do
    {:ok, %{cpu: 50, memory: 1024, agents: 2}}
  end

  def update_investigation_metrics(_coordination_id, _metrics) do
    {:ok, :updated}
  end
end

defmodule Prismatic.Mycelium.Emergence do
  @moduledoc """
  Temporary stub for Mycelium Emergence module.
  """

  def detect_patterns(_pattern_type, _data) do
    {:ok, []}
  end
end

defmodule Prismatic.Mycelium.MCPBridge do
  @moduledoc """
  Temporary stub for Mycelium MCPBridge module.
  """

  def publish(_topic, _message) do
    {:ok, :published}
  end
end

defmodule Prismatic.MCP.Client do
  @moduledoc """
  Temporary stub for MCP Client module.
  """

  def call_tool(_tool_name, _params) do
    {:ok, %{result: "stubbed"}}
  end
end
