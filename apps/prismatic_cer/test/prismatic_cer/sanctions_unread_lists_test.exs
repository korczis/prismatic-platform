defmodule PrismaticCer.SanctionsUnreadListsTest do
  @moduledoc """
  A sanctions list that could not be read is an error for that list, never an empty list
  (GitLab #2120). `PrismaticCer.Sanctions.screen_entity/3` is what `PrismaticCer.Vetting`
  screens with; it used to turn a failed download or parse into `{:ok, []}`, so the list
  matched no name, `metadata.errors` stayed empty, and the vetting counted the list as
  checked with no hit.

  Offline: every download is answered by a Req adapter (`:req_options`).
  """

  # `async: false`: the lists and results live in the shared `:cer_cache` table.
  use ExUnit.Case, async: false

  alias PrismaticCer.{Cache, Sanctions, Vetting}

  @entity_id "SANCTIONS-UNREAD-2120"
  @list_key "sanctions_list:ofac_sdn"
  @result_key "sanctions:company:#{@entity_id}"

  @ofac_xml """
  <sdnList>
    <sdnEntry><lastName>ZLOVOLNY</lastName><firstName>BORIS</firstName></sdnEntry>
    <sdnEntry><lastName>EXAMPLE TRADING LLC</lastName></sdnEntry>
  </sdnList>
  """

  setup do
    previous_list = Cache.get(:cer_cache, @list_key)
    Cache.delete(:cer_cache, @result_key)

    on_exit(fn ->
      Cache.delete(:cer_cache, @result_key)

      case previous_list do
        {:ok, list} -> Cache.put(:cer_cache, @list_key, list)
        :miss -> Cache.delete(:cer_cache, @list_key)
      end
    end)
  end

  defp answer(status, body) do
    [
      adapter: fn request -> {request, Req.Response.new(status: status, body: body)} end,
      retry: false
    ]
  end

  defp screen(req_options, name \\ "Example Trading LLC", opts \\ []) do
    Sanctions.screen_entity(
      @entity_id,
      :company,
      [name: name, sources: [:ofac_sdn], force_refresh: true, req_options: req_options] ++ opts
    )
  end

  # The `:sanctions` lookup value `Vetting.check_sanctions/2` builds from a screening result.
  defp vetting_sanctions(result) do
    %{
      has_sanctions_hit: result.hit,
      confidence: result.confidence,
      matches: result.matches,
      requires_review: result.requires_manual_review,
      sources_checked: result.sources_checked,
      screening_date: result.screening_date,
      errors: Map.get(result.metadata, :errors, [])
    }
  end

  describe "a list that could not be read (#2120)" do
    test "an HTTP error is recorded for its list, and the vetting lists it as not checked" do
      {:ok, result} = screen(answer(503, "Service Unavailable"))

      assert result.metadata.errors == [{:ofac_sdn, {:http_error, 503}}]
      assert result.hit == false
      assert result.matches == []

      assert Vetting.unread_sources(%{sanctions: vetting_sanctions(result)}, [:sanctions]) ==
               [:ofac_sanctions]
    end

    test "a body with no sanctions entry (an HTML error page) is an error, not an empty list" do
      {:ok, result} = screen(answer(200, "<html><body>Maintenance</body></html>"))

      assert result.metadata.errors == [{:ofac_sdn, :no_entries_parsed}]
    end

    test "neither the failed list nor the result with errors is cached" do
      {:ok, _result} = screen(answer(404, "Not Found"))

      assert Cache.get(:cer_cache, @result_key) == :miss
      refute match?({:ok, []}, Cache.get(:cer_cache, @list_key))
    end

    test "a list that does not answer in time is {list, :timeout}, and the caller lives" do
      slow = [
        adapter: fn request ->
          Process.sleep(2_000)
          {request, Req.Response.new(status: 200, body: @ofac_xml)}
        end,
        retry: false
      ]

      {:ok, result} = screen(slow, "Example Trading LLC", list_timeout: 200)

      assert result.metadata.errors == [{:ofac_sdn, :timeout}]
      assert result.hit == false

      assert Vetting.unread_sources(%{sanctions: vetting_sanctions(result)}, [:sanctions]) == [
               :ofac_sanctions
             ]

      assert Cache.get(:cer_cache, @result_key) == :miss
    end

    test "a list whose download crashes is {list, {:exit, _}} for that list alone" do
      crashing = [adapter: fn _request -> raise KeyError, key: :body, term: %{} end, retry: false]

      {:ok, result} = screen(crashing)

      assert [{:ofac_sdn, {:exit, {%KeyError{key: :body}, _stacktrace}}}] = result.metadata.errors
      assert Process.alive?(self())

      assert Vetting.unread_sources(%{sanctions: vetting_sanctions(result)}, [:sanctions]) == [
               :ofac_sanctions
             ]
    end

    test "a cached empty list is not served as a read list" do
      Cache.put(:cer_cache, @list_key, [])

      {:ok, result} =
        Sanctions.screen_entity(@entity_id, :company,
          name: "Example Trading LLC",
          sources: [:ofac_sdn],
          req_options: answer(503, "Service Unavailable")
        )

      assert result.metadata.errors == [{:ofac_sdn, {:http_error, 503}}]
    end

    test "parse_sanctions_xml/1 answers :no_entries_parsed for a body without entries" do
      assert Sanctions.parse_sanctions_xml("<html></html>") == {:error, :no_entries_parsed}
      assert {:ok, [_ | _]} = Sanctions.parse_sanctions_xml(@ofac_xml)
    end
  end

  describe "positive control: a list that was read" do
    test "matches against the downloaded list, records no error and caches it in seconds" do
      {:ok, result} = screen(answer(200, @ofac_xml))

      assert result.metadata.errors == []
      assert result.hit == true
      assert [%{source: :ofac_sdn, matched_name: "EXAMPLE TRADING LLC"} | _] = result.matches
      assert Vetting.unread_sources(%{sanctions: vetting_sanctions(result)}, [:sanctions]) == []

      # `Cache.put/4` takes seconds: the list expires within 24 hours, not in ~2.7 years.
      [{@list_key, _list, expires_at}] = :ets.lookup(:cer_cache, @list_key)
      assert expires_at - System.monotonic_time(:second) <= 24 * 60 * 60
      assert expires_at - System.monotonic_time(:second) > 24 * 60 * 60 - 60

      [{@result_key, _result, result_expires_at}] = :ets.lookup(:cer_cache, @result_key)
      assert result_expires_at - System.monotonic_time(:second) <= 6 * 60 * 60
      assert result_expires_at - System.monotonic_time(:second) > 6 * 60 * 60 - 60
    end

    test "a clean name against a read list is clean and not unread" do
      {:ok, result} = screen(answer(200, @ofac_xml), "Nový Opatov s.r.o.")

      assert result.metadata.errors == []
      assert result.hit == false
      assert Vetting.unread_sources(%{sanctions: vetting_sanctions(result)}, [:sanctions]) == []
    end
  end
end
