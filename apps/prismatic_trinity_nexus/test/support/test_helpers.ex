defmodule PrismaticTrinityNexus.TestHelpers do
  @moduledoc """
  Test helpers for Trinity Nexus tests.
  """

  alias PrismaticTrinityNexus.Investigation

  @doc """
  Builds an Investigation struct without persisting to the Registry.
  """
  def build_investigation(opts \\ []) do
    target = Keyword.get(opts, :target, "test-#{:rand.uniform(100_000)}.com")
    type = Keyword.get(opts, :type, :domain)

    %Investigation{
      id: "inv-#{:crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)}",
      target: target,
      type: type,
      priority: Keyword.get(opts, :priority, :normal),
      status: Keyword.get(opts, :status, :initializing),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      started_at: nil,
      completed_at: nil,
      metadata: Keyword.get(opts, :metadata, %{}),
      config: %{
        sources: Keyword.get(opts, :sources, ["whois", "dns_records"]),
        ai_models: Keyword.get(opts, :ai_models, [:claude_sonnet, :gpt4]),
        agents: Keyword.get(opts, :agents, ["network-intelligence-commander"]),
        options: []
      }
    }
  end
end
