defmodule PrismaticLogicProlog.CutTest do
  use ExUnit.Case, async: true

  alias PrismaticLogicProlog.{Cut, KnowledgeBase, Resolution, Term}

  setup do
    {:ok, kb} = KnowledgeBase.start_link()
    {:ok, kb: kb}
  end

  # ==========================================================================
  # Cut module unit tests
  # ==========================================================================

  describe "Cut.cut_barrier/0" do
    test "creates a barrier with a unique reference" do
      {:ok, barrier} = Cut.cut_barrier()

      assert is_reference(barrier.ref)
      assert is_integer(barrier.created_at)
    end

    test "each call produces a distinct reference" do
      {:ok, b1} = Cut.cut_barrier()
      {:ok, b2} = Cut.cut_barrier()

      refute b1.ref == b2.ref
    end
  end

  describe "Cut.cut_barrier/1" do
    test "creates a barrier with the given reference" do
      ref = make_ref()
      {:ok, barrier} = Cut.cut_barrier(ref)

      assert barrier.ref == ref
      assert is_integer(barrier.created_at)
    end
  end

  describe "Cut.is_cut?/1" do
    test "recognizes tagged cut tuple" do
      assert Cut.is_cut?({:cut})
    end

    test "recognizes bare :cut atom" do
      assert Cut.is_cut?(:cut)
    end

    test "rejects atom terms" do
      refute Cut.is_cut?({:atom, :foo})
    end

    test "rejects variable terms" do
      refute Cut.is_cut?({:var, "X"})
    end

    test "rejects number terms" do
      refute Cut.is_cut?({:number, 42})
    end

    test "rejects compound terms" do
      refute Cut.is_cut?({:compound, :f, [{:atom, :a}]})
    end

    test "rejects random atoms" do
      refute Cut.is_cut?(:hello)
      refute Cut.is_cut?(:not_cut)
    end
  end

  describe "Cut.cut_term/0" do
    test "returns the canonical cut representation" do
      assert Cut.cut_term() == {:cut}
    end
  end

  describe "Cut.barrier_stack_entry/1" do
    test "creates a barrier tuple for the stack" do
      ref = make_ref()
      entry = Cut.barrier_stack_entry(ref)

      assert entry == {:cut_barrier, ref}
    end
  end

  describe "Cut.is_barrier?/1" do
    test "recognizes barrier entries" do
      assert Cut.is_barrier?({:cut_barrier, make_ref()})
    end

    test "rejects non-barrier entries" do
      refute Cut.is_barrier?({[{:atom, :a}], %{}, 0, nil})
      refute Cut.is_barrier?({:cut})
      refute Cut.is_barrier?(:cut_barrier)
    end
  end

  describe "Cut.body_has_cut?/1" do
    test "detects cut in body" do
      body = [{:compound, :data, [{:var, "X"}]}, {:cut}]
      assert Cut.body_has_cut?(body)
    end

    test "detects bare :cut in body" do
      body = [:cut, {:compound, :foo, []}]
      assert Cut.body_has_cut?(body)
    end

    test "returns false for body without cut" do
      body = [{:compound, :data, [{:var, "X"}]}]
      refute Cut.body_has_cut?(body)
    end

    test "returns false for empty body" do
      refute Cut.body_has_cut?([])
    end

    test "detects cut at various positions" do
      assert Cut.body_has_cut?([{:cut}])
      assert Cut.body_has_cut?([{:atom, :a}, {:cut}, {:atom, :b}])
      assert Cut.body_has_cut?([{:atom, :a}, {:atom, :b}, {:cut}])
    end
  end

  describe "Cut.prune_choice_points/2" do
    test "prunes to a specific barrier" do
      ref = make_ref()

      stack = [
        {[{:atom, :a}], %{}, 1, nil},
        {:cut_barrier, ref},
        {[{:atom, :b}], %{}, 0, nil}
      ]

      {:ok, pruned} = Cut.prune_choice_points(stack, ref)

      assert length(pruned) == 1
      assert hd(pruned) == {[{:atom, :b}], %{}, 0, nil}
    end

    test "prunes multiple entries above the barrier" do
      ref = make_ref()

      stack = [
        {[{:atom, :x}], %{}, 2, nil},
        {[{:atom, :y}], %{}, 2, nil},
        {[{:atom, :z}], %{}, 1, nil},
        {:cut_barrier, ref},
        {[{:atom, :keep}], %{}, 0, nil}
      ]

      {:ok, pruned} = Cut.prune_choice_points(stack, ref)

      assert length(pruned) == 1
      assert hd(pruned) == {[{:atom, :keep}], %{}, 0, nil}
    end

    test "prunes to nearest barrier when ref is nil" do
      ref = make_ref()

      stack = [
        {[{:atom, :a}], %{}, 1, nil},
        {:cut_barrier, ref},
        {[{:atom, :b}], %{}, 0, nil}
      ]

      {:ok, pruned} = Cut.prune_choice_points(stack, nil)

      assert length(pruned) == 1
      assert hd(pruned) == {[{:atom, :b}], %{}, 0, nil}
    end

    test "returns error for empty stack" do
      assert {:error, :no_barrier} = Cut.prune_choice_points([], make_ref())
    end

    test "handles stack with no matching barrier" do
      ref1 = make_ref()
      ref2 = make_ref()

      stack = [
        {[{:atom, :a}], %{}, 1, nil},
        {:cut_barrier, ref1}
      ]

      {:ok, pruned} = Cut.prune_choice_points(stack, ref2)

      # No matching barrier found, returns everything (drop_while skips all)
      assert is_list(pruned)
    end

    test "handles stack with only barriers" do
      ref1 = make_ref()
      ref2 = make_ref()

      stack = [
        {:cut_barrier, ref1},
        {:cut_barrier, ref2}
      ]

      {:ok, pruned} = Cut.prune_choice_points(stack, nil)

      # Prunes to nearest barrier (ref1), leaving ref2
      assert pruned == [{:cut_barrier, ref2}]
    end
  end

  describe "Cut.insert_barrier/3" do
    test "inserts barrier between new entries and rest" do
      ref = make_ref()
      new_entry = {[{:atom, :a}], %{}, 1, nil}
      rest = [{[{:atom, :b}], %{}, 0, nil}]
      full_stack = [new_entry | rest]

      {:ok, result} = Cut.insert_barrier(full_stack, rest, ref)

      assert length(result) == 3
      assert Enum.at(result, 0) == new_entry
      assert Enum.at(result, 1) == {:cut_barrier, ref}
      assert Enum.at(result, 2) == hd(rest)
    end

    test "handles case with no new entries" do
      ref = make_ref()
      rest = [{[{:atom, :b}], %{}, 0, nil}]

      {:ok, result} = Cut.insert_barrier(rest, rest, ref)

      # No new entries, stack unchanged
      assert result == rest
    end

    test "handles multiple new entries" do
      ref = make_ref()
      entry1 = {[{:atom, :a}], %{}, 1, nil}
      entry2 = {[{:atom, :b}], %{}, 1, nil}
      rest = [{[{:atom, :c}], %{}, 0, nil}]
      full_stack = [entry1, entry2 | rest]

      {:ok, result} = Cut.insert_barrier(full_stack, rest, ref)

      assert length(result) == 4
      assert Enum.at(result, 0) == entry1
      assert Enum.at(result, 1) == entry2
      assert Enum.at(result, 2) == {:cut_barrier, ref}
      assert Enum.at(result, 3) == hd(rest)
    end
  end

  describe "Cut.effective_barrier/2" do
    test "returns barrier_ref when body contains cut" do
      ref = make_ref()
      body = [{:compound, :data, [{:var, "X"}]}, {:cut}]

      assert Cut.effective_barrier(body, ref) == ref
    end

    test "returns nil when body has no cut" do
      ref = make_ref()
      body = [{:compound, :data, [{:var, "X"}]}]

      assert Cut.effective_barrier(body, ref) == nil
    end

    test "returns nil for empty body" do
      ref = make_ref()
      assert Cut.effective_barrier([], ref) == nil
    end
  end

  describe "Cut.count_prunable/2" do
    test "counts entries above specific barrier" do
      ref = make_ref()

      stack = [
        {[{:atom, :a}], %{}, 1, nil},
        {[{:atom, :b}], %{}, 1, nil},
        {:cut_barrier, ref},
        {[{:atom, :c}], %{}, 0, nil}
      ]

      {:ok, count} = Cut.count_prunable(stack, ref)
      assert count == 2
    end

    test "counts entries above nearest barrier when ref is nil" do
      ref = make_ref()

      stack = [
        {[{:atom, :a}], %{}, 1, nil},
        {:cut_barrier, ref},
        {[{:atom, :b}], %{}, 0, nil}
      ]

      {:ok, count} = Cut.count_prunable(stack, nil)
      assert count == 1
    end

    test "returns zero when barrier is at top" do
      ref = make_ref()

      stack = [
        {:cut_barrier, ref},
        {[{:atom, :a}], %{}, 0, nil}
      ]

      {:ok, count} = Cut.count_prunable(stack, nil)
      assert count == 0
    end
  end

  # ==========================================================================
  # Term.cut integration tests (existing)
  # ==========================================================================

  describe "Term.cut/0" do
    test "creates a cut term" do
      assert Term.cut() == {:cut}
    end

    test "is_cut? recognizes tagged cut" do
      assert Term.is_cut?({:cut})
    end

    test "is_cut? recognizes bare :cut atom" do
      assert Term.is_cut?(:cut)
    end

    test "is_cut? rejects non-cut terms" do
      refute Term.is_cut?({:atom, :foo})
      refute Term.is_cut?({:var, "X"})
      refute Term.is_cut?({:number, 42})
      refute Term.is_cut?({:compound, :f, [{:atom, :a}]})
    end

    test "cut is ground" do
      assert Term.is_ground?({:cut})
    end

    test "cut has no variables" do
      assert Term.variables({:cut}) == []
    end

    test "normalize preserves cut" do
      assert Term.normalize({:cut}) == {:cut}
    end

    test "normalize converts bare :cut to {:cut}" do
      assert Term.normalize(:cut) == {:cut}
    end
  end

  describe "basic cut behavior - prevent backtracking" do
    test "cut commits to the first matching clause", %{kb: kb} do
      # Define: first(X) :- data(X), !.
      # Define: data(a). data(b). data(c).
      KnowledgeBase.assert_fact(kb, {:compound, :data, [{:atom, :a}]})
      KnowledgeBase.assert_fact(kb, {:compound, :data, [{:atom, :b}]})
      KnowledgeBase.assert_fact(kb, {:compound, :data, [{:atom, :c}]})

      # first(X) :- data(X), !.
      head = {:compound, :first, [{:var, "X"}]}
      body = [{:compound, :data, [{:var, "X"}]}, {:cut}]
      KnowledgeBase.assert_rule(kb, head, body)

      goal = {:compound, :first, [{:var, "X"}]}
      stream = Resolution.resolve(kb, [goal], %{})
      solutions = Enum.to_list(stream)

      # Cut should prevent backtracking, yielding only the first solution
      assert length(solutions) == 1
      assert hd(solutions)["X"] == {:atom, :a}
    end

    test "without cut, all solutions are returned", %{kb: kb} do
      # Define: all(X) :- data(X).
      # Define: data(a). data(b). data(c).
      KnowledgeBase.assert_fact(kb, {:compound, :data, [{:atom, :a}]})
      KnowledgeBase.assert_fact(kb, {:compound, :data, [{:atom, :b}]})
      KnowledgeBase.assert_fact(kb, {:compound, :data, [{:atom, :c}]})

      # all(X) :- data(X).
      head = {:compound, :all, [{:var, "X"}]}
      body = [{:compound, :data, [{:var, "X"}]}]
      KnowledgeBase.assert_rule(kb, head, body)

      goal = {:compound, :all, [{:var, "X"}]}
      stream = Resolution.resolve(kb, [goal], %{})
      solutions = Enum.to_list(stream)

      assert length(solutions) == 3
    end

    test "cut prevents trying alternative clauses for the predicate", %{kb: kb} do
      # max(X, Y, X) :- X >= Y, !.
      # max(X, Y, Y).
      #
      # Simplified without arithmetic: use specific facts
      # bigger(a). (a is bigger)
      # max_val(a, b, a) :- bigger(a), !.
      # max_val(a, b, b).

      KnowledgeBase.assert_fact(kb, {:compound, :bigger, [{:atom, :a}]})

      # Clause 1: max_val(a, b, a) :- bigger(a), !.
      head1 = {:compound, :max_val, [{:atom, :a}, {:atom, :b}, {:atom, :a}]}
      body1 = [{:compound, :bigger, [{:atom, :a}]}, {:cut}]
      KnowledgeBase.assert_rule(kb, head1, body1)

      # Clause 2: max_val(a, b, b). (fallback)
      KnowledgeBase.assert_fact(
        kb,
        {:compound, :max_val, [{:atom, :a}, {:atom, :b}, {:atom, :b}]}
      )

      goal = {:compound, :max_val, [{:atom, :a}, {:atom, :b}, {:var, "Z"}]}
      stream = Resolution.resolve(kb, [goal], %{})
      solutions = Enum.to_list(stream)

      # Cut should prevent trying the second clause
      assert length(solutions) == 1
      assert hd(solutions)["Z"] == {:atom, :a}
    end
  end

  describe "cut with multiple clauses" do
    test "cut stops trying further clauses of the same predicate", %{kb: kb} do
      # classify(X, positive) :- X > 0, !.
      # classify(0, zero) :- !.
      # classify(X, negative).
      #
      # Simplified: classify based on type facts
      KnowledgeBase.assert_fact(kb, {:compound, :is_positive, [{:atom, :five}]})

      # classify(X, positive) :- is_positive(X), !.
      head1 = {:compound, :classify, [{:var, "X"}, {:atom, :positive}]}
      body1 = [{:compound, :is_positive, [{:var, "X"}]}, {:cut}]
      KnowledgeBase.assert_rule(kb, head1, body1)

      # classify(X, negative).
      KnowledgeBase.assert_fact(kb, {:compound, :classify, [{:var, "X"}, {:atom, :negative}]})

      # Query for a positive value
      goal = {:compound, :classify, [{:atom, :five}, {:var, "Y"}]}
      stream = Resolution.resolve(kb, [goal], %{})
      solutions = Enum.to_list(stream)

      assert length(solutions) == 1
      assert hd(solutions)["Y"] == {:atom, :positive}
    end

    test "when first clause fails, tries second but cut in second prevents third", %{kb: kb} do
      # test(a, first) :- fail_cond(a), !.
      # test(a, second) :- succeed_cond(a), !.
      # test(a, third).

      # fail_cond has no facts (always fails)
      KnowledgeBase.assert_fact(kb, {:compound, :succeed_cond, [{:atom, :a}]})

      # Clause 1: test(a, first) :- fail_cond(a), !.
      head1 = {:compound, :test_pred, [{:atom, :a}, {:atom, :first}]}
      body1 = [{:compound, :fail_cond, [{:atom, :a}]}, {:cut}]
      KnowledgeBase.assert_rule(kb, head1, body1)

      # Clause 2: test(a, second) :- succeed_cond(a), !.
      head2 = {:compound, :test_pred, [{:atom, :a}, {:atom, :second}]}
      body2 = [{:compound, :succeed_cond, [{:atom, :a}]}, {:cut}]
      KnowledgeBase.assert_rule(kb, head2, body2)

      # Clause 3: test(a, third).
      KnowledgeBase.assert_fact(
        kb,
        {:compound, :test_pred, [{:atom, :a}, {:atom, :third}]}
      )

      goal = {:compound, :test_pred, [{:atom, :a}, {:var, "R"}]}
      stream = Resolution.resolve(kb, [goal], %{})
      solutions = Enum.to_list(stream)

      # Clause 1 fails (no fail_cond), clause 2 succeeds with cut
      # Cut prevents trying clause 3
      assert length(solutions) == 1
      assert hd(solutions)["R"] == {:atom, :second}
    end
  end

  describe "green cuts - optimization only, same semantics" do
    test "green cut: deterministic lookup", %{kb: kb} do
      # color(sky, blue) :- !.
      # color(grass, green) :- !.
      # color(blood, red) :- !.
      # color(_, unknown).

      head1 = {:compound, :color, [{:atom, :sky}, {:atom, :blue}]}
      body1 = [{:cut}]
      KnowledgeBase.assert_rule(kb, head1, body1)

      head2 = {:compound, :color, [{:atom, :grass}, {:atom, :green}]}
      body2 = [{:cut}]
      KnowledgeBase.assert_rule(kb, head2, body2)

      head3 = {:compound, :color, [{:atom, :blood}, {:atom, :red}]}
      body3 = [{:cut}]
      KnowledgeBase.assert_rule(kb, head3, body3)

      # Fallback clause
      KnowledgeBase.assert_fact(
        kb,
        {:compound, :color, [{:var, "_"}, {:atom, :unknown}]}
      )

      # Query for known color
      goal = {:compound, :color, [{:atom, :sky}, {:var, "C"}]}
      stream = Resolution.resolve(kb, [goal], %{})
      solutions = Enum.to_list(stream)

      assert length(solutions) == 1
      assert hd(solutions)["C"] == {:atom, :blue}
    end

    test "green cut: fallback works for unknown items", %{kb: kb} do
      head1 = {:compound, :color, [{:atom, :sky}, {:atom, :blue}]}
      body1 = [{:cut}]
      KnowledgeBase.assert_rule(kb, head1, body1)

      KnowledgeBase.assert_fact(
        kb,
        {:compound, :color, [{:var, "_"}, {:atom, :unknown}]}
      )

      # Query for unknown item (should fall through to default)
      goal = {:compound, :color, [{:atom, :moon}, {:var, "C"}]}
      stream = Resolution.resolve(kb, [goal], %{})
      solutions = Enum.to_list(stream)

      assert length(solutions) >= 1
      colors = Enum.map(solutions, fn sol -> sol["C"] end)
      assert {:atom, :unknown} in colors
    end
  end

  describe "red cuts - semantics-changing" do
    test "red cut: not-like behavior via cut-fail", %{kb: kb} do
      # Implement not(X) as: not(X) :- X, !, fail. not(_).
      # Since we don't have fail/0 built-in, simulate with:
      # not_member(X, List) :- member(X, List), !, fail_always.
      # not_member(_, _).
      #
      # Simplified: use "is_special" to test not-special
      # special(a).
      # ordinary(X) :- special(X), !, fail_goal.  % never succeeds due to fail_goal
      # ordinary(_).

      KnowledgeBase.assert_fact(kb, {:compound, :special, [{:atom, :a}]})

      # ordinary(X) :- special(X), !, impossible_goal.
      head1 = {:compound, :ordinary, [{:var, "X"}]}
      body1 = [{:compound, :special, [{:var, "X"}]}, {:cut}, {:compound, :impossible_goal, []}]
      KnowledgeBase.assert_rule(kb, head1, body1)

      # ordinary(_). (fallback)
      KnowledgeBase.assert_fact(kb, {:compound, :ordinary, [{:var, "_"}]})

      # Query: ordinary(a)?
      # special(a) succeeds, cut fires, impossible_goal fails
      # Cut prevents falling back to ordinary(_), so ordinary(a) fails
      goal_a = {:compound, :ordinary, [{:atom, :a}]}
      stream_a = Resolution.resolve(kb, [goal_a], %{})
      solutions_a = Enum.to_list(stream_a)
      assert solutions_a == []

      # Query: ordinary(b)?
      # special(b) fails, so first clause fails before cut
      # Falls through to ordinary(_) which succeeds
      goal_b = {:compound, :ordinary, [{:atom, :b}]}
      stream_b = Resolution.resolve(kb, [goal_b], %{})
      solutions_b = Enum.to_list(stream_b)
      assert length(solutions_b) >= 1
    end
  end

  describe "cut in conjunction" do
    test "cut after conjunction of goals", %{kb: kb} do
      # find_pair(X, Y) :- left(X), right(Y), !.
      KnowledgeBase.assert_fact(kb, {:compound, :left, [{:atom, :a}]})
      KnowledgeBase.assert_fact(kb, {:compound, :left, [{:atom, :b}]})
      KnowledgeBase.assert_fact(kb, {:compound, :right, [{:atom, :x}]})
      KnowledgeBase.assert_fact(kb, {:compound, :right, [{:atom, :y}]})

      head = {:compound, :find_pair, [{:var, "X"}, {:var, "Y"}]}
      body = [{:compound, :left, [{:var, "X"}]}, {:compound, :right, [{:var, "Y"}]}, {:cut}]
      KnowledgeBase.assert_rule(kb, head, body)

      goal = {:compound, :find_pair, [{:var, "X"}, {:var, "Y"}]}
      stream = Resolution.resolve(kb, [goal], %{})
      solutions = Enum.to_list(stream)

      # Cut after first full match: left(a), right(x), !
      # Should get exactly 1 solution
      assert length(solutions) == 1
      assert hd(solutions)["X"] == {:atom, :a}
      assert hd(solutions)["Y"] == {:atom, :x}
    end
  end

  describe "cut with rules calling rules" do
    test "cut in inner rule does not affect outer rule choices", %{kb: kb} do
      # inner(X) :- data(X), !.
      # outer(X, Y) :- inner(X), extra(Y).
      # data(a). data(b).
      # extra(1). extra(2).

      KnowledgeBase.assert_fact(kb, {:compound, :data, [{:atom, :a}]})
      KnowledgeBase.assert_fact(kb, {:compound, :data, [{:atom, :b}]})
      KnowledgeBase.assert_fact(kb, {:compound, :extra, [{:number, 1}]})
      KnowledgeBase.assert_fact(kb, {:compound, :extra, [{:number, 2}]})

      # inner(X) :- data(X), !.
      inner_head = {:compound, :inner, [{:var, "X"}]}
      inner_body = [{:compound, :data, [{:var, "X"}]}, {:cut}]
      KnowledgeBase.assert_rule(kb, inner_head, inner_body)

      # outer(X, Y) :- inner(X), extra(Y).
      outer_head = {:compound, :outer, [{:var, "X"}, {:var, "Y"}]}
      outer_body = [{:compound, :inner, [{:var, "X"}]}, {:compound, :extra, [{:var, "Y"}]}]
      KnowledgeBase.assert_rule(kb, outer_head, outer_body)

      goal = {:compound, :outer, [{:var, "X"}, {:var, "Y"}]}
      stream = Resolution.resolve(kb, [goal], %{})
      solutions = Enum.to_list(stream)

      # inner/1 with cut returns only X=a
      # But extra/1 should still backtrack, giving Y=1 and Y=2
      assert length(solutions) == 2

      xs = Enum.map(solutions, fn s -> s["X"] end)
      ys = Enum.map(solutions, fn s -> s["Y"] end)

      # X should always be :a (cut in inner prevents :b)
      assert Enum.all?(xs, &(&1 == {:atom, :a}))
      # Y should have both values
      assert {:number, 1} in ys
      assert {:number, 2} in ys
    end
  end

  describe "cut with empty remaining goals" do
    test "cut as the last goal in a clause body succeeds", %{kb: kb} do
      # done(X) :- data(X), !.
      KnowledgeBase.assert_fact(kb, {:compound, :data, [{:atom, :a}]})
      KnowledgeBase.assert_fact(kb, {:compound, :data, [{:atom, :b}]})

      head = {:compound, :done, [{:var, "X"}]}
      body = [{:compound, :data, [{:var, "X"}]}, {:cut}]
      KnowledgeBase.assert_rule(kb, head, body)

      goal = {:compound, :done, [{:var, "X"}]}
      stream = Resolution.resolve(kb, [goal], %{})
      solutions = Enum.to_list(stream)

      assert length(solutions) == 1
      assert hd(solutions)["X"] == {:atom, :a}
    end
  end

  describe "cut as the only goal" do
    test "rule with only cut in body", %{kb: kb} do
      # always_first(a) :- !.
      # always_first(b).
      head1 = {:compound, :always_first, [{:atom, :a}]}
      body1 = [{:cut}]
      KnowledgeBase.assert_rule(kb, head1, body1)

      KnowledgeBase.assert_fact(kb, {:compound, :always_first, [{:atom, :b}]})

      # Query with variable - should match first clause (a) with cut
      goal = {:compound, :always_first, [{:var, "X"}]}
      stream = Resolution.resolve(kb, [goal], %{})
      solutions = Enum.to_list(stream)

      # Cut in first clause prevents trying second clause
      assert length(solutions) == 1
      assert hd(solutions)["X"] == {:atom, :a}
    end
  end

  describe "backward compatibility" do
    test "resolution without cut works exactly as before", %{kb: kb} do
      # Simple fact resolution
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      stream = Resolution.resolve(kb, [goal], %{})
      solutions = Enum.to_list(stream)

      assert length(solutions) == 2
      children = Enum.map(solutions, fn sol -> sol["X"] end)
      assert {:atom, :bob} in children
      assert {:atom, :ann} in children
    end

    test "rules without cut work exactly as before", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]})

      head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}

      body = [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
      ]

      KnowledgeBase.assert_rule(kb, head, body)

      goal = {:compound, :grandparent, [{:atom, :tom}, {:var, "X"}]}
      stream = Resolution.resolve(kb, [goal], %{})
      solutions = Enum.to_list(stream)

      assert length(solutions) == 1
      assert hd(solutions)["X"] == {:atom, :pat}
    end

    test "recursive rules without cut work as before", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :pat}, {:atom, :kim}]})

      head1 = {:compound, :ancestor, [{:var, "X"}, {:var, "Y"}]}
      body1 = [{:compound, :parent, [{:var, "X"}, {:var, "Y"}]}]
      KnowledgeBase.assert_rule(kb, head1, body1)

      head2 = {:compound, :ancestor, [{:var, "X"}, {:var, "Z"}]}

      body2 = [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :ancestor, [{:var, "Y"}, {:var, "Z"}]}
      ]

      KnowledgeBase.assert_rule(kb, head2, body2)

      goal = {:compound, :ancestor, [{:atom, :tom}, {:var, "X"}]}
      stream = Resolution.resolve(kb, [goal], %{}, max_depth: 100)
      solutions = Enum.to_list(stream)

      descendants = Enum.map(solutions, fn sol -> sol["X"] end)
      assert {:atom, :bob} in descendants
      assert {:atom, :pat} in descendants
      assert {:atom, :kim} in descendants
    end

    test "empty goal list still returns single empty solution", %{kb: kb} do
      stream = Resolution.resolve(kb, [], %{})
      solutions = Enum.to_list(stream)

      assert length(solutions) == 1
      assert hd(solutions) == %{}
    end

    test "max_depth still limits recursion", %{kb: kb} do
      head = {:compound, :infinite, [{:var, "X"}]}
      body = [{:compound, :infinite, [{:var, "X"}]}]
      KnowledgeBase.assert_rule(kb, head, body)

      goal = {:compound, :infinite, [{:atom, :a}]}
      stream = Resolution.resolve(kb, [goal], %{}, max_depth: 10)
      solutions = Enum.take(stream, 100)

      assert solutions == []
    end

    test "max_solutions still limits results", %{kb: kb} do
      for i <- 1..100 do
        KnowledgeBase.assert_fact(kb, {:compound, :number, [{:number, i}]})
      end

      goal = {:compound, :number, [{:var, "X"}]}
      stream = Resolution.resolve(kb, [goal], %{}, max_solutions: 5)
      solutions = Enum.to_list(stream)

      assert length(solutions) == 5
    end
  end

  describe "cut interaction with disjunction (simulated)" do
    test "cut in one branch does not affect other predicates", %{kb: kb} do
      # Simulate if-then-else: p(X) :- cond(X), !, then(X). p(X) :- else(X).
      KnowledgeBase.assert_fact(kb, {:compound, :cond, [{:atom, :yes}]})

      KnowledgeBase.assert_fact(
        kb,
        {:compound, :then_result, [{:atom, :yes}, {:atom, :then_val}]}
      )

      KnowledgeBase.assert_fact(kb, {:compound, :else_result, [{:atom, :no}, {:atom, :else_val}]})

      # p(X, R) :- cond(X), !, then_result(X, R).
      head1 = {:compound, :p, [{:var, "X"}, {:var, "R"}]}

      body1 = [
        {:compound, :cond, [{:var, "X"}]},
        {:cut},
        {:compound, :then_result, [{:var, "X"}, {:var, "R"}]}
      ]

      KnowledgeBase.assert_rule(kb, head1, body1)

      # p(X, R) :- else_result(X, R).
      head2 = {:compound, :p, [{:var, "X"}, {:var, "R"}]}
      body2 = [{:compound, :else_result, [{:var, "X"}, {:var, "R"}]}]
      KnowledgeBase.assert_rule(kb, head2, body2)

      # Query with cond=yes (should take then branch)
      goal_yes = {:compound, :p, [{:atom, :yes}, {:var, "R"}]}
      stream_yes = Resolution.resolve(kb, [goal_yes], %{})
      solutions_yes = Enum.to_list(stream_yes)

      assert length(solutions_yes) == 1
      assert hd(solutions_yes)["R"] == {:atom, :then_val}

      # Query with cond=no (should take else branch)
      goal_no = {:compound, :p, [{:atom, :no}, {:var, "R"}]}
      stream_no = Resolution.resolve(kb, [goal_no], %{})
      solutions_no = Enum.to_list(stream_no)

      assert length(solutions_no) == 1
      assert hd(solutions_no)["R"] == {:atom, :else_val}
    end
  end

  describe "multiple cuts in sequence" do
    test "multiple cuts in the same clause body", %{kb: kb} do
      # test(X) :- data(X), !, extra(X), !.
      KnowledgeBase.assert_fact(kb, {:compound, :data2, [{:atom, :a}]})
      KnowledgeBase.assert_fact(kb, {:compound, :data2, [{:atom, :b}]})
      KnowledgeBase.assert_fact(kb, {:compound, :extra2, [{:atom, :a}]})

      head = {:compound, :test2, [{:var, "X"}]}

      body = [
        {:compound, :data2, [{:var, "X"}]},
        {:cut},
        {:compound, :extra2, [{:var, "X"}]},
        {:cut}
      ]

      KnowledgeBase.assert_rule(kb, head, body)

      # Second clause as fallback
      KnowledgeBase.assert_fact(kb, {:compound, :test2, [{:atom, :fallback}]})

      goal = {:compound, :test2, [{:var, "X"}]}
      stream = Resolution.resolve(kb, [goal], %{})
      solutions = Enum.to_list(stream)

      # First cut commits to data2(a), second cut is redundant
      # extra2(a) succeeds, so result is X=a
      assert length(solutions) == 1
      assert hd(solutions)["X"] == {:atom, :a}
    end
  end
end
