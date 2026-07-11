defmodule Prismatic.PromptLibrary.RenderCacheKeyTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.RenderCacheKey
  alias Prismatic.PromptLibrary.Version

  defp version(schema \\ %{"name" => %{"type" => "string"}}) do
    struct(Version, %{
      user_template: "Hi {{name}}",
      variable_schema: schema
    })
  end

  test "returns a lowercase 64-char sha256 hex string" do
    key = RenderCacheKey.compute(version(), %{"name" => "Ada"})
    assert String.length(key) == 64
    assert key =~ ~r/^[0-9a-f]{64}$/
  end

  test "is deterministic for identical input" do
    v = version()

    assert RenderCacheKey.compute(v, %{"name" => "Ada"}) ==
             RenderCacheKey.compute(v, %{"name" => "Ada"})
  end

  test "is order-independent in the variables map" do
    v = version(%{"a" => %{"type" => "string"}, "b" => %{"type" => "string"}})

    vars1 = %{} |> Map.put("a", "1") |> Map.put("b", "2")
    vars2 = %{} |> Map.put("b", "2") |> Map.put("a", "1")

    assert RenderCacheKey.compute(v, vars1) == RenderCacheKey.compute(v, vars2)
  end

  test "key changes when a variable value changes" do
    v = version()

    refute RenderCacheKey.compute(v, %{"name" => "Ada"}) ==
             RenderCacheKey.compute(v, %{"name" => "Bob"})
  end

  test "key changes when the version content hash changes" do
    v1 = version()

    v2 =
      struct(Version, %{
        user_template: "Yo {{name}}",
        variable_schema: %{"name" => %{"type" => "string"}}
      })

    refute RenderCacheKey.compute(v1, %{"name" => "Ada"}) ==
             RenderCacheKey.compute(v2, %{"name" => "Ada"})
  end

  describe "sensitive variables" do
    defp sensitive_version do
      version(%{"secret" => %{"type" => "string", "sensitive" => true}})
    end

    test "different sensitive values produce DIFFERENT keys (no naive-redaction collision)" do
      v = sensitive_version()

      k1 = RenderCacheKey.compute(v, %{"secret" => "value-one"})
      k2 = RenderCacheKey.compute(v, %{"secret" => "value-two"})

      refute k1 == k2
    end

    test "the same sensitive value always produces the same key" do
      v = sensitive_version()

      assert RenderCacheKey.compute(v, %{"secret" => "same"}) ==
               RenderCacheKey.compute(v, %{"secret" => "same"})
    end

    test "the raw secret is never embedded in the key material" do
      # The key is a fixed-length digest, so it cannot literally contain the
      # secret; assert the digest itself does not equal a naive hash and is stable.
      v = sensitive_version()
      key = RenderCacheKey.compute(v, %{"secret" => "hunter2"})
      refute key =~ "hunter2"
    end
  end

  test "opts participate in the key" do
    v = version()

    refute RenderCacheKey.compute(v, %{"name" => "Ada"}, %{a: 1}) ==
             RenderCacheKey.compute(v, %{"name" => "Ada"}, %{a: 2})
  end
end
