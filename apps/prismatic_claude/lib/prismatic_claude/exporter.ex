defmodule PrismaticClaude.Exporter do
  @moduledoc """
  Export kanonických objektů zpět do .claude YAML (round-trip friendly).
  """
  alias PrismaticClaude.Canon.{AgentSpec, FlowSpec, Prompt}

  @spec write_all(term(), term(), term()) :: term()
  def write_all(%{agents: agents, flows: flows} = _canon, out_dir) do
    File.mkdir_p!(Path.join(out_dir, "agents"))
    File.mkdir_p!(Path.join(out_dir, "flows"))

    Enum.each(agents, &write_agent(&1, out_dir))
    Enum.each(flows, &write_flow(&1, out_dir))
    :ok
  end

  defp write_agent(%AgentSpec{} = a, out_dir) do
    doc = %{
      "agent" => %{
        "name" => a.name,
        "description" => a.description,
        "provider" => a.provider_hint,
        "model" => a.model_hint,
        "traits" => a.traits.list,
        "modalities" => a.modality_profile.values,
        "tools" => Enum.map(a.tools, & &1.name)
      },
      "prompt" => prompt_to_doc(a.prompt),
      "policy" => %{},
      "eval" => %{},
      "x-prismatic" => %{
        "uid" => a.uid,
        "slug" => a.slug,
        "source" => a.source_ref
      }
    }

    yaml = Ymlr.document!(doc)
    File.write!(Path.join([out_dir, "agents", "#{a.slug}.yaml"]), yaml)
  end

  defp write_flow(%FlowSpec{} = f, out_dir) do
    doc = %{
      "flow" => %{"name" => f.name, "description" => f.description},
      "steps" => f.steps,
      "policy" => %{},
      "eval" => %{},
      "x-prismatic" => %{"uid" => f.uid, "slug" => f.slug, "source" => f.source_ref}
    }

    yaml = Ymlr.document!(doc)
    File.write!(Path.join([out_dir, "flows", "#{f.slug}.yaml"]), yaml)
  end

  defp prompt_to_doc(%Prompt{system: s, user: u, vars: vars}) do
    %{"system" => s, "user" => u, "vars" => vars}
  end
end
