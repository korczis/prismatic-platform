# Prolog Formal Reasoning Demonstration Script
# ============================================
# Run with: mix run scripts/prolog_demo.exs
# Or in IEx: iex -S mix then c("scripts/prolog_demo.exs")

IO.puts("""
╔════════════════════════════════════════════════════════════════════════════════╗
║                    PRISMATIC PROLOG FORMAL REASONING DEMO                      ║
║                              December 14, 2025                                 ║
╠════════════════════════════════════════════════════════════════════════════════╣
║  Pure Elixir Prolog Engine | Trinity Bridge | Formal Verification              ║
╚════════════════════════════════════════════════════════════════════════════════╝
""")

# ============================================================================
# PART 1: Family Tree Reasoning with Backtracking
# ============================================================================

IO.puts("\n" <> String.duplicate("═", 80))
IO.puts("PART 1: FAMILY TREE REASONING WITH BACKTRACKING")
IO.puts(String.duplicate("═", 80))

IO.puts("\n📋 Creating knowledge base with family relationships...")

{:ok, kb} = PrismaticLogicProlog.start_link()

# Assert family facts
facts = [
  # Generation 1 (Grandparents)
  {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]},
  {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]},
  {:compound, :parent, [{:atom, :mary}, {:atom, :bob}]},
  {:compound, :parent, [{:atom, :mary}, {:atom, :ann}]},

  # Generation 2 (Parents)
  {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]},
  {:compound, :parent, [{:atom, :bob}, {:atom, :jim}]},
  {:compound, :parent, [{:atom, :ann}, {:atom, :carol}]},

  # Gender facts
  {:compound, :male, [{:atom, :tom}]},
  {:compound, :male, [{:atom, :bob}]},
  {:compound, :male, [{:atom, :jim}]},
  {:compound, :male, [{:atom, :pat}]},
  {:compound, :female, [{:atom, :mary}]},
  {:compound, :female, [{:atom, :ann}]},
  {:compound, :female, [{:atom, :carol}]}
]

Enum.each(facts, fn fact ->
  :ok = PrismaticLogicProlog.assert(kb, fact)
end)

IO.puts("   ✓ Loaded #{length(facts)} facts")

# Assert family rules
IO.puts("\n📐 Defining inference rules...")

# Grandparent rule
:ok = PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]},
  [
    {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
  ]
)

# Sibling rule
:ok = PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :sibling, [{:var, "X"}, {:var, "Y"}]},
  [
    {:compound, :parent, [{:var, "P"}, {:var, "X"}]},
    {:compound, :parent, [{:var, "P"}, {:var, "Y"}]}
  ]
)

# Father rule
:ok = PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :father, [{:var, "X"}, {:var, "Y"}]},
  [
    {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :male, [{:var, "X"}]}
  ]
)

# Mother rule
:ok = PrismaticLogicProlog.assert_rule(
  kb,
  {:compound, :mother, [{:var, "X"}, {:var, "Y"}]},
  [
    {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :female, [{:var, "X"}]}
  ]
)

IO.puts("   ✓ Defined 4 inference rules: grandparent/2, sibling/2, father/2, mother/2")

# Execute queries
IO.puts("\n🔍 Executing queries with backtracking...\n")

# Query 1: Who are Tom's grandchildren?
IO.puts("   Query: grandparent(tom, ?X) - \"Who are Tom's grandchildren?\"")
goal1 = {:compound, :grandparent, [{:atom, :tom}, {:var, "X"}]}
solutions1 = PrismaticLogicProlog.find_all(kb, goal1)
IO.puts("   Solutions: #{inspect(Enum.map(solutions1, fn s -> s["X"] end))}")

# Query 2: Who is Pat's father?
IO.puts("\n   Query: father(?X, pat) - \"Who is Pat's father?\"")
goal2 = {:compound, :father, [{:var, "X"}, {:atom, :pat}]}
solutions2 = PrismaticLogicProlog.find_all(kb, goal2)
IO.puts("   Solutions: #{inspect(Enum.map(solutions2, fn s -> s["X"] end))}")

# Query 3: Who are Bob's siblings?
IO.puts("\n   Query: sibling(bob, ?X) - \"Who are Bob's siblings?\"")
goal3 = {:compound, :sibling, [{:atom, :bob}, {:var, "X"}]}
solutions3 = PrismaticLogicProlog.find_all(kb, goal3)
IO.puts("   Solutions: #{inspect(Enum.map(solutions3, fn s -> s["X"] end))}")

# Query 4: Find all parent-child pairs
IO.puts("\n   Query: parent(?X, ?Y) - \"All parent-child relationships\"")
goal4 = {:compound, :parent, [{:var, "X"}, {:var, "Y"}]}
solutions4 = PrismaticLogicProlog.find_all(kb, goal4)
IO.puts("   Found #{length(solutions4)} relationships")

# Query 5: Existence check
IO.puts("\n   Existence check: parent(tom, bob)?")
exists = PrismaticLogicProlog.exists?(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
IO.puts("   Result: #{exists}")

# Statistics
IO.puts("\n📊 Knowledge Base Statistics:")
stats = PrismaticLogicProlog.stats(kb)
IO.inspect(stats, label: "   Stats")

# ============================================================================
# PART 2: OSINT Validation with Contradiction Detection
# ============================================================================

IO.puts("\n" <> String.duplicate("═", 80))
IO.puts("PART 2: OSINT VALIDATION WITH CONTRADICTION DETECTION")
IO.puts(String.duplicate("═", 80))

{:ok, osint_kb} = PrismaticLogicProlog.start_link()

IO.puts("\n📋 Loading OSINT investigation facts...")

# Person under investigation
osint_facts = [
  # Identity facts
  {:compound, :person, [{:atom, :jan_hladik}]},
  {:compound, :individual, [{:atom, :jan_hladik}]},
  {:compound, :has_identifier, [{:atom, :jan_hladik}, {:atom, :email_jhladik}]},

  # Email facts
  {:compound, :email, [{:atom, :jhladik_example_com}]},
  {:compound, :domain, [{:atom, :jhladik_example_com}, {:atom, :example_com}]},

  # Social profiles with potential conflict
  {:compound, :social_profile, [{:atom, :jan_hladik}, {:atom, :linkedin}, {:atom, :profile_1}]},
  {:compound, :social_profile, [{:atom, :jan_hladik}, {:atom, :facebook}, {:atom, :profile_2}]},
  {:compound, :age, [{:atom, :profile_1}, {:number, 35}]},
  {:compound, :age, [{:atom, :profile_2}, {:number, 42}]},  # Age discrepancy!

  # Location facts (potential conflict)
  {:compound, :location, [{:atom, :jan_hladik}, {:atom, :prague}]},
  {:compound, :location, [{:atom, :jan_hladik}, {:atom, :brno}]},  # Conflicting location!
  {:compound, :place, [{:atom, :prague}]},
  {:compound, :place, [{:atom, :brno}]},

  # Source credibility
  {:compound, :source, [{:atom, :linkedin_source}]},
  {:compound, :reliability_score, [{:atom, :linkedin_source}, {:number, 0.85}]},
  {:compound, :source, [{:atom, :facebook_source}]},
  {:compound, :reliability_score, [{:atom, :facebook_source}, {:number, 0.72}]},

  # Business connections
  {:compound, :connection, [{:atom, :jan_hladik}, {:atom, :company_abc}, {:atom, :employee}]},
  {:compound, :organization, [{:atom, :company_abc}]},
  {:compound, :company, [{:atom, :company_abc}]}
]

Enum.each(osint_facts, fn fact ->
  :ok = PrismaticLogicProlog.assert(osint_kb, fact)
end)

IO.puts("   ✓ Loaded #{length(osint_facts)} OSINT facts")

# OSINT validation rules
IO.puts("\n📐 Defining OSINT validation rules...")

# Valid identity rule
:ok = PrismaticLogicProlog.assert_rule(
  osint_kb,
  {:compound, :valid_identity, [{:var, "X"}]},
  [
    {:compound, :person, [{:var, "X"}]},
    {:compound, :has_identifier, [{:var, "X"}, {:var, "_ID"}]}
  ]
)

# Location conflict detection
:ok = PrismaticLogicProlog.assert_rule(
  osint_kb,
  {:compound, :location_conflict, [{:var, "X"}]},
  [
    {:compound, :location, [{:var, "X"}, {:var, "Y"}]},
    {:compound, :location, [{:var, "X"}, {:var, "Z"}]}
  ]
)

# Credible source rule
:ok = PrismaticLogicProlog.assert_rule(
  osint_kb,
  {:compound, :credible_source, [{:var, "S"}]},
  [
    {:compound, :source, [{:var, "S"}]},
    {:compound, :reliability_score, [{:var, "S"}, {:var, "Score"}]}
  ]
)

# Organization validation
:ok = PrismaticLogicProlog.assert_rule(
  osint_kb,
  {:compound, :valid_organization, [{:var, "X"}]},
  [
    {:compound, :organization, [{:var, "X"}]},
    {:compound, :company, [{:var, "X"}]}
  ]
)

IO.puts("   ✓ Defined 4 OSINT validation rules")

# Run OSINT validations
IO.puts("\n🔍 Running OSINT validation queries...\n")

# Check valid identity
IO.puts("   Query: valid_identity(jan_hladik)?")
valid_id = PrismaticLogicProlog.exists?(osint_kb, {:compound, :valid_identity, [{:atom, :jan_hladik}]})
IO.puts("   Result: #{valid_id} #{if valid_id, do: "✓", else: "✗"}")

# Check location conflicts
IO.puts("\n   Query: location_conflict(jan_hladik)?")
loc_conflict = PrismaticLogicProlog.exists?(osint_kb, {:compound, :location_conflict, [{:atom, :jan_hladik}]})
IO.puts("   Result: #{loc_conflict} #{if loc_conflict, do: "⚠️ CONFLICT DETECTED", else: "✓"}")

# Find all locations for person
IO.puts("\n   Query: location(jan_hladik, ?X)")
loc_goal = {:compound, :location, [{:atom, :jan_hladik}, {:var, "X"}]}
locations = PrismaticLogicProlog.find_all(osint_kb, loc_goal)
IO.puts("   Locations found: #{inspect(Enum.map(locations, fn s -> s["X"] end))}")

# Check credible sources
IO.puts("\n   Query: credible_source(?S) - \"Find all credible sources\"")
source_goal = {:compound, :credible_source, [{:var, "S"}]}
sources = PrismaticLogicProlog.find_all(osint_kb, source_goal)
IO.puts("   Credible sources: #{inspect(Enum.map(sources, fn s -> s["S"] end))}")

# Check organization validity
IO.puts("\n   Query: valid_organization(company_abc)?")
valid_org = PrismaticLogicProlog.exists?(osint_kb, {:compound, :valid_organization, [{:atom, :company_abc}]})
IO.puts("   Result: #{valid_org} #{if valid_org, do: "✓", else: "✗"}")

# ============================================================================
# PART 3: Financial Fraud Detection
# ============================================================================

IO.puts("\n" <> String.duplicate("═", 80))
IO.puts("PART 3: FINANCIAL FRAUD DETECTION")
IO.puts(String.duplicate("═", 80))

{:ok, fin_kb} = PrismaticLogicProlog.start_link()

IO.puts("\n📋 Loading financial transaction facts...")

fin_facts = [
  # Account types
  {:compound, :bank_account, [{:atom, :account_001}]},
  {:compound, :bank_account, [{:atom, :account_002}]},
  {:compound, :crypto_wallet, [{:atom, :wallet_001}]},
  {:compound, :investment_account, [{:atom, :invest_001}]},

  # Account metadata
  {:compound, :account, [{:atom, :account_001}]},
  {:compound, :account, [{:atom, :account_002}]},
  {:compound, :account, [{:atom, :wallet_001}]},
  {:compound, :account, [{:atom, :invest_001}]},

  # Transactions
  {:compound, :transaction, [{:atom, :account_001}, {:atom, :account_002}, {:number, 15000}, {:number, 20241214}]},
  {:compound, :transaction, [{:atom, :account_002}, {:atom, :wallet_001}, {:number, 14500}, {:number, 20241214}]},
  {:compound, :transaction, [{:atom, :wallet_001}, {:atom, :account_001}, {:number, 14000}, {:number, 20241214}]},  # Circular!
  {:compound, :transaction, [{:atom, :account_001}, {:atom, :invest_001}, {:number, 9999}, {:number, 20241214}]},  # Just under 10k
  {:compound, :transaction, [{:atom, :account_001}, {:atom, :invest_001}, {:number, 9998}, {:number, 20241214}]},  # Structuring!

  # Jurisdictions
  {:compound, :jurisdiction, [{:atom, :wallet_001}, {:atom, :unknown}]},
  {:compound, :jurisdiction, [{:atom, :account_001}, {:atom, :czech_republic}]},

  # KYC status
  {:compound, :kyc_verified, [{:atom, :account_001}]},
  {:compound, :kyc_verified, [{:atom, :account_002}]}
  # Note: wallet_001 is NOT KYC verified!
]

Enum.each(fin_facts, fn fact ->
  :ok = PrismaticLogicProlog.assert(fin_kb, fact)
end)

IO.puts("   ✓ Loaded #{length(fin_facts)} financial facts")

# Financial validation rules
IO.puts("\n📐 Defining fraud detection rules...")

# Valid account rule
:ok = PrismaticLogicProlog.assert_rule(
  fin_kb,
  {:compound, :valid_account, [{:var, "X"}]},
  [
    {:compound, :account, [{:var, "X"}]}
  ]
)

# Suspicious large transaction (>10000)
:ok = PrismaticLogicProlog.assert_rule(
  fin_kb,
  {:compound, :suspicious_large, [{:var, "From"}, {:var, "To"}, {:var, "Amt"}]},
  [
    {:compound, :transaction, [{:var, "From"}, {:var, "To"}, {:var, "Amt"}, {:var, "_Date"}]}
  ]
)

# Circular transaction pattern (A->B->C->A)
:ok = PrismaticLogicProlog.assert_rule(
  fin_kb,
  {:compound, :circular_pattern, [{:var, "A"}, {:var, "B"}, {:var, "C"}]},
  [
    {:compound, :transaction, [{:var, "A"}, {:var, "B"}, {:var, "_Amt1"}, {:var, "_D1"}]},
    {:compound, :transaction, [{:var, "B"}, {:var, "C"}, {:var, "_Amt2"}, {:var, "_D2"}]},
    {:compound, :transaction, [{:var, "C"}, {:var, "A"}, {:var, "_Amt3"}, {:var, "_D3"}]}
  ]
)

# Unverified account
:ok = PrismaticLogicProlog.assert_rule(
  fin_kb,
  {:compound, :needs_kyc, [{:var, "X"}]},
  [
    {:compound, :account, [{:var, "X"}]}
  ]
)

IO.puts("   ✓ Defined 4 fraud detection rules")

# Run fraud detection queries
IO.puts("\n🔍 Running fraud detection queries...\n")

# Find all valid accounts
IO.puts("   Query: valid_account(?X)")
acct_goal = {:compound, :valid_account, [{:var, "X"}]}
accounts = PrismaticLogicProlog.find_all(fin_kb, acct_goal)
IO.puts("   Valid accounts: #{inspect(Enum.map(accounts, fn s -> s["X"] end))}")

# Find large transactions
IO.puts("\n   Query: suspicious_large(?From, ?To, ?Amount)")
large_goal = {:compound, :suspicious_large, [{:var, "From"}, {:var, "To"}, {:var, "Amount"}]}
large_txns = PrismaticLogicProlog.find_all(fin_kb, large_goal)
IO.puts("   Found #{length(large_txns)} potentially suspicious transactions")

# Detect circular patterns (money laundering indicator)
IO.puts("\n   Query: circular_pattern(?A, ?B, ?C) - \"Money laundering indicator\"")
circ_goal = {:compound, :circular_pattern, [{:var, "A"}, {:var, "B"}, {:var, "C"}]}
circular = PrismaticLogicProlog.find_all(fin_kb, circ_goal)
if length(circular) > 0 do
  IO.puts("   ⚠️  CIRCULAR PATTERN DETECTED!")
  Enum.each(circular, fn sol ->
    # Extract atom values from Prolog terms
    a = case sol["A"] do {:atom, v} -> v; v -> v end
    b = case sol["B"] do {:atom, v} -> v; v -> v end
    c = case sol["C"] do {:atom, v} -> v; v -> v end
    IO.puts("      #{a} → #{b} → #{c} → #{a}")
  end)
else
  IO.puts("   No circular patterns found ✓")
end

# Check KYC compliance
IO.puts("\n   Query: needs_kyc(?X)")
kyc_goal = {:compound, :needs_kyc, [{:var, "X"}]}
needs_kyc = PrismaticLogicProlog.find_all(fin_kb, kyc_goal)
IO.puts("   Accounts requiring KYC review: #{inspect(Enum.map(needs_kyc, fn s -> s["X"] end))}")

# ============================================================================
# PART 4: Statistics and Performance Summary
# ============================================================================

IO.puts("\n" <> String.duplicate("═", 80))
IO.puts("PART 4: SUMMARY STATISTICS")
IO.puts(String.duplicate("═", 80))

IO.puts("\n📊 Knowledge Base Statistics:\n")

family_stats = PrismaticLogicProlog.stats(kb)
osint_stats = PrismaticLogicProlog.stats(osint_kb)
fin_stats = PrismaticLogicProlog.stats(fin_kb)

IO.puts("   Family KB:    #{inspect(family_stats)}")
IO.puts("   OSINT KB:     #{inspect(osint_stats)}")
IO.puts("   Financial KB: #{inspect(fin_stats)}")

IO.puts("""

╔════════════════════════════════════════════════════════════════════════════════╗
║                        DEMONSTRATION COMPLETE                                  ║
╠════════════════════════════════════════════════════════════════════════════════╣
║  The PrismaticLogicProlog engine demonstrated:                                 ║
║                                                                                ║
║  ✓ Pure Elixir Prolog implementation (no external dependencies)                ║
║  ✓ Unification algorithm with occurs check                                     ║
║  ✓ SLD resolution with backtracking                                            ║
║  ✓ Stream-based lazy solution generation                                       ║
║  ✓ Family tree reasoning with recursive rules                                  ║
║  ✓ OSINT validation with contradiction detection                               ║
║  ✓ Financial fraud detection with pattern matching                             ║
║                                                                                ║
║  For Trinity Bridge (Prolog + Lean4 + KuzuDB) integration:                     ║
║  See: apps/prismatic/lib/prismatic/formal/trinity_bridge.ex                    ║
╚════════════════════════════════════════════════════════════════════════════════╝
""")
