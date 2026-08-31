defmodule Prismatic.Milestones.MarkerTest do
  use ExUnit.Case, async: true

  alias Prismatic.Milestones.Marker

  doctest Marker

  @payload %{spec: "ares", issue: "tb", rev: 3}

  test "encode/decode round-trip" do
    region = Marker.wrap("# body", @payload)
    assert String.starts_with?(region, Marker.begin_line(@payload))
    assert String.ends_with?(region, Marker.end_line())
    assert Marker.decode("human\n" <> region <> "\nmore") == {:ok, @payload}
  end

  test "decode rejects malformed or incomplete markers" do
    assert Marker.decode("<!-- prismatic-milestone:begin {\"rev\":1} -->") == :error
    assert Marker.decode("<!-- prismatic-milestone:begin not json -->") == :error
    assert Marker.decode(nil) == :error
  end

  test "split and merge preserve human text around the region, including multi-byte characters" do
    region = Marker.wrap("Řízení\n\n- příklad", @payload)
    existing = "Úvod člověka 🇨🇿\n" <> region <> "\nZávěr člověka"

    assert {:ok, parts} = Marker.split(existing)
    assert parts.before == "Úvod člověka 🇨🇿\n"
    assert parts.managed == region
    assert parts.after == "\nZávěr člověka"

    new_region = Marker.wrap("Nový obsah", %{@payload | rev: 4})

    assert Marker.merge(existing, new_region) ==
             "Úvod člověka 🇨🇿\n" <> new_region <> "\nZávěr člověka"
  end

  test "merge keeps a legacy description below the new region" do
    assert Marker.merge("old body", "REGION") == "REGION\n\nold body"
    assert Marker.merge("", "REGION") == "REGION"
  end

  test "managed_region_edited? detects human edits inside the block only" do
    region = Marker.wrap("body", @payload)
    refute Marker.managed_region_edited?("above\n" <> region <> "\nbelow", region)

    refute Marker.managed_region_edited?(
             "above\r\n" <> String.replace(region, "\n", "\r\n") <> "\r\nbelow",
             region
           )

    assert Marker.managed_region_edited?(
             "above\n" <> String.replace(region, "body", "changed") <> "\nbelow",
             region
           )

    refute Marker.managed_region_edited?("no region at all", region)
  end
end
