defmodule Prismatic.OSINT.SourcesLoaderMeilisearchRegressionTest do
  @moduledoc """
  Regression test for BadMapError in `ensure_osint_index_exists/1`.

  Original bug (commit 1d559de7e0, fixed in this commit):
  Function assumed adapter had shape `%{host: ..., api_key: ...}` but
  PrismaticStorageMeilisearch.new/1 actually returns
  `{:ok, %{config: %{base_url: ..., api_key: ...}}}`. First access to
  `adapter.host` raised BadMapError on tuple, crashing OSINT initializer.

  Fix: Read connection config from `Application.get_env(:prismatic, :meilisearch)`
  directly instead of from the adapter struct (which has unstable shape).

  This test verifies the auto-init path doesn't raise on the tuple-wrapped
  adapter shape that PrismaticStorageMeilisearch.new/1 actually returns.
  Does NOT require live Meilisearch — uses Application config that exists
  in test env (host: "http://localhost:7700" default).
  """

  use ExUnit.Case, async: true

  alias Prismatic.OSINT.SourcesLoader

  describe "ensure_osint_index_exists/1 (regression for BadMapError)" do
    test "does not raise BadMapError when adapter is {:ok, map} tuple" do
      # The bug: ensure_osint_index_exists tried adapter.host on a tuple.
      # The fix: function ignores the adapter parameter and reads config
      # from Application.get_env. So passing ANY shape (including the
      # actual {:ok, %{config: %{base_url, api_key}}} tuple) must not
      # raise — it must instead return :ok or {:error, _} based on whether
      # the configured Meilisearch URL is reachable.

      tuple_shaped_adapter =
        {:ok,
         %{
           type: :meilisearch,
           config: %{
             base_url: "http://localhost:7700",
             api_key: "test-key",
             timeout: 30_000
           },
           healthy: true,
           initialized_at: DateTime.utc_now()
         }}

      # Call the function via a Task so we can capture the failure mode
      # (BadMapError would propagate as Task crash). Function is private
      # so we use :erlang.apply to bypass visibility — testing the fix
      # is more important than respecting privacy here.
      result =
        try do
          apply(SourcesLoader, :ensure_osint_index_exists, [tuple_shaped_adapter])
        rescue
          BadMapError ->
            flunk(
              "REGRESSION: ensure_osint_index_exists/1 raised BadMapError. " <>
                "The fix should make it tolerate any adapter shape by reading " <>
                "config from Application.get_env."
            )

          # Network errors (Meilisearch not running in test env) are
          # acceptable — we're testing shape tolerance, not connectivity.
          err in [Req.TransportError] ->
            {:error, err}
        end

      # Either :ok (Meilisearch reachable + index created/exists) or
      # {:error, _} (Meilisearch unreachable in test env). Both indicate
      # the function ran without BadMapError.
      assert result == :ok or match?({:error, _}, result),
             "expected :ok or {:error, _}, got: #{inspect(result)}"
    end

    test "tolerates plain map adapter (forward-compat with future shape changes)" do
      plain_map_adapter = %{
        host: "http://localhost:7700",
        api_key: "test-key"
      }

      result =
        try do
          apply(SourcesLoader, :ensure_osint_index_exists, [plain_map_adapter])
        rescue
          BadMapError -> flunk("BadMapError on plain map adapter")
          err in [Req.TransportError] -> {:error, err}
        end

      assert result == :ok or match?({:error, _}, result)
    end

    test "tolerates nil adapter (defensive contract)" do
      # If a caller ever passes nil (e.g., from a failed upstream call),
      # the function should not crash with BadMapError — it should
      # proceed to read config from Application.get_env.
      result =
        try do
          apply(SourcesLoader, :ensure_osint_index_exists, [nil])
        rescue
          BadMapError -> flunk("BadMapError on nil adapter")
          err in [Req.TransportError] -> {:error, err}
        end

      assert result == :ok or match?({:error, _}, result)
    end
  end
end
