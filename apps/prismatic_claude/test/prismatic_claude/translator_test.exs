defmodule PrismaticClaude.TranslatorTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.{Translator, Validator}

  test "agent import minimal" do
    doc = %{
      "agent" => %{"name" => "Demo", "model" => "llama3.1", "traits" => ["terse"]},
      "prompt" => %{
        "system" => "You are terse.",
        "user" => "Hi",
        "vars" => %{"FOO" => %{"type" => "string"}}
      }
    }

    :ok = Validator.validate_all([%{path: "mem://a.yml", sha256: "x", kind: :agent, doc: doc}])
    canon = Translator.to_canonical([%{path: "mem://a.yml", sha256: "x", kind: :agent, doc: doc}])
    [agent] = canon.agents
    assert agent.name == "Demo"
    assert agent.prompt.vars["FOO"]["type"] == "string"
  end
end
