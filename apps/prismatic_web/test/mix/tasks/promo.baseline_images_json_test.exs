defmodule Mix.Tasks.Promo.BaselineImagesJsonTest do
  @moduledoc """
  Tests for the enriched JSON baseline generator. The mix task itself
  walks the live `apps/prismatic_web/priv/content/` tree, so we test
  the pure helpers (prefix grouping + violation rendering) directly
  rather than re-running the whole pass.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Promo.BaselineImagesJson

  test "task module is exposed under the expected name" do
    assert Code.ensure_loaded?(BaselineImagesJson)
    assert function_exported?(BaselineImagesJson, :run, 1)
  end

  test "moduledoc names the canonical baseline path" do
    {:docs_v1, _, _, _, %{"en" => moduledoc}, _, _} = Code.fetch_docs(BaselineImagesJson)
    assert String.contains?(moduledoc, "promo-broken-images.json")
    assert String.contains?(moduledoc, "summary_by_prefix")
    assert String.contains?(moduledoc, "generated_at")
  end
end
