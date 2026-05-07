# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: Test fixtures use bounded `for i <- 1..N` loops; atoms in test scope only.
defmodule PrismaticLogicProlog.Integration.FinancialFraudDetectionTest do
  @moduledoc """
  FINANCIAL FRAUD DETECTION INTEGRATION TESTS
  ==============================================

  End-to-end integration tests for financial fraud detection using the Prolog engine.
  Tests real-world financial investigation scenarios including:
  - Suspicious transaction detection
  - Circular transaction patterns (layering)
  - Structuring detection (smurfing)
  - KYC/AML compliance
  - Shell company detection
  - Unusual account activity

  Total: 30+ tests
  """

  use ExUnit.Case, async: true

  alias PrismaticLogicProlog
  alias PrismaticLogicProlog.Unification

  @moduletag :financial_fraud_integration

  # ============================================================================
  # SECTION 1: SUSPICIOUS TRANSACTION DETECTION (10 tests)
  # ============================================================================

  describe "Suspicious Transaction Detection" do
    setup do
      {:ok, kb} = PrismaticLogicProlog.start_link()
      %{kb: kb}
    end

    test "detects large transactions above threshold", %{kb: kb} do
      # Transaction threshold rule
      threshold = 10_000

      transactions = [
        {:tx1, :acc1, :acc2, 5000},
        {:tx2, :acc2, :acc3, 15_000},
        {:tx3, :acc3, :acc4, 8000},
        {:tx4, :acc4, :acc5, 50_000},
        {:tx5, :acc5, :acc6, 3000}
      ]

      for {tx, from, to, amount} <- transactions do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :transaction,
           [
             {:atom, tx},
             {:atom, from},
             {:atom, to},
             {:number, amount}
           ]}
        )
      end

      # Find all transactions
      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :transaction, [{:var, "TX"}, {:var, "F"}, {:var, "T"}, {:var, "A"}]}
        )

      large_transactions =
        Enum.filter(solutions, fn sol ->
          case sol["A"] do
            {:number, amount} when amount > threshold -> true
            _ -> false
          end
        end)

      # tx2 (15000) and tx4 (50000)
      assert length(large_transactions) == 2
    end

    test "detects rapid transaction velocity", %{kb: kb} do
      # Multiple transactions in short time window
      for i <- 1..10 do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :transaction_time,
           [
             {:atom, :account_1},
             {:atom, String.to_atom("tx_#{i}")},
             {:number, i * 5}
           ]}
        )
      end

      # Count transactions within time window (0-50)
      transactions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :transaction_time, [{:atom, :account_1}, {:var, "TX"}, {:var, "T"}]}
        )

      in_window =
        Enum.filter(transactions, fn sol ->
          case sol["T"] do
            {:number, t} when t <= 50 -> true
            _ -> false
          end
        end)

      assert length(in_window) == 10, "High velocity detected: 10 transactions in window"
    end

    test "identifies unusual transaction amounts", %{kb: kb} do
      # Historical average: 1000
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :account_avg, [{:atom, :acc1}, {:number, 1000}]}
      )

      # Recent transactions
      recent = [
        {:tx1, 1100},
        {:tx2, 950},
        # 5x average - unusual
        {:tx3, 5000},
        {:tx4, 1200},
        # 15x average - very unusual
        {:tx5, 15_000}
      ]

      for {tx, amount} <- recent do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :recent_tx,
           [
             {:atom, :acc1},
             {:atom, tx},
             {:number, amount}
           ]}
        )
      end

      # Find unusual (>3x average)
      {:ok, avg} =
        PrismaticLogicProlog.find_first(
          kb,
          {:compound, :account_avg, [{:atom, :acc1}, {:var, "A"}]}
        )

      {:number, avg_amount} = avg["A"]

      transactions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :recent_tx, [{:atom, :acc1}, {:var, "TX"}, {:var, "A"}]}
        )

      unusual =
        Enum.filter(transactions, fn sol ->
          case sol["A"] do
            {:number, a} when a > avg_amount * 3 -> true
            _ -> false
          end
        end)

      # tx3 and tx5
      assert length(unusual) == 2
    end

    test "detects foreign jurisdiction transactions", %{kb: kb} do
      # High-risk jurisdictions
      high_risk = [:cayman_islands, :british_virgin_islands, :panama, :seychelles]

      for jurisdiction <- high_risk do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :high_risk_jurisdiction, [{:atom, jurisdiction}]}
        )
      end

      # Transactions to high-risk jurisdictions
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :tx_jurisdiction, [{:atom, :tx1}, {:atom, :usa}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :tx_jurisdiction, [{:atom, :tx2}, {:atom, :cayman_islands}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :tx_jurisdiction, [{:atom, :tx3}, {:atom, :germany}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :tx_jurisdiction, [{:atom, :tx4}, {:atom, :panama}]}
      )

      # Find high-risk transactions
      high_risk_txs =
        for {tx, jurisdiction} <- [
              {:tx1, :usa},
              {:tx2, :cayman_islands},
              {:tx3, :germany},
              {:tx4, :panama}
            ],
            PrismaticLogicProlog.exists?(
              kb,
              {:compound, :high_risk_jurisdiction, [{:atom, jurisdiction}]}
            ),
            do: tx

      # tx2 and tx4
      assert length(high_risk_txs) == 2
    end

    test "identifies round amount transactions", %{kb: kb} do
      # Round amounts are suspicious (exactly 10000, 50000, etc.)
      transactions = [
        {:tx1, 10_000},
        {:tx2, 9999},
        {:tx3, 50_000},
        {:tx4, 12_345},
        {:tx5, 100_000}
      ]

      for {tx, amount} <- transactions do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :tx_amount,
           [
             {:atom, tx},
             {:number, amount}
           ]}
        )
      end

      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :tx_amount, [{:var, "TX"}, {:var, "A"}]}
        )

      round_amounts =
        Enum.filter(solutions, fn sol ->
          case sol["A"] do
            {:number, a} when rem(a, 10_000) == 0 -> true
            _ -> false
          end
        end)

      # tx1, tx3, tx5
      assert length(round_amounts) == 3
    end

    test "detects transactions just below reporting threshold", %{kb: kb} do
      # Transactions just below 10000 (structuring indicator)
      transactions = [
        {:tx1, 9900},
        {:tx2, 9850},
        {:tx3, 9999},
        {:tx4, 5000},
        {:tx5, 9800}
      ]

      for {tx, amount} <- transactions do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :tx_amount,
           [
             {:atom, tx},
             {:number, amount}
           ]}
        )
      end

      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :tx_amount, [{:var, "TX"}, {:var, "A"}]}
        )

      just_below =
        Enum.filter(solutions, fn sol ->
          case sol["A"] do
            {:number, a} when a >= 9500 and a < 10_000 -> true
            _ -> false
          end
        end)

      # tx1, tx2, tx3, tx5
      assert length(just_below) == 4
    end

    test "flags cash-intensive businesses", %{kb: kb} do
      cash_intensive = [:restaurant, :car_wash, :casino, :pawn_shop, :convenience_store]

      for business <- cash_intensive do
        PrismaticLogicProlog.assert(kb, {:compound, :cash_intensive, [{:atom, business}]})
      end

      # Accounts by business type
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :account_business, [{:atom, :acc1}, {:atom, :restaurant}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :account_business, [{:atom, :acc2}, {:atom, :software}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :account_business, [{:atom, :acc3}, {:atom, :casino}]}
      )

      # Find cash-intensive accounts
      cash_accounts =
        for {acc, biz} <- [{:acc1, :restaurant}, {:acc2, :software}, {:acc3, :casino}],
            PrismaticLogicProlog.exists?(kb, {:compound, :cash_intensive, [{:atom, biz}]}),
            do: acc

      # acc1 and acc3
      assert length(cash_accounts) == 2
    end

    test "detects dormant account activity", %{kb: kb} do
      # Account dormant for 365 days, then sudden activity
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :dormant_days, [{:atom, :acc1}, {:number, 400}]}
      )

      PrismaticLogicProlog.assert(kb, {:compound, :dormant_days, [{:atom, :acc2}, {:number, 30}]})

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :dormant_days, [{:atom, :acc3}, {:number, 500}]}
      )

      # Find long-dormant accounts (>365 days)
      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :dormant_days, [{:var, "A"}, {:var, "D"}]}
        )

      long_dormant =
        Enum.filter(solutions, fn sol ->
          case sol["D"] do
            {:number, d} when d > 365 -> true
            _ -> false
          end
        end)

      # acc1 and acc3
      assert length(long_dormant) == 2
    end

    test "identifies multiple beneficiaries", %{kb: kb} do
      # One sender, many recipients in short time
      for i <- 1..15 do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :transfer,
           [
             {:atom, :sender_1},
             {:atom, String.to_atom("recipient_#{i}")},
             {:number, 1000}
           ]}
        )
      end

      recipient_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :transfer, [{:atom, :sender_1}, {:var, "R"}, {:var, "A"}]}
        )

      assert recipient_count == 15, "Multiple beneficiaries detected"
    end

    test "flags politically exposed persons", %{kb: kb} do
      peps = [:minister_smith, :senator_jones, :mayor_brown]

      for pep <- peps do
        PrismaticLogicProlog.assert(kb, {:compound, :pep, [{:atom, pep}]})
      end

      # Transactions involving PEPs
      PrismaticLogicProlog.assert(kb, {:compound, :tx_party, [{:atom, :tx1}, {:atom, :john_doe}]})

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :tx_party, [{:atom, :tx2}, {:atom, :minister_smith}]}
      )

      PrismaticLogicProlog.assert(kb, {:compound, :tx_party, [{:atom, :tx3}, {:atom, :jane_doe}]})

      # Find PEP transactions
      pep_txs =
        for {tx, party} <- [{:tx1, :john_doe}, {:tx2, :minister_smith}, {:tx3, :jane_doe}],
            PrismaticLogicProlog.exists?(kb, {:compound, :pep, [{:atom, party}]}),
            do: tx

      # tx2
      assert length(pep_txs) == 1
    end
  end

  # ============================================================================
  # SECTION 2: CIRCULAR TRANSACTION PATTERNS (10 tests)
  # ============================================================================

  describe "Circular Transaction Patterns (Layering)" do
    setup do
      {:ok, kb} = PrismaticLogicProlog.start_link()
      %{kb: kb}
    end

    test "detects simple circular pattern A -> B -> A", %{kb: kb} do
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :transfer, [{:atom, :a}, {:atom, :b}, {:number, 10_000}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :transfer, [{:atom, :b}, {:atom, :a}, {:number, 9500}]}
      )

      # Check if both directions exist
      a_to_b =
        PrismaticLogicProlog.exists?(
          kb,
          {:compound, :transfer, [{:atom, :a}, {:atom, :b}, {:var, "_"}]}
        )

      b_to_a =
        PrismaticLogicProlog.exists?(
          kb,
          {:compound, :transfer, [{:atom, :b}, {:atom, :a}, {:var, "_"}]}
        )

      assert a_to_b and b_to_a, "Circular pattern detected: A -> B -> A"
    end

    test "detects three-node circular pattern A -> B -> C -> A", %{kb: kb} do
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :transfer, [{:atom, :a}, {:atom, :b}, {:number, 10_000}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :transfer, [{:atom, :b}, {:atom, :c}, {:number, 9000}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :transfer, [{:atom, :c}, {:atom, :a}, {:number, 8500}]}
      )

      # Define path for reachability
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :reaches, [{:var, "X"}, {:var, "Y"}]},
        [{:compound, :transfer, [{:var, "X"}, {:var, "Y"}, {:var, "_"}]}]
      )

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :reaches, [{:var, "X"}, {:var, "Z"}]},
        [
          {:compound, :transfer, [{:var, "X"}, {:var, "Y"}, {:var, "_"}]},
          {:compound, :reaches, [{:var, "Y"}, {:var, "Z"}]}
        ]
      )

      # Check if A can reach itself
      cycle_exists =
        PrismaticLogicProlog.exists?(
          kb,
          {:compound, :reaches, [{:atom, :a}, {:atom, :a}]},
          max_depth: 10
        )

      assert cycle_exists, "Circular pattern detected: A -> B -> C -> A"
    end

    test "detects complex layering pattern", %{kb: kb} do
      # Money flows: Source -> Layer1 -> Layer2 -> Layer3 -> Destination
      # With some return flows
      layers = [
        {:source, :layer1_a, 50_000},
        {:source, :layer1_b, 30_000},
        {:layer1_a, :layer2_a, 25_000},
        {:layer1_a, :layer2_b, 24_000},
        {:layer1_b, :layer2_a, 15_000},
        {:layer1_b, :layer2_b, 14_000},
        {:layer2_a, :destination, 40_000},
        {:layer2_b, :destination, 37_000}
      ]

      for {from, to, amount} <- layers do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :flow,
           [
             {:atom, from},
             {:atom, to},
             {:number, amount}
           ]}
        )
      end

      # Count total inflows to destination
      inflows =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :flow, [{:var, "F"}, {:atom, :destination}, {:var, "A"}]}
        )

      total_inflow =
        Enum.reduce(inflows, 0, fn sol, acc ->
          {:number, a} = sol["A"]
          acc + a
        end)

      # Total inflow should be close to total outflow from source (minus layering fees)
      assert total_inflow >= 70_000, "Layering detected with significant value preservation"
    end

    test "identifies money mules in chain", %{kb: kb} do
      # Money mule: account that quickly receives and forwards money
      transfers = [
        {:external, :mule1, 10_000, 100},
        {:mule1, :mule2, 9800, 105},
        {:mule2, :mule3, 9600, 110},
        {:mule3, :offshore, 9400, 115}
      ]

      for {from, to, amount, time} <- transfers do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :timed_transfer,
           [
             {:atom, from},
             {:atom, to},
             {:number, amount},
             {:number, time}
           ]}
        )
      end

      # Find accounts that receive and send within short time
      accounts = [:mule1, :mule2, :mule3]

      mules =
        Enum.filter(accounts, fn acc ->
          receives =
            PrismaticLogicProlog.exists?(
              kb,
              {:compound, :timed_transfer,
               [{:var, "_From"}, {:atom, acc}, {:var, "_Amt1"}, {:var, "_T1"}]}
            )

          sends =
            PrismaticLogicProlog.exists?(
              kb,
              {:compound, :timed_transfer,
               [{:atom, acc}, {:var, "_To"}, {:var, "_Amt2"}, {:var, "_T2"}]}
            )

          receives and sends
        end)

      assert length(mules) == 3, "Money mule chain detected"
    end

    test "calculates layering depth", %{kb: kb} do
      # Create 5-layer deep structure
      for i <- 0..4 do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :layer,
           [
             {:atom, String.to_atom("l#{i}")},
             {:atom, String.to_atom("l#{i + 1}")},
             {:number, i + 1}
           ]}
        )
      end

      # Count layers
      layer_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :layer, [{:var, "F"}, {:var, "T"}, {:var, "L"}]}
        )

      assert layer_count == 5
    end

    test "detects split and merge patterns", %{kb: kb} do
      # One source splits to multiple, then merges back
      # Split phase
      for i <- 1..5 do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :split,
           [
             {:atom, :source},
             {:atom, String.to_atom("split_#{i}")},
             {:number, 2000}
           ]}
        )
      end

      # Merge phase
      for i <- 1..5 do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :merge,
           [
             {:atom, String.to_atom("split_#{i}")},
             {:atom, :destination},
             {:number, 1900}
           ]}
        )
      end

      split_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :split, [{:atom, :source}, {:var, "T"}, {:var, "A"}]}
        )

      merge_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :merge, [{:var, "F"}, {:atom, :destination}, {:var, "A"}]}
        )

      assert split_count == 5
      assert merge_count == 5
      assert split_count == merge_count, "Split-merge pattern detected"
    end

    test "identifies shell company chains", %{kb: kb} do
      # Shell companies in ownership chain
      shells = [:shell_a, :shell_b, :shell_c, :shell_d]

      for shell <- shells do
        PrismaticLogicProlog.assert(kb, {:compound, :shell_company, [{:atom, shell}]})
      end

      # Ownership chain
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :owns, [{:atom, :real_company}, {:atom, :shell_a}]}
      )

      PrismaticLogicProlog.assert(kb, {:compound, :owns, [{:atom, :shell_a}, {:atom, :shell_b}]})
      PrismaticLogicProlog.assert(kb, {:compound, :owns, [{:atom, :shell_b}, {:atom, :shell_c}]})
      PrismaticLogicProlog.assert(kb, {:compound, :owns, [{:atom, :shell_c}, {:atom, :shell_d}]})

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :owns, [{:atom, :shell_d}, {:atom, :target_asset}]}
      )

      # Count shell companies in chain
      shell_count = PrismaticLogicProlog.count(kb, {:compound, :shell_company, [{:var, "S"}]})
      assert shell_count == 4, "Shell company chain detected"
    end

    test "calculates value lost in layering", %{kb: kb} do
      # Track value through layers
      layers = [
        {:source, :l1, 100_000},
        # 3% fee
        {:l1, :l2, 97_000},
        # 3% fee
        {:l2, :l3, 94_000},
        # 3% fee
        {:l3, :destination, 91_000}
      ]

      for {from, to, amount} <- layers do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :layer_transfer,
           [
             {:atom, from},
             {:atom, to},
             {:number, amount}
           ]}
        )
      end

      {:ok, source} =
        PrismaticLogicProlog.find_first(
          kb,
          {:compound, :layer_transfer, [{:atom, :source}, {:var, "_"}, {:var, "A"}]}
        )

      {:number, initial} = source["A"]

      {:ok, dest} =
        PrismaticLogicProlog.find_first(
          kb,
          {:compound, :layer_transfer, [{:var, "_"}, {:atom, :destination}, {:var, "A"}]}
        )

      {:number, final} = dest["A"]

      loss_percentage = (initial - final) / initial * 100

      assert loss_percentage > 5, "Value lost in layering: #{loss_percentage}%"
    end

    test "detects timing patterns in circular flows", %{kb: kb} do
      # Transactions at regular intervals (suspicious)
      for i <- 1..5 do
        PrismaticLogicProlog.assert(kb, {:compound, :timed_flow,
         [
           # Every hour
           {:atom, :acc1},
           {:atom, :acc2},
           {:number, 1000},
           {:number, i * 3600}
         ]})
      end

      transactions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :timed_flow, [{:atom, :acc1}, {:atom, :acc2}, {:var, "A"}, {:var, "T"}]}
        )

      times =
        Enum.map(transactions, fn sol ->
          {:number, t} = sol["T"]
          t
        end)
        |> Enum.sort()

      # Check for regular intervals
      intervals =
        Enum.zip(times, Enum.drop(times, 1))
        |> Enum.map(fn {t1, t2} -> t2 - t1 end)

      all_same = Enum.all?(intervals, fn i -> i == 3600 end)
      assert all_same, "Regular timing pattern detected"
    end

    test "identifies beneficial owner through layers", %{kb: kb} do
      # Ultimate beneficial owner hidden behind layers
      PrismaticLogicProlog.assert(kb, {:compound, :controls, [{:atom, :ubo}, {:atom, :holding}]})

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :controls, [{:atom, :holding}, {:atom, :subsidiary}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :controls, [{:atom, :subsidiary}, {:atom, :operating}]}
      )

      # Define transitive control
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :ultimate_controls, [{:var, "X"}, {:var, "Y"}]},
        [{:compound, :controls, [{:var, "X"}, {:var, "Y"}]}]
      )

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :ultimate_controls, [{:var, "X"}, {:var, "Z"}]},
        [
          {:compound, :controls, [{:var, "X"}, {:var, "Y"}]},
          {:compound, :ultimate_controls, [{:var, "Y"}, {:var, "Z"}]}
        ]
      )

      # UBO should ultimately control operating company
      controls =
        PrismaticLogicProlog.exists?(
          kb,
          {:compound, :ultimate_controls, [{:atom, :ubo}, {:atom, :operating}]},
          max_depth: 10
        )

      assert controls, "UBO identified through control chain"
    end
  end

  # ============================================================================
  # SECTION 3: STRUCTURING DETECTION (10 tests)
  # ============================================================================

  describe "Structuring Detection (Smurfing)" do
    setup do
      {:ok, kb} = PrismaticLogicProlog.start_link()
      %{kb: kb}
    end

    test "detects multiple deposits just under threshold", %{kb: kb} do
      # Multiple deposits of $9,900 (just under $10,000 threshold)
      for i <- 1..5 do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :deposit,
           [
             {:atom, :acc1},
             {:number, 9900},
             {:atom, String.to_atom("day_#{i}")}
           ]}
        )
      end

      deposits =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :deposit, [{:atom, :acc1}, {:var, "A"}, {:var, "D"}]}
        )

      under_threshold =
        Enum.filter(deposits, fn sol ->
          case sol["A"] do
            {:number, a} when a >= 9500 and a < 10_000 -> true
            _ -> false
          end
        end)

      total =
        Enum.reduce(under_threshold, 0, fn sol, acc ->
          {:number, a} = sol["A"]
          acc + a
        end)

      assert length(under_threshold) == 5
      assert total >= 49_000, "Structuring detected: #{total} in sub-threshold deposits"
    end

    test "identifies split cash deposits", %{kb: kb} do
      # Same day, multiple locations
      deposits = [
        {:acc1, 4500, :branch_a, :day1},
        {:acc1, 4800, :branch_b, :day1},
        {:acc1, 3200, :atm_1, :day1},
        {:acc1, 2500, :atm_2, :day1}
      ]

      for {acc, amount, location, day} <- deposits do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :cash_deposit,
           [
             {:atom, acc},
             {:number, amount},
             {:atom, location},
             {:atom, day}
           ]}
        )
      end

      # Count deposits on same day
      day1_deposits =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :cash_deposit, [{:atom, :acc1}, {:var, "A"}, {:var, "L"}, {:atom, :day1}]}
        )

      assert day1_deposits == 4, "Multiple same-day deposits from different locations"
    end

    test "detects multiple bank relationships", %{kb: kb} do
      # Same person, accounts at multiple banks
      banks = [:bank_a, :bank_b, :bank_c, :bank_d, :bank_e]

      for bank <- banks do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :account_at,
           [
             {:atom, :person_1},
             {:atom, bank}
           ]}
        )
      end

      bank_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :account_at, [{:atom, :person_1}, {:var, "B"}]}
        )

      assert bank_count == 5, "Multiple bank relationships: #{bank_count} banks"
    end

    test "identifies coordinated deposits", %{kb: kb} do
      # Multiple people depositing to same account
      depositors = [:person_a, :person_b, :person_c, :person_d]

      for person <- depositors do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :deposits_to,
           [
             {:atom, person},
             {:atom, :target_account},
             {:number, 9500}
           ]}
        )
      end

      depositor_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :deposits_to, [{:var, "P"}, {:atom, :target_account}, {:var, "A"}]}
        )

      assert depositor_count == 4, "Coordinated deposits from #{depositor_count} people"
    end

    test "detects currency exchange structuring", %{kb: kb} do
      # Multiple currency exchanges under reporting threshold
      exchanges = [
        {:person_1, :usd, :eur, 4500},
        {:person_1, :usd, :eur, 4800},
        {:person_1, :usd, :eur, 4200},
        {:person_1, :usd, :eur, 4900}
      ]

      for {person, from_curr, to_curr, amount} <- exchanges do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :exchange,
           [
             {:atom, person},
             {:atom, from_curr},
             {:atom, to_curr},
             {:number, amount}
           ]}
        )
      end

      total_exchanged =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :exchange, [{:atom, :person_1}, {:atom, :usd}, {:atom, :eur}, {:var, "A"}]}
        )
        |> Enum.reduce(0, fn sol, acc ->
          {:number, a} = sol["A"]
          acc + a
        end)

      assert total_exchanged >= 18_000, "Currency exchange structuring: #{total_exchanged}"
    end

    test "identifies smurf network", %{kb: kb} do
      # Network of people making coordinated deposits
      smurfs = [:smurf_a, :smurf_b, :smurf_c, :smurf_d, :smurf_e]

      for smurf <- smurfs do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :smurf_deposit,
           [
             {:atom, smurf},
             {:atom, :master_account},
             {:number, 9500},
             {:atom, :same_day}
           ]}
        )
      end

      smurf_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :smurf_deposit,
           [{:var, "S"}, {:atom, :master_account}, {:var, "A"}, {:atom, :same_day}]}
        )

      assert smurf_count == 5, "Smurf network identified: #{smurf_count} smurfs"
    end

    test "detects purchase structuring", %{kb: kb} do
      # Multiple purchases of monetary instruments under threshold
      purchases = [
        {:person_1, :money_order, 2900},
        {:person_1, :money_order, 2950},
        {:person_1, :cashiers_check, 2800},
        {:person_1, :travelers_check, 2700}
      ]

      for {person, instrument, amount} <- purchases do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :instrument_purchase,
           [
             {:atom, person},
             {:atom, instrument},
             {:number, amount}
           ]}
        )
      end

      total =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :instrument_purchase, [{:atom, :person_1}, {:var, "I"}, {:var, "A"}]}
        )
        |> Enum.reduce(0, fn sol, acc ->
          {:number, a} = sol["A"]
          acc + a
        end)

      assert total >= 10_000, "Purchase structuring: #{total} total"
    end

    test "identifies geographic structuring", %{kb: kb} do
      # Deposits at branches in different cities
      cities = [:prague, :brno, :ostrava, :plzen, :liberec]

      for city <- cities do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :deposit_city,
           [
             {:atom, :person_1},
             {:atom, city},
             {:number, 9000}
           ]}
        )
      end

      city_count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :deposit_city, [{:atom, :person_1}, {:var, "C"}, {:var, "A"}]}
        )

      assert city_count == 5, "Geographic structuring across #{city_count} cities"
    end

    test "detects temporal structuring", %{kb: kb} do
      # Deposits spread across time to avoid detection
      for day <- 1..10 do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :daily_deposit,
           [
             {:atom, :acc1},
             {:number, 950},
             {:number, day}
           ]}
        )
      end

      deposits =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :daily_deposit, [{:atom, :acc1}, {:var, "A"}, {:var, "D"}]}
        )

      total =
        Enum.reduce(deposits, 0, fn sol, acc ->
          {:number, a} = sol["A"]
          acc + a
        end)

      assert total >= 9000, "Temporal structuring: #{total} over #{length(deposits)} days"
    end

    test "calculates structuring risk score", %{kb: kb} do
      # Multiple risk factors
      PrismaticLogicProlog.assert(
        kb,
        {:compound, :risk_factor, [{:atom, :acc1}, {:atom, :multiple_deposits}, {:number, 3}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :risk_factor, [{:atom, :acc1}, {:atom, :near_threshold}, {:number, 4}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :risk_factor, [{:atom, :acc1}, {:atom, :multiple_locations}, {:number, 2}]}
      )

      PrismaticLogicProlog.assert(
        kb,
        {:compound, :risk_factor, [{:atom, :acc1}, {:atom, :cash_intensive}, {:number, 3}]}
      )

      factors =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :risk_factor, [{:atom, :acc1}, {:var, "F"}, {:var, "S"}]}
        )

      total_score =
        Enum.reduce(factors, 0, fn sol, acc ->
          {:number, s} = sol["S"]
          acc + s
        end)

      assert total_score >= 10, "High structuring risk score: #{total_score}"
    end
  end
end
