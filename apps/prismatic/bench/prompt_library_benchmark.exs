# Prompt Library Benchee benchmark suite (Phase 10 skeleton).
#
# Run with:
#
#     mix run --no-start apps/prismatic/bench/prompt_library_benchmark.exs
#
# `--no-start` is deliberate: every module benchmarked here is a PURE function
# (content hashing, variable validation, safe rendering, cache-key derivation,
# output-contract validation). None of them touch the Repo, so we skip booting
# the full umbrella (which costs minutes) and only load the code paths we need.
# The `%Version{}` structs are constructed directly as struct literals — no DB
# row is loaded.
#
# Scope (mission §22.1 "Validation/rendering" + "Cache: key generation"):
#   - ContentHash.compute/1        — deterministic content hashing
#   - VariableValidator.validate/3 — typed variable value validation/coercion
#   - Renderer.render/3            — safe {{identifier}} template rendering
#   - RenderCacheKey.compute/3     — render cache-key derivation
#   - OutputContract.validate/2    — output contract validation
#
# This skeleton benchmarks ONLY local/pure-function code paths — it never makes
# a live provider call (mirroring the platform's existing
# PrismaticWeb.LLM.Providers.OpenRouterBenchmarks convention).
#
# Requirements (already declared in apps/prismatic/mix.exs, dev+test):
#   - {:benchee, "~> 1.3"}
#   - {:benchee_html, "~> 1.0"}
#   - {:ex_json_schema, ...}  (for the json_schema output contract)

# :crypto is used by ContentHash/RenderCacheKey; ExJsonSchema drives the
# json_schema output-contract path. Ensure they are up under `--no-start`.
{:ok, _} = Application.ensure_all_started(:crypto)
{:ok, _} = Application.ensure_all_started(:ex_json_schema)

alias Prismatic.PromptLibrary.ContentHash
alias Prismatic.PromptLibrary.OutputContract
alias Prismatic.PromptLibrary.Renderer
alias Prismatic.PromptLibrary.RenderCacheKey
alias Prismatic.PromptLibrary.VariableValidator
alias Prismatic.PromptLibrary.Version

# ---------------------------------------------------------------------------
# Fixture builders (representative, constructed directly — no DB, no fixtures).
# ---------------------------------------------------------------------------

# A `variable_schema` of `n` required string variables (string keys, "type" set).
build_schema = fn n ->
  Map.new(1..n, fn i -> {"var_#{i}", %{"type" => "string", "required" => true}} end)
end

# A fully-valid `supplied` map matching a schema of `n` string variables.
build_supplied = fn n ->
  Map.new(1..n, fn i -> {"var_#{i}", "value_#{i}"} end)
end

# An INVALID `supplied` map for a string schema: integers instead of strings,
# so every variable fails type validation (exercises the error-collection path).
build_invalid_supplied = fn n ->
  Map.new(1..n, fn i -> {"var_#{i}", i} end)
end

# A template string referencing every variable in an `n`-variable schema.
build_template = fn n ->
  1..n
  |> Enum.map_join(" ", fn i -> "{{var_#{i}}}" end)
end

# A version-shaped plain map (for ContentHash, which accepts a struct OR a map).
build_version_map = fn n ->
  %{
    system_template: "You are a helpful assistant.",
    user_template: build_template.(n),
    variable_schema: build_schema.(n),
    defaults: %{"tone" => "neutral"},
    output_contract: %{"type" => "plain_text"}
  }
end

# A real %Version{} struct suitable for Renderer/RenderCacheKey.
build_version = fn attrs ->
  struct(Version, attrs)
end

# --- content-hash fixtures ---
content_small = build_version_map.(5)
content_medium = build_version_map.(25)
content_large = build_version_map.(100)

# --- variable-validation fixtures ---
schema_small = build_schema.(5)
schema_medium = build_schema.(25)
schema_large = build_schema.(100)

supplied_small = build_supplied.(5)
supplied_medium = build_supplied.(25)
supplied_large = build_supplied.(100)

invalid_supplied_medium = build_invalid_supplied.(25)

# --- rendering fixtures ---
render_version_small =
  build_version.(%{
    variable_schema: build_schema.(5),
    user_template: "Hello #{build_template.(5)}."
  })

render_vars_small = build_supplied.(5)

render_version_medium =
  build_version.(%{
    variable_schema: build_schema.(25),
    system_template: "System context: #{build_template.(25)}",
    developer_template: "Developer notes: #{build_template.(25)}",
    user_template: "User request referencing #{build_template.(25)}",
    assistant_prefill_template: "Assistant prefill: #{build_template.(25)}"
  })

render_vars_medium = build_supplied.(25)

# --- cache-key fixtures ---
cache_schema_plain = build_schema.(10)

cache_schema_sensitive =
  cache_schema_plain
  |> Map.put("api_key", %{"type" => "string", "required" => true, "sensitive" => true})

cache_version_plain = build_version.(%{variable_schema: cache_schema_plain})
cache_version_sensitive = build_version.(%{variable_schema: cache_schema_sensitive})

cache_resolved_plain = build_supplied.(10)
cache_resolved_sensitive = Map.put(cache_resolved_plain, "api_key", "sk-super-secret-value")

# --- output-contract fixtures ---
oc_plain_contract = %{"type" => "plain_text"}
oc_plain_text = "This is a plain text model response with a few sentences of content."

oc_json_contract = %{"type" => "json_object"}
oc_json_text = ~s({"status":"ok","score":0.92,"tags":["a","b","c"],"nested":{"k":"v"}})

oc_schema_contract = %{
  "type" => "json_schema",
  "schema" => %{
    "type" => "object",
    "properties" => %{
      "name" => %{"type" => "string"},
      "age" => %{"type" => "integer", "minimum" => 0}
    },
    "required" => ["name"]
  }
}

oc_schema_text = ~s({"name":"Alice","age":30})

# ---------------------------------------------------------------------------
# Benchee configuration (mirrors the app's house style: Console formatter,
# warmup/time options). HTML output is written under tmp/benchmarks/ per the
# mission's §22.4 artifact convention.
# ---------------------------------------------------------------------------

artifact_dir = Path.join(["tmp", "benchmarks"])
File.mkdir_p!(artifact_dir)

run = fn label, scenarios, html_basename ->
  IO.puts("\n=== #{label} ===\n")

  Benchee.run(
    scenarios,
    warmup: 1,
    time: 2,
    memory_time: 1,
    formatters: [
      Benchee.Formatters.Console,
      {Benchee.Formatters.HTML, file: Path.join(artifact_dir, "#{html_basename}.html")}
    ]
  )
end

IO.puts("Prompt Library benchmark suite — pure-function paths only\n")

# --- Content hashing ---
run.(
  "ContentHash.compute/1",
  %{
    "content_hash (small, 5-field map)" => fn -> ContentHash.compute(content_small) end,
    "content_hash (medium, 25-var schema)" => fn -> ContentHash.compute(content_medium) end,
    "content_hash (large, 100-var schema)" => fn -> ContentHash.compute(content_large) end
  },
  "content_hash"
)

# --- Variable validation ---
run.(
  "VariableValidator.validate/3",
  %{
    "validate (small, 5 valid)" => fn ->
      VariableValidator.validate(schema_small, supplied_small)
    end,
    "validate (medium, 25 valid)" => fn ->
      VariableValidator.validate(schema_medium, supplied_medium)
    end,
    "validate (large, 100 valid)" => fn ->
      VariableValidator.validate(schema_large, supplied_large)
    end,
    "validate (medium, 25 invalid)" => fn ->
      VariableValidator.validate(schema_medium, invalid_supplied_medium)
    end
  },
  "variable_validation"
)

# --- Rendering ---
run.(
  "Renderer.render/3",
  %{
    "render (small, 5 vars, 1 role)" => fn ->
      Renderer.render(render_version_small, render_vars_small)
    end,
    "render (medium, 25 vars, 4 roles)" => fn ->
      Renderer.render(render_version_medium, render_vars_medium)
    end
  },
  "rendering"
)

# --- Cache key generation ---
run.(
  "RenderCacheKey.compute/3",
  %{
    "cache_key (no sensitive vars)" => fn ->
      RenderCacheKey.compute(cache_version_plain, cache_resolved_plain)
    end,
    "cache_key (with sensitive var, keyed-HMAC path)" => fn ->
      RenderCacheKey.compute(cache_version_sensitive, cache_resolved_sensitive)
    end
  },
  "cache_key"
)

# --- Output contract validation ---
run.(
  "OutputContract.validate/2",
  %{
    "output_contract (plain_text)" => fn ->
      OutputContract.validate(oc_plain_contract, oc_plain_text)
    end,
    "output_contract (json_object)" => fn ->
      OutputContract.validate(oc_json_contract, oc_json_text)
    end,
    "output_contract (json_schema)" => fn ->
      OutputContract.validate(oc_schema_contract, oc_schema_text)
    end
  },
  "output_contract"
)

IO.puts("\nPrompt Library benchmark suite complete.")
IO.puts("HTML reports written under #{artifact_dir}/")
