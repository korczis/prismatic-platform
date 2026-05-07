# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: Prolog parent/child fact assertions via bounded family tree fixtures.
defmodule PrismaticLogicProlog.E2E.FullScenarioE2ETest do
  @moduledoc """
  END-TO-END SCENARIO TESTS
  =========================

  Complete end-to-end tests simulating real-world usage scenarios.
  Tests the full stack from query input to solution output.

  Total: 40+ tests
  """

  use ExUnit.Case, async: true

  alias PrismaticLogicProlog

  @moduletag :e2e_scenario

  # ============================================================================
  # SECTION 1: KNOWLEDGE BASE LIFECYCLE (10 tests)
  # ============================================================================

  describe "Knowledge Base Lifecycle E2E" do
    test "complete KB lifecycle: create, populate, query, destroy" do
      # Create
      {:ok, kb} = PrismaticLogicProlog.start_link()
      assert Process.alive?(kb)

      # Populate
      facts = [
        {:compound, :person, [{:atom, :alice}]},
        {:compound, :person, [{:atom, :bob}]},
        {:compound, :person, [{:atom, :charlie}]}
      ]

      Enum.each(facts, &PrismaticLogicProlog.assert(kb, &1))

      # Query
      solutions = PrismaticLogicProlog.find_all(kb, {:compound, :person, [{:var, "X"}]})
      assert length(solutions) == 3

      # Destroy
      GenServer.stop(kb)
      refute Process.alive?(kb)
    end

    test "multiple concurrent knowledge bases" do
      {:ok, kb1} = PrismaticLogicProlog.start_link()
      {:ok, kb2} = PrismaticLogicProlog.start_link()
      {:ok, kb3} = PrismaticLogicProlog.start_link()

      PrismaticLogicProlog.assert(kb1, {:compound, :data, [{:atom, :kb1}]})
      PrismaticLogicProlog.assert(kb2, {:compound, :data, [{:atom, :kb2}]})
      PrismaticLogicProlog.assert(kb3, {:compound, :data, [{:atom, :kb3}]})

      assert PrismaticLogicProlog.exists?(kb1, {:compound, :data, [{:atom, :kb1}]})
      assert PrismaticLogicProlog.exists?(kb2, {:compound, :data, [{:atom, :kb2}]})
      assert PrismaticLogicProlog.exists?(kb3, {:compound, :data, [{:atom, :kb3}]})

      # Isolation check
      refute PrismaticLogicProlog.exists?(kb1, {:compound, :data, [{:atom, :kb2}]})

      for kb <- [kb1, kb2, kb3], do: GenServer.stop(kb)
    end

    test "bulk assertion and query" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Bulk assert 1000 facts
      for i <- 1..1000 do
        PrismaticLogicProlog.assert(kb, {:compound, :item, [{:number, i}]})
      end

      # Verify all facts
      count = PrismaticLogicProlog.count(kb, {:compound, :item, [{:var, "X"}]})
      assert count == 1000

      GenServer.stop(kb)
    end

    test "retraction removes facts" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      PrismaticLogicProlog.assert(kb, {:compound, :fact, [{:atom, :a}]})
      PrismaticLogicProlog.assert(kb, {:compound, :fact, [{:atom, :b}]})
      PrismaticLogicProlog.assert(kb, {:compound, :fact, [{:atom, :c}]})

      assert PrismaticLogicProlog.count(kb, {:compound, :fact, [{:var, "X"}]}) == 3

      PrismaticLogicProlog.retract(kb, {:compound, :fact, [{:atom, :b}]})

      assert PrismaticLogicProlog.count(kb, {:compound, :fact, [{:var, "X"}]}) == 2
      refute PrismaticLogicProlog.exists?(kb, {:compound, :fact, [{:atom, :b}]})

      GenServer.stop(kb)
    end

    test "clear removes all facts" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      for i <- 1..100 do
        PrismaticLogicProlog.assert(kb, {:compound, :item, [{:number, i}]})
      end

      PrismaticLogicProlog.clear(kb)

      assert PrismaticLogicProlog.count(kb, {:compound, :item, [{:var, "X"}]}) == 0

      GenServer.stop(kb)
    end

    test "exists? with facts and rules" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      PrismaticLogicProlog.assert(kb, {:compound, :human, [{:atom, :socrates}]})

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :mortal, [{:var, "X"}]},
        [{:compound, :human, [{:var, "X"}]}]
      )

      assert PrismaticLogicProlog.exists?(kb, {:compound, :human, [{:atom, :socrates}]})

      assert PrismaticLogicProlog.exists?(kb, {:compound, :mortal, [{:atom, :socrates}]},
               max_depth: 5
             )

      GenServer.stop(kb)
    end

    test "find_first returns single solution" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      PrismaticLogicProlog.assert(kb, {:compound, :first, [{:atom, :a}]})
      PrismaticLogicProlog.assert(kb, {:compound, :first, [{:atom, :b}]})

      {:ok, solution} = PrismaticLogicProlog.find_first(kb, {:compound, :first, [{:var, "X"}]})
      assert solution["X"] in [{:atom, :a}, {:atom, :b}]

      GenServer.stop(kb)
    end

    test "find_all returns all solutions" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      for i <- 1..10, do: PrismaticLogicProlog.assert(kb, {:compound, :num, [{:number, i}]})

      solutions = PrismaticLogicProlog.find_all(kb, {:compound, :num, [{:var, "N"}]})
      assert length(solutions) == 10

      values = Enum.map(solutions, fn s -> s["N"] end)

      for i <- 1..10 do
        assert {:number, i} in values
      end

      GenServer.stop(kb)
    end

    test "query returns lazy stream" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      for i <- 1..1000, do: PrismaticLogicProlog.assert(kb, {:compound, :big, [{:number, i}]})

      stream = PrismaticLogicProlog.query(kb, {:compound, :big, [{:var, "X"}]})
      assert is_function(stream) or match?(%Stream{}, stream)

      # Only take 5, not all 1000
      first_5 = Enum.take(stream, 5)
      assert length(first_5) == 5

      GenServer.stop(kb)
    end

    test "count without materializing all solutions" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      for i <- 1..500, do: PrismaticLogicProlog.assert(kb, {:compound, :counted, [{:number, i}]})

      count = PrismaticLogicProlog.count(kb, {:compound, :counted, [{:var, "X"}]})
      assert count == 500

      GenServer.stop(kb)
    end
  end

  # ============================================================================
  # SECTION 2: RULE INFERENCE E2E (10 tests)
  # ============================================================================

  describe "Rule Inference E2E" do
    test "single rule inference" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      PrismaticLogicProlog.assert(kb, {:compound, :bird, [{:atom, :tweety}]})

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :can_fly, [{:var, "X"}]},
        [{:compound, :bird, [{:var, "X"}]}]
      )

      assert PrismaticLogicProlog.exists?(kb, {:compound, :can_fly, [{:atom, :tweety}]},
               max_depth: 5
             )

      GenServer.stop(kb)
    end

    test "multi-step inference chain" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Fact
      PrismaticLogicProlog.assert(kb, {:compound, :mammal, [{:atom, :dog}]})

      # Rules chain: mammal -> warm_blooded -> homeotherm
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :warm_blooded, [{:var, "X"}]},
        [{:compound, :mammal, [{:var, "X"}]}]
      )

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :homeotherm, [{:var, "X"}]},
        [{:compound, :warm_blooded, [{:var, "X"}]}]
      )

      assert PrismaticLogicProlog.exists?(kb, {:compound, :homeotherm, [{:atom, :dog}]},
               max_depth: 10
             )

      GenServer.stop(kb)
    end

    test "recursive ancestor query" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Family tree
      parents = [
        {:alice, :bob},
        {:bob, :charlie},
        {:charlie, :david},
        {:david, :eve}
      ]

      for {parent, child} <- parents do
        PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, parent}, {:atom, child}]})
      end

      # Ancestor rule (recursive)
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :ancestor, [{:var, "X"}, {:var, "Y"}]},
        [{:compound, :parent, [{:var, "X"}, {:var, "Y"}]}]
      )

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :ancestor, [{:var, "X"}, {:var, "Z"}]},
        [
          {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
          {:compound, :ancestor, [{:var, "Y"}, {:var, "Z"}]}
        ]
      )

      # Alice is ancestor of Eve through chain
      assert PrismaticLogicProlog.exists?(
               kb,
               {:compound, :ancestor, [{:atom, :alice}, {:atom, :eve}]},
               max_depth: 20
             )

      # All ancestors of Eve
      ancestors =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :ancestor, [{:var, "X"}, {:atom, :eve}]},
          max_depth: 20
        )

      # alice, bob, charlie, david
      assert length(ancestors) == 4

      GenServer.stop(kb)
    end

    test "rule with multiple body goals" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      PrismaticLogicProlog.assert(kb, {:compound, :person, [{:atom, :john}]})
      PrismaticLogicProlog.assert(kb, {:compound, :age, [{:atom, :john}, {:number, 25}]})
      PrismaticLogicProlog.assert(kb, {:compound, :employed, [{:atom, :john}]})

      # Eligible if person AND over 18 AND employed
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :eligible, [{:var, "X"}]},
        [
          {:compound, :person, [{:var, "X"}]},
          {:compound, :age, [{:var, "X"}, {:var, "A"}]},
          {:compound, :employed, [{:var, "X"}]}
        ]
      )

      assert PrismaticLogicProlog.exists?(kb, {:compound, :eligible, [{:atom, :john}]},
               max_depth: 10
             )

      GenServer.stop(kb)
    end

    test "rule producing multiple solutions" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      friends = [
        {:alice, :bob},
        {:alice, :charlie},
        {:alice, :david},
        {:bob, :eve}
      ]

      for {a, b} <- friends do
        PrismaticLogicProlog.assert(kb, {:compound, :friend, [{:atom, a}, {:atom, b}]})
      end

      # Find all friends of Alice
      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :friend, [{:atom, :alice}, {:var, "F"}]}
        )

      assert length(solutions) == 3

      GenServer.stop(kb)
    end

    test "transitive closure" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      edges = [{:a, :b}, {:b, :c}, {:c, :d}, {:d, :e}]

      for {from, to} <- edges do
        PrismaticLogicProlog.assert(kb, {:compound, :edge, [{:atom, from}, {:atom, to}]})
      end

      # path(X,Y) :- edge(X,Y).
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :path, [{:var, "X"}, {:var, "Y"}]},
        [{:compound, :edge, [{:var, "X"}, {:var, "Y"}]}]
      )

      # path(X,Z) :- edge(X,Y), path(Y,Z).
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :path, [{:var, "X"}, {:var, "Z"}]},
        [
          {:compound, :edge, [{:var, "X"}, {:var, "Y"}]},
          {:compound, :path, [{:var, "Y"}, {:var, "Z"}]}
        ]
      )

      # a can reach e
      assert PrismaticLogicProlog.exists?(
               kb,
               {:compound, :path, [{:atom, :a}, {:atom, :e}]},
               max_depth: 20
             )

      GenServer.stop(kb)
    end

    test "rule with same variable multiple times" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # reflexive pairs
      pairs = [:a, :b, :c]

      for p <- pairs do
        PrismaticLogicProlog.assert(kb, {:compound, :same, [{:atom, p}, {:atom, p}]})
      end

      # Find where X = Y
      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :same, [{:var, "X"}, {:var, "X"}]}
        )

      assert length(solutions) == 3

      GenServer.stop(kb)
    end

    test "rule with constants in body" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      PrismaticLogicProlog.assert(kb, {:compound, :citizen, [{:atom, :john}, {:atom, :usa}]})
      PrismaticLogicProlog.assert(kb, {:compound, :citizen, [{:atom, :alice}, {:atom, :uk}]})
      PrismaticLogicProlog.assert(kb, {:compound, :citizen, [{:atom, :bob}, {:atom, :usa}]})

      # us_citizen(X) :- citizen(X, usa).
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :us_citizen, [{:var, "X"}]},
        [{:compound, :citizen, [{:var, "X"}, {:atom, :usa}]}]
      )

      solutions =
        PrismaticLogicProlog.find_all(kb, {:compound, :us_citizen, [{:var, "X"}]}, max_depth: 5)

      # john and bob
      assert length(solutions) == 2

      GenServer.stop(kb)
    end

    test "multiple rules for same predicate" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      PrismaticLogicProlog.assert(kb, {:compound, :dog, [{:atom, :fido}]})
      PrismaticLogicProlog.assert(kb, {:compound, :cat, [{:atom, :whiskers}]})
      PrismaticLogicProlog.assert(kb, {:compound, :bird, [{:atom, :tweety}]})

      # pet(X) :- dog(X).
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :pet, [{:var, "X"}]},
        [{:compound, :dog, [{:var, "X"}]}]
      )

      # pet(X) :- cat(X).
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :pet, [{:var, "X"}]},
        [{:compound, :cat, [{:var, "X"}]}]
      )

      # pet(X) :- bird(X).
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :pet, [{:var, "X"}]},
        [{:compound, :bird, [{:var, "X"}]}]
      )

      solutions =
        PrismaticLogicProlog.find_all(kb, {:compound, :pet, [{:var, "X"}]}, max_depth: 5)

      assert length(solutions) == 3

      GenServer.stop(kb)
    end

    test "nested compound terms in rules" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # employee(person(name(john), dept(sales))).
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :employee,
         [
           {:compound, :person,
            [
              {:compound, :name, [{:atom, :john}]},
              {:compound, :dept, [{:atom, :sales}]}
            ]}
         ]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :employee,
         [
           {:compound, :person,
            [
              {:compound, :name, [{:atom, :alice}]},
              {:compound, :dept, [{:atom, :engineering}]}
            ]}
         ]}
      )

      # in_sales(X) :- employee(person(name(X), dept(sales))).
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :in_sales, [{:var, "X"}]},
        [
          {:compound, :employee,
           [
             {:compound, :person,
              [
                {:compound, :name, [{:var, "X"}]},
                {:compound, :dept, [{:atom, :sales}]}
              ]}
           ]}
        ]
      )

      solutions =
        PrismaticLogicProlog.find_all(kb, {:compound, :in_sales, [{:var, "X"}]}, max_depth: 5)

      assert length(solutions) == 1
      assert hd(solutions)["X"] == {:atom, :john}

      GenServer.stop(kb)
    end
  end

  # ============================================================================
  # SECTION 3: COMPLEX QUERY PATTERNS E2E (10 tests)
  # ============================================================================

  describe "Complex Query Patterns E2E" do
    test "join query across predicates" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Database-like scenario
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :order, [{:atom, :o1}, {:atom, :c1}, {:number, 100}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :order, [{:atom, :o2}, {:atom, :c2}, {:number, 200}]}
      )

      PrismaticLogicProlog.assert(kb, {:compound, :customer, [{:atom, :c1}, {:atom, :alice}]})
      PrismaticLogicProlog.assert(kb, {:compound, :customer, [{:atom, :c2}, {:atom, :bob}]})

      # Join: order_with_name(OrderId, Name, Amount) :-
      #   order(OrderId, CustomerId, Amount),
      #   customer(CustomerId, Name).
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :order_with_name, [{:var, "O"}, {:var, "N"}, {:var, "A"}]},
        [
          {:compound, :order, [{:var, "O"}, {:var, "C"}, {:var, "A"}]},
          {:compound, :customer, [{:var, "C"}, {:var, "N"}]}
        ]
      )

      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :order_with_name, [{:var, "O"}, {:var, "N"}, {:var, "A"}]},
          max_depth: 10
        )

      assert length(solutions) == 2

      GenServer.stop(kb)
    end

    test "self-join scenario" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Same person at different locations
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :at, [{:atom, :john}, {:atom, :office}, {:number, 9}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :at, [{:atom, :john}, {:atom, :home}, {:number, 18}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :at, [{:atom, :alice}, {:atom, :office}, {:number, 10}]}
      )

      # Find person who was at two different locations
      # moved(P, L1, L2) :- at(P, L1, T1), at(P, L2, T2), L1 \= L2.
      # We can simulate this by querying and filtering
      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :at, [{:var, "P"}, {:var, "L"}, {:var, "T"}]}
        )

      # Group by person and count locations
      by_person = Enum.group_by(solutions, fn s -> s["P"] end)
      movers = Enum.filter(by_person, fn {_p, locs} -> length(locs) > 1 end)
      # john
      assert length(movers) == 1

      GenServer.stop(kb)
    end

    test "aggregation-like query" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Sales data
      sales = [
        {:jan, 1000},
        {:feb, 1200},
        {:mar, 800},
        {:apr, 1500},
        {:may, 900}
      ]

      for {month, amount} <- sales do
        PrismaticLogicProlog.assert(kb, {:compound, :sale, [{:atom, month}, {:number, amount}]})
      end

      all_sales =
        PrismaticLogicProlog.find_all(kb, {:compound, :sale, [{:var, "M"}, {:var, "A"}]})

      total =
        Enum.reduce(all_sales, 0, fn s, acc ->
          {:number, a} = s["A"]
          acc + a
        end)

      assert total == 5400

      GenServer.stop(kb)
    end

    test "exists subquery" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Customers with orders
      PrismaticLogicProlog.assert(kb, {:compound, :customer, [{:atom, :c1}]})
      PrismaticLogicProlog.assert(kb, {:compound, :customer, [{:atom, :c2}]})
      PrismaticLogicProlog.assert(kb, {:compound, :customer, [{:atom, :c3}]})
      PrismaticLogicProlog.assert(kb, {:compound, :order, [{:atom, :o1}, {:atom, :c1}]})
      PrismaticLogicProlog.assert(kb, {:compound, :order, [{:atom, :o2}, {:atom, :c1}]})
      PrismaticLogicProlog.assert(kb, {:compound, :order, [{:atom, :o3}, {:atom, :c2}]})

      # Find customers with at least one order
      all_customers = PrismaticLogicProlog.find_all(kb, {:compound, :customer, [{:var, "C"}]})

      with_orders =
        Enum.filter(all_customers, fn sol ->
          PrismaticLogicProlog.exists?(kb, {:compound, :order, [{:var, "_O"}, sol["C"]]})
        end)

      # c1 and c2
      assert length(with_orders) == 2

      GenServer.stop(kb)
    end

    test "graph cycle detection" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Graph with a cycle: a -> b -> c -> a
      edges = [{:a, :b}, {:b, :c}, {:c, :a}, {:c, :d}]

      for {from, to} <- edges do
        PrismaticLogicProlog.assert(kb, {:compound, :edge, [{:atom, from}, {:atom, to}]})
      end

      # reachable
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :reachable, [{:var, "X"}, {:var, "Y"}]},
        [{:compound, :edge, [{:var, "X"}, {:var, "Y"}]}]
      )

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :reachable, [{:var, "X"}, {:var, "Z"}]},
        [
          {:compound, :edge, [{:var, "X"}, {:var, "Y"}]},
          {:compound, :reachable, [{:var, "Y"}, {:var, "Z"}]}
        ]
      )

      # Can a reach itself? (cycle detection)
      has_cycle =
        PrismaticLogicProlog.exists?(
          kb,
          {:compound, :reachable, [{:atom, :a}, {:atom, :a}]},
          max_depth: 10
        )

      assert has_cycle

      GenServer.stop(kb)
    end

    test "bidirectional relationship" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # friend is symmetric
      PrismaticLogicProlog.assert(kb, {:compound, :knows, [{:atom, :alice}, {:atom, :bob}]})
      PrismaticLogicProlog.assert(kb, {:compound, :knows, [{:atom, :charlie}, {:atom, :alice}]})

      # friend(X,Y) :- knows(X,Y).
      # friend(X,Y) :- knows(Y,X).
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :friend, [{:var, "X"}, {:var, "Y"}]},
        [{:compound, :knows, [{:var, "X"}, {:var, "Y"}]}]
      )

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :friend, [{:var, "X"}, {:var, "Y"}]},
        [{:compound, :knows, [{:var, "Y"}, {:var, "X"}]}]
      )

      # bob is friend of alice (reverse direction)
      assert PrismaticLogicProlog.exists?(
               kb,
               {:compound, :friend, [{:atom, :bob}, {:atom, :alice}]},
               max_depth: 5
             )

      GenServer.stop(kb)
    end

    test "filtering with computed condition" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Products with prices
      products = [
        {:laptop, 1000},
        {:phone, 500},
        {:tablet, 300},
        {:headphones, 50}
      ]

      for {name, price} <- products do
        PrismaticLogicProlog.assert(kb, {:compound, :product, [{:atom, name}, {:number, price}]})
      end

      # Find expensive products (>= 500)
      all = PrismaticLogicProlog.find_all(kb, {:compound, :product, [{:var, "N"}, {:var, "P"}]})

      expensive =
        Enum.filter(all, fn s ->
          {:number, p} = s["P"]
          p >= 500
        end)

      # laptop and phone
      assert length(expensive) == 2

      GenServer.stop(kb)
    end

    test "hierarchical query" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Org chart
      reports = [
        {:ceo, :vp1},
        {:ceo, :vp2},
        {:vp1, :manager1},
        {:vp1, :manager2},
        {:vp2, :manager3},
        {:manager1, :emp1},
        {:manager1, :emp2}
      ]

      for {boss, sub} <- reports do
        PrismaticLogicProlog.assert(kb, {:compound, :reports_to, [{:atom, sub}, {:atom, boss}]})
      end

      # Find all subordinates (transitive)
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :under, [{:var, "X"}, {:var, "Y"}]},
        [{:compound, :reports_to, [{:var, "X"}, {:var, "Y"}]}]
      )

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :under, [{:var, "X"}, {:var, "Z"}]},
        [
          {:compound, :reports_to, [{:var, "X"}, {:var, "Y"}]},
          {:compound, :under, [{:var, "Y"}, {:var, "Z"}]}
        ]
      )

      # All people under CEO
      under_ceo =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :under, [{:var, "X"}, {:atom, :ceo}]},
          max_depth: 20
        )

      assert length(under_ceo) == 7

      GenServer.stop(kb)
    end

    test "mutual exclusion check" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Room bookings
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :booked, [{:atom, :room1}, {:number, 9}, {:number, 10}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :booked, [{:atom, :room1}, {:number, 10}, {:number, 11}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :booked, [{:atom, :room1}, {:number, 14}, {:number, 15}]}
      )

      # Check if 9-10 slot is taken
      is_taken =
        PrismaticLogicProlog.exists?(
          kb,
          {:compound, :booked, [{:atom, :room1}, {:number, 9}, {:var, "_E"}]}
        )

      assert is_taken

      # Check if 11-12 slot is available
      is_available_11 =
        not PrismaticLogicProlog.exists?(
          kb,
          {:compound, :booked, [{:atom, :room1}, {:number, 11}, {:var, "_E"}]}
        )

      assert is_available_11

      GenServer.stop(kb)
    end

    test "temporal sequence validation" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Events with timestamps
      events = [
        {:created, 1},
        {:submitted, 2},
        {:approved, 3},
        {:completed, 4}
      ]

      for {event, time} <- events do
        PrismaticLogicProlog.assert(kb, {:compound, :event, [{:atom, event}, {:number, time}]})
      end

      # Verify sequence
      all_events =
        PrismaticLogicProlog.find_all(kb, {:compound, :event, [{:var, "E"}, {:var, "T"}]})

      times =
        Enum.map(all_events, fn s ->
          {:number, t} = s["T"]
          t
        end)
        |> Enum.sort()

      assert times == [1, 2, 3, 4]

      GenServer.stop(kb)
    end
  end

  # ============================================================================
  # SECTION 4: CONCURRENT E2E TESTS (10 tests)
  # ============================================================================

  describe "Concurrent E2E Tests" do
    test "parallel reads" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      for i <- 1..100, do: PrismaticLogicProlog.assert(kb, {:compound, :item, [{:number, i}]})

      results =
        1..10
        |> Task.async_stream(
          fn _ ->
            PrismaticLogicProlog.find_all(kb, {:compound, :item, [{:var, "X"}]})
          end,
          max_concurrency: 10
        )
        |> Enum.map(fn {:ok, res} -> res end)

      assert Enum.all?(results, fn r -> length(r) == 100 end)

      GenServer.stop(kb)
    end

    test "parallel queries with different predicates" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      for i <- 1..50 do
        PrismaticLogicProlog.assert(kb, {:compound, :type_a, [{:number, i}]})
        PrismaticLogicProlog.assert(kb, {:compound, :type_b, [{:number, i * 2}]})
        PrismaticLogicProlog.assert(kb, {:compound, :type_c, [{:number, i * 3}]})
      end

      tasks = [
        Task.async(fn -> PrismaticLogicProlog.count(kb, {:compound, :type_a, [{:var, "X"}]}) end),
        Task.async(fn -> PrismaticLogicProlog.count(kb, {:compound, :type_b, [{:var, "X"}]}) end),
        Task.async(fn -> PrismaticLogicProlog.count(kb, {:compound, :type_c, [{:var, "X"}]}) end)
      ]

      [count_a, count_b, count_c] = Task.await_many(tasks)
      assert count_a == 50
      assert count_b == 50
      assert count_c == 50

      GenServer.stop(kb)
    end

    test "stress test with many concurrent queries" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      for i <- 1..200, do: PrismaticLogicProlog.assert(kb, {:compound, :stress, [{:number, i}]})

      results =
        1..100
        |> Task.async_stream(
          fn _ ->
            PrismaticLogicProlog.exists?(
              kb,
              {:compound, :stress, [{:number, :rand.uniform(200)}]}
            )
          end,
          max_concurrency: 50
        )
        |> Enum.map(fn {:ok, res} -> res end)

      assert Enum.all?(results, & &1)

      GenServer.stop(kb)
    end

    test "concurrent rule inference" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Setup family tree
      for i <- 1..10, j <- (i * 10)..(i * 10 + 5) do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :parent,
           [{:atom, String.to_atom("p#{i}")}, {:atom, String.to_atom("c#{j}")}]}
        )
      end

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :has_child, [{:var, "X"}]},
        [{:compound, :parent, [{:var, "X"}, {:var, "_Y"}]}]
      )

      results =
        1..20
        |> Task.async_stream(
          fn i ->
            parent = String.to_atom("p#{rem(i, 10) + 1}")

            PrismaticLogicProlog.exists?(kb, {:compound, :has_child, [{:atom, parent}]},
              max_depth: 5
            )
          end,
          max_concurrency: 20
        )
        |> Enum.map(fn {:ok, res} -> res end)

      assert Enum.all?(results, & &1)

      GenServer.stop(kb)
    end

    test "isolated knowledge bases under concurrency" do
      kbs =
        for _ <- 1..5 do
          {:ok, kb} = PrismaticLogicProlog.start_link()
          kb
        end

      tasks =
        Enum.map(Enum.with_index(kbs), fn {kb, idx} ->
          Task.async(fn ->
            for i <- 1..100 do
              PrismaticLogicProlog.assert(kb, {:compound, :data, [{:number, idx * 1000 + i}]})
            end

            PrismaticLogicProlog.count(kb, {:compound, :data, [{:var, "X"}]})
          end)
        end)

      counts = Task.await_many(tasks, 10_000)
      assert Enum.all?(counts, fn c -> c == 100 end)

      Enum.each(kbs, &GenServer.stop/1)
    end

    test "mixed read/write operations" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Initial data
      for i <- 1..50, do: PrismaticLogicProlog.assert(kb, {:compound, :initial, [{:number, i}]})

      # Concurrent operations
      writer =
        Task.async(fn ->
          for i <- 51..100 do
            PrismaticLogicProlog.assert(kb, {:compound, :added, [{:number, i}]})
            Process.sleep(1)
          end

          :done
        end)

      readers =
        for _ <- 1..5 do
          Task.async(fn ->
            for _ <- 1..10 do
              PrismaticLogicProlog.count(kb, {:compound, :initial, [{:var, "X"}]})
              Process.sleep(2)
            end

            :done
          end)
        end

      assert Task.await(writer) == :done
      assert Enum.all?(Task.await_many(readers), fn r -> r == :done end)

      GenServer.stop(kb)
    end

    test "concurrent find_first operations" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      for i <- 1..500, do: PrismaticLogicProlog.assert(kb, {:compound, :record, [{:number, i}]})

      results =
        1..50
        |> Task.async_stream(
          fn _ ->
            {:ok, sol} = PrismaticLogicProlog.find_first(kb, {:compound, :record, [{:var, "X"}]})
            sol
          end,
          max_concurrency: 50
        )
        |> Enum.map(fn {:ok, res} -> res end)

      assert length(results) == 50
      assert Enum.all?(results, fn r -> Map.has_key?(r, "X") end)

      GenServer.stop(kb)
    end

    test "concurrent stream consumption" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      for i <- 1..1000,
          do: PrismaticLogicProlog.assert(kb, {:compound, :streamed, [{:number, i}]})

      tasks =
        for take_count <- [10, 20, 30, 50, 100] do
          Task.async(fn ->
            kb
            |> PrismaticLogicProlog.query({:compound, :streamed, [{:var, "X"}]})
            |> Enum.take(take_count)
            |> length()
          end)
        end

      results = Task.await_many(tasks)
      assert results == [10, 20, 30, 50, 100]

      GenServer.stop(kb)
    end

    test "parallel knowledge base operations with rules" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Base facts
      for i <- 1..100 do
        PrismaticLogicProlog.assert(kb, {:compound, :base, [{:number, i}]})
      end

      # Rule
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :derived, [{:var, "X"}]},
        [{:compound, :base, [{:var, "X"}]}]
      )

      tasks =
        for _ <- 1..20 do
          Task.async(fn ->
            PrismaticLogicProlog.find_all(kb, {:compound, :derived, [{:var, "X"}]}, max_depth: 5)
          end)
        end

      results = Task.await_many(tasks, 10_000)
      assert Enum.all?(results, fn r -> length(r) == 100 end)

      GenServer.stop(kb)
    end

    test "rapid sequential operations" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Rapid fire operations
      for i <- 1..500 do
        PrismaticLogicProlog.assert(kb, {:compound, :rapid, [{:number, i}]})

        if rem(i, 50) == 0 do
          count = PrismaticLogicProlog.count(kb, {:compound, :rapid, [{:var, "X"}]})
          assert count >= i
        end
      end

      final_count = PrismaticLogicProlog.count(kb, {:compound, :rapid, [{:var, "X"}]})
      assert final_count == 500

      GenServer.stop(kb)
    end
  end
end
