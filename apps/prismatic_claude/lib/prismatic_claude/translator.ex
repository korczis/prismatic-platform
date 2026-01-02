defmodule PrismaticClaude.Translator do
  @moduledoc """
  Překlad .claude dokumentů do kanonického modelu. Round-trip friendly:
  - zachováváme source_ref (uri/hash/schema_ver)
  - proměnné v promptu mapujeme na EEx-like strukturu (bez runtime vazby)
  """
  alias PrismaticClaude.Util

  alias PrismaticClaude.Canon.{
    AgentSpec,
    FlowSpec,
    ToolSpec,
    Prompt,
    PolicySpec,
    EvalSpec,
    Traits,
    ModalityProfile
  }

  @spec to_canonical([map()]) :: %{
          agents: [AgentSpec.t()],
          flows: [FlowSpec.t()],
          tools: [ToolSpec.t()]
        }
  @spec to_canonical(term()) :: term()
  @doc """
  Converts to canonical given items.

    iex> PrismaticClaude.Translator.to_canonical(arg_1)
    converted_value

    iex> PrismaticClaude.Translator.to_canonical(arg_2)
    converted_value

    iex> PrismaticClaude.Translator.to_canonical(arg_3)
    converted_value
  """
  def to_canonical(items) do
    Enum.reduce(items, %{agents: [], flows: [], tools: []}, fn it, acc ->
      source_ref = %{
        uri: it.path,
        sha256: it.sha256,
        schema_version: "0.1",
        imported_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      case it.kind do
        :agent ->
          agent = build_agent(it.doc, source_ref)
          Map.update!(acc, :agents, &[agent | &1])

        :flow ->
          flow = build_flow(it.doc, source_ref)
          Map.update!(acc, :flows, &[flow | &1])

        :task ->
          # Task zatím ignor (nenutíme kanon, jen evidence)
          acc

        _ ->
          acc
      end
    end)
    |> Map.update!(:agents, &Enum.reverse/1)
    |> Map.update!(:flows, &Enum.reverse/1)
  end

  defp build_agent(%{"agent" => a, "prompt" => p} = _doc, source_ref) do
    name = a["name"] || "unnamed"
    uid = Util.uuid7()
    slug = Util.slug(name)

    %AgentSpec{
      uid: uid,
      slug: slug,
      name: name,
      description: a["description"],
      provider_hint: a["provider"],
      model_hint: a["model"],
      traits: %Traits{list: List.wrap(a["traits"] || []), meta: %{}},
      modality_profile: %ModalityProfile{values: a["modalities"] || %{}, meta: %{}},
      tools: Enum.map(List.wrap(a["tools"] || []), &tool_from/1),
      policy: %PolicySpec{},
      eval: %EvalSpec{metrics: %{}, thresholds: %{}},
      prompt: %Prompt{
        system: p["system"] || "",
        user: p["user"] || "",
        vars: Map.new(p["vars"] || %{})
      },
      source_ref: source_ref
    }
  end

  defp build_flow(%{"flow" => f} = doc, source_ref) do
    name = f["name"] || "unnamed_flow"
    uid = Util.uuid7()
    slug = Util.slug(name)

    %FlowSpec{
      uid: uid,
      slug: slug,
      name: name,
      description: f["description"],
      steps: List.wrap(doc["steps"] || []),
      policy: %PolicySpec{},
      eval: %EvalSpec{},
      source_ref: source_ref
    }
  end

  defp tool_from(%{"name" => name} = t) do
    %ToolSpec{
      uid: Util.uuid7(),
      slug: Util.slug(name),
      name: name,
      kind: t["kind"] || "mcp",
      config: t["config"] || %{},
      stub?: false,
      source_ref: nil
    }
  end

  defp tool_from(name) when is_binary(name) do
    %ToolSpec{
      uid: Util.uuid7(),
      slug: Util.slug(name),
      name: name,
      kind: "unknown",
      config: %{},
      stub?: true,
      source_ref: nil
    }
  end
end
