# TACH:EXEMPT - Enforcement infrastructure test
defmodule Mix.Tasks.Check.DoctrinesPillarCountTest do
  @moduledoc """
  The pillar count in the `mix check.doctrines` docs must be derived (#2135).

  `@shortdoc` and `@moduledoc` said "17 pillars" and listed 17 names while the
  runner executed 20 (`Prismatic.NCLB.Inventory.Pillars.wired/0`). A count
  written by hand goes stale the day a pillar is wired, and `mix help` then
  misreports what the gate enforces. These tests compare the published docs
  against the runner's own list, so a hand-written number fails here.

  The same "says more than it checks" class: `--pillar` used to drop unknown
  names, so a selection could run no pillar at all and still report a pass.
  """
  use ExUnit.Case, async: true

  alias Mix.Tasks.Check.Doctrines

  @moduletag :unit

  # "17 pillars", "20 implemented pillars", "20 doctrine pillars".
  @count_phrase ~r/(\d+)\s+(?:implemented\s+|doctrine\s+)?pillars/

  defp pillar_count, do: length(Doctrines.all_pillars())

  defp moduledoc do
    doc = Mix.Task.moduledoc(Doctrines)
    assert is_binary(doc), "check.doctrines must publish a @moduledoc"
    doc
  end

  test "@shortdoc states the number of pillars the runner executes" do
    assert Mix.Task.shortdoc(Doctrines) =~ "all #{pillar_count()} doctrine pillars"
  end

  test "@moduledoc states the count and lists every pillar the runner executes" do
    doc = moduledoc()

    assert doc =~ ~r/all\s+#{pillar_count()}\s+implemented pillars/

    listed = Enum.map_join(Doctrines.all_pillars(), ", ", &String.upcase(Atom.to_string(&1)))
    assert doc =~ listed
  end

  test "no other pillar count is written into the docs" do
    numbers =
      @count_phrase
      |> Regex.scan(Mix.Task.shortdoc(Doctrines) <> "\n" <> moduledoc(), capture: :all_but_first)
      |> List.flatten()

    # Non-empty, so the next assertion cannot pass by finding no phrase at all.
    assert numbers != []
    assert Enum.uniq(numbers) == [Integer.to_string(pillar_count())]
  end

  # all_pillars/0 carries the delegation example; nothing else executes it.
  doctest Mix.Tasks.Check.Doctrines, only: [all_pillars: 0]

  describe "--pillar selection cannot shrink to nothing" do
    # Unknown names used to be filtered out. `--pillar mloc` (a documented,
    # unwired pillar) then ran zero pillars and printed "All 0 doctrine pillars
    # passed." with exit 0.
    test "an unknown pillar name fails the run" do
      assert_raise Mix.Error, ~r/Unknown pillar\(s\): mloc/, fn ->
        Doctrines.run(["--pillar", "mloc"])
      end
    end

    test "one unknown name among known ones still fails the run" do
      assert_raise Mix.Error, ~r/Unknown pillar\(s\): knowledge/, fn ->
        Doctrines.run(["--pillar", "zero,knowledge"])
      end
    end

    test "a --pillar value that names nothing fails the run" do
      assert_raise Mix.Error, ~r/names no pillar/, fn ->
        Doctrines.run(["--pillar", " , "])
      end
    end
  end
end
