defmodule Prismatic.Milestones.GitLab.CacheTest do
  use ExUnit.Case, async: true

  alias Prismatic.Milestones.GitLab.Cache

  @now ~U[2026-08-31 01:02:03Z]

  test "build/6 keeps only identities" do
    cache =
      Cache.build(
        "k",
        2,
        "korczis/prismatic-platform",
        %{id: 7, iid: 3, title: "T", web_url: "u", description: "secret-ish body"},
        %{"a" => %{id: 10, iid: 1, web_url: "u1", description: "body", labels: []}},
        @now
      )

    assert cache == %{
             spec: "k",
             revision: 2,
             project: "korczis/prismatic-platform",
             milestone: %{id: 7, iid: 3, title: "T", web_url: "u"},
             issues: %{"a" => %{id: 10, iid: 1, web_url: "u1"}},
             synced_at: "2026-08-31T01:02:03Z"
           }

    assert Cache.iids(cache) == %{"a" => 1}
    assert Cache.iids(nil) == %{}
  end

  test "write/2 and read/1 round-trip; a missing or corrupt file reads as nil" do
    dir = Path.join(System.tmp_dir!(), "milestone-cache-#{System.unique_integer([:positive])}")
    on_exit(fn -> File.rm_rf!(dir) end)
    path = Path.join([dir, "nested", "k.gitlab.json"])

    cache = Cache.build("k", 1, nil, nil, %{"a" => %{id: 1, iid: 9, web_url: "w"}}, @now)
    assert {:ok, ^path} = Cache.write(path, cache)
    assert {:ok, read} = Cache.read(path)
    assert read.issues == %{"a" => %{id: 1, iid: 9, web_url: "w"}}
    assert read.milestone == nil
    assert Cache.iids(read) == %{"a" => 9}

    assert {:ok, nil} = Cache.read(Path.join(dir, "missing.json"))
    File.write!(Path.join(dir, "bad.json"), "{nope")
    assert {:ok, nil} = Cache.read(Path.join(dir, "bad.json"))
  end
end
