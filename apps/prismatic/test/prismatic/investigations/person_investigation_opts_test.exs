defmodule Prismatic.Investigations.PersonInvestigationOptsTest do
  @moduledoc """
  Regression (GitLab #2094, item 7 follow-up): `investigate/3` takes a keyword
  list, merged it over the defaults, and its stages then read it with
  `Map.get/2` (`:depth` in case creation, `:max_companies` in company discovery,
  `:include_legal_history` in legal intelligence), so every call raised
  `BadMapError` at the first of them.

  Every registry host is a `Req.Test` stub answering 404
  (`Prismatic.Registries.OfflineCase`), so no call leaves the machine however
  far an investigation gets.
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.Investigations.PersonInvestigation

  doctest PersonInvestigation, only: [normalize_opts: 1]

  describe "normalize_opts/1" do
    test "merges keyword options over the defaults into a map" do
      opts =
        PersonInvestigation.normalize_opts(
          depth: :comprehensive,
          max_companies: 5,
          include_legal_history: false
        )

      assert is_map(opts)
      assert Map.get(opts, :depth) == :comprehensive
      assert Map.get(opts, :max_companies) == 5
      assert Map.get(opts, :include_legal_history) == false
      # Untouched keys keep their defaults.
      assert Map.get(opts, :include_business_network) == true
      assert Map.get(opts, :timeout_ms) == 30_000
    end
  end

  describe "investigate/3" do
    test "reads keyword options without raising" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 404, "") end)

      result =
        PersonInvestigation.investigate("Jan Novák", 1985,
          depth: :basic,
          max_companies: 5,
          include_legal_history: true
        )

      # Before the fix this raised BadMapError instead of returning.
      assert {:error, _reason} = result
    end
  end
end
