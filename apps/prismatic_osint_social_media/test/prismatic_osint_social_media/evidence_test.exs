defmodule PrismaticOsintSocialMedia.EvidenceTest do
  use ExUnit.Case, async: true
  alias PrismaticOsintSocialMedia.Evidence

  @attrs %{
    canonical_url: "https://example.com",
    raw_content: "<html></html>",
    collector_identity: "analyst",
    provider: "test",
    transport: :http,
    authorization_id: "AUTH-1"
  }

  defp evidence do
    {:ok, ev} = Evidence.build(@attrs)

    ev
    |> Evidence.append_custody("reviewer", "verify")
    |> Evidence.append_custody("archivist", "transfer")
  end

  test "builds evidence with sha256 and a one-entry chain of custody" do
    assert {:ok, ev} = Evidence.build(@attrs)

    assert ev.sha256 == :crypto.hash(:sha256, "<html></html>") |> Base.encode16(case: :lower)
    assert [entry] = ev.chain_of_custody
    assert entry.actor == "analyst"
    assert entry.event == "capture"
    # the capture chains from a root over the content hash and the provenance
    assert entry.prev_hash =~ ~r/\A[0-9a-f]{64}\z/ and entry.prev_hash != ev.sha256
    assert :ok = Evidence.verify_chain(ev)
  end

  test "string-keyed attributes are read, and an explicit value is not replaced" do
    assert {:ok, ev} =
             Evidence.build(%{
               "canonical_url" => "https://s.example",
               "raw_content" => "x",
               "collector_identity" => "s-analyst",
               "dom_hash" => nil
             })

    assert ev.canonical_url == "https://s.example"
    assert ev.collector_identity == "s-analyst"
    assert hd(ev.chain_of_custody).actor == "s-analyst"
    assert ev.dom_hash == nil
  end

  describe "raw_content" do
    test "missing or nil content is an error; nothing is hashed" do
      assert {:error, [message]} = Evidence.build(Map.delete(@attrs, :raw_content))
      assert message =~ "raw_content"

      assert {:error, [_]} = Evidence.build(%{@attrs | raw_content: nil})
      assert {:error, [_]} = Evidence.build(Map.put(%{}, "raw_content", nil))
    end

    test "empty content is an error: evidence of nothing is not evidence" do
      assert {:error, [message]} = Evidence.build(%{@attrs | raw_content: ""})
      assert message =~ "raw_content"
    end

    test "non-binary content is an error, not a crash" do
      for bad <- [42, :atom, %{a: 1}, {:tuple}, ~c"chars", ["io", "list"]] do
        assert {:error, [_]} = Evidence.build(%{@attrs | raw_content: bad}), inspect(bad)
      end
    end

    test "non-map attributes are an error" do
      assert {:error, [_]} = Evidence.build(raw_content: "x")
    end
  end

  describe "chain of custody" do
    test "entries are hash-linked from a root over the content and its provenance" do
      ev = evidence()
      [capture, verify, transfer] = ev.chain_of_custody

      # the root binds sha256 to the provenance fields, so it is not sha256 itself
      assert capture.prev_hash =~ ~r/\A[0-9a-f]{64}\z/ and capture.prev_hash != ev.sha256
      assert verify.prev_hash == capture.entry_hash
      assert transfer.prev_hash == verify.entry_hash
      assert Enum.map(ev.chain_of_custody, & &1.actor) == ["analyst", "reviewer", "archivist"]
      refute Enum.any?(ev.chain_of_custody, &Map.has_key?(&1, :collector))
      assert ev.custody_head == transfer.entry_hash
      assert :ok = Evidence.verify_chain(ev)
    end

    test "append_custody/3 appends and leaves earlier entries untouched" do
      {:ok, ev} = Evidence.build(@attrs)
      appended = Evidence.append_custody(ev, "reviewer", "verify")

      assert hd(appended.chain_of_custody) == hd(ev.chain_of_custody)
      assert length(appended.chain_of_custody) == 2
      assert :ok = Evidence.verify_chain(appended)
    end

    test "truncation is detected" do
      ev = evidence()
      tail_cut = %{ev | chain_of_custody: Enum.take(ev.chain_of_custody, 2)}
      head_cut = %{ev | chain_of_custody: tl(ev.chain_of_custody)}

      assert {:error, {:chain_broken, 2}} = Evidence.verify_chain(tail_cut)
      assert {:error, {:chain_broken, 0}} = Evidence.verify_chain(head_cut)
      assert {:error, {:chain_broken, 0}} = Evidence.verify_chain(%{ev | chain_of_custody: []})
    end

    test "reordering is detected" do
      ev = evidence()
      [a, b, c] = ev.chain_of_custody

      assert {:error, {:chain_broken, 1}} =
               Evidence.verify_chain(%{ev | chain_of_custody: [a, c, b]})
    end

    test "an edited entry is detected" do
      ev = evidence()
      [a, b, c] = ev.chain_of_custody

      assert {:error, {:chain_broken, 1}} =
               Evidence.verify_chain(%{ev | chain_of_custody: [a, %{b | actor: "mallory"}, c]})

      assert {:error, {:chain_broken, 0}} =
               Evidence.verify_chain(%{
                 ev
                 | chain_of_custody: [%{a | timestamp: DateTime.utc_now()}, b, c]
               })
    end

    test "a rewritten provenance field is detected" do
      ev = evidence()

      for {field, forged} <- [
            canonical_url: "https://elsewhere.example",
            authorization_id: "AUTH-OTHER",
            provider: "other",
            transport: :public_web,
            collector_identity: "someone-else",
            actor_ref: "actor-x",
            session_ref: "session-x",
            external_id: "ext-x",
            dom_hash: String.duplicate("0", 64),
            screenshot_hash: String.duplicate("1", 64),
            captured_at: DateTime.add(ev.captured_at, -3600)
          ] do
        assert {:error, {:chain_broken, 0}} = Evidence.verify_chain(Map.put(ev, field, forged)),
               "#{field} was rewritten and the chain still verified"
      end
    end

    test "edited content is detected" do
      ev = evidence()

      assert {:error, :content_hash_mismatch} =
               Evidence.verify_chain(%{ev | raw_content: "<html>forged</html>"})

      # Rehashing the content as well breaks the link from the capture entry.
      forged = "<html>forged</html>"
      forged_sha = :crypto.hash(:sha256, forged) |> Base.encode16(case: :lower)

      assert {:error, {:chain_broken, 0}} =
               Evidence.verify_chain(%{ev | raw_content: forged, sha256: forged_sha})
    end
  end
end
