# Prismatic Audit Comprehensive Benchmark Suite
#
# 3NL (Three-Nested-Loops) Approach:
# - L1 (Logic): Logical validation of audit trail correctness and consistency
# - L2 (Neural): Pattern recognition for version history optimization
# - L3 (Linguistic): Human-readable compliance reporting
#
# Run with: mix run apps/prismatic_audit/bench/audit_bench.exs

# =============================================================================
# Helper Modules for Self-Contained Benchmarks
# =============================================================================

defmodule AuditBench.Helpers do
  @moduledoc """
  Helper functions for audit benchmarks.
  """

  @events ~w(insert update delete restore)
  @origins ~w(api admin_panel migration sync import export)
  @item_types ["User", "Organization", "Project", "Document", "Setting", "Profile"]

  @doc "Generate random UUID"
  def random_uuid do
    Ecto.UUID.generate()
  end

  @doc "Generate random version record"
  def random_version do
    %{
      id: random_uuid(),
      event: Enum.random(@events),
      item_type: Enum.random(@item_types),
      item_id: random_uuid(),
      item_changes: random_changes(),
      originator_id: random_uuid(),
      origin: Enum.random(@origins),
      meta: random_meta(),
      inserted_at: random_past_datetime()
    }
  end

  @doc "Generate random changes map"
  def random_changes do
    fields = ["name", "email", "status", "description", "settings", "metadata", "updated_at"]
    changed_fields = Enum.take_random(fields, :rand.uniform(4))

    Enum.map(changed_fields, fn field ->
      {field, random_value_for_field(field)}
    end)
    |> Map.new()
  end

  @doc "Generate random metadata"
  def random_meta do
    %{
      "ip_address" => "#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}",
      "user_agent" => "Mozilla/5.0 (benchmark)",
      "request_id" => random_uuid(),
      "session_id" => random_uuid()
    }
  end

  @doc "Generate random past datetime"
  def random_past_datetime do
    seconds_ago = :rand.uniform(86_400 * 30)  # Up to 30 days ago
    DateTime.add(DateTime.utc_now(), -seconds_ago, :second) |> DateTime.truncate(:second)
  end

  @doc "Generate random model"
  def random_model do
    %{
      __struct__: Module.concat([Enum.random(@item_types)]),
      id: random_uuid(),
      name: "Model #{:rand.uniform(1000)}",
      email: "user#{:rand.uniform(1000)}@example.com",
      status: Enum.random([:active, :inactive, :pending]),
      inserted_at: random_past_datetime(),
      updated_at: DateTime.utc_now()
    }
  end

  @doc "Generate random changeset-like structure"
  def random_changeset do
    model = random_model()
    changes = random_changes()

    %{
      data: model,
      changes: changes,
      valid?: true,
      errors: []
    }
  end

  defp random_value_for_field("email"), do: "user#{:rand.uniform(1000)}@example.com"
  defp random_value_for_field("name"), do: "User #{:rand.uniform(1000)}"
  defp random_value_for_field("status"), do: Enum.random(["active", "inactive", "pending"])
  defp random_value_for_field("description"), do: String.duplicate("Description text. ", :rand.uniform(10))
  defp random_value_for_field("settings"), do: %{"key" => "value_#{:rand.uniform(100)}"}
  defp random_value_for_field("metadata"), do: %{"field" => :rand.uniform(100)}
  defp random_value_for_field("updated_at"), do: DateTime.utc_now() |> DateTime.to_iso8601()
  defp random_value_for_field(_), do: "value_#{:rand.uniform(1000)}"
end

defmodule AuditBench.MockVersionStore do
  @moduledoc """
  Mock version store for benchmark isolation.
  """

  use GenServer

  defstruct [:versions, :version_count, :versions_by_item, :versions_by_originator]

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(_opts) do
    {:ok, %__MODULE__{
      versions: %{},
      version_count: 0,
      versions_by_item: %{},
      versions_by_originator: %{}
    }}
  end

  def insert_version(version) do
    GenServer.call(__MODULE__, {:insert_version, version}, 5_000)
  end

  def get_version(id) do
    GenServer.call(__MODULE__, {:get_version, id}, 5_000)
  end

  def get_versions_for_item(item_type, item_id) do
    GenServer.call(__MODULE__, {:get_versions_for_item, item_type, item_id}, 5_000)
  end

  def get_versions_by_originator(originator_id, opts \\ []) do
    GenServer.call(__MODULE__, {:get_versions_by_originator, originator_id, opts}, 5_000)
  end

  def query_versions(opts) do
    GenServer.call(__MODULE__, {:query_versions, opts}, 5_000)
  end

  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  def reset do
    GenServer.call(__MODULE__, :reset, 5_000)
  end

  def handle_call({:insert_version, version}, _from, state) do
    version = Map.put_new(version, :id, Ecto.UUID.generate())
    version = Map.put_new(version, :inserted_at, DateTime.utc_now())

    # Update indices
    item_key = {version.item_type, version.item_id}
    versions_by_item = Map.update(
      state.versions_by_item,
      item_key,
      [version],
      &[version | &1]
    )

    versions_by_originator = if version[:originator_id] do
      Map.update(
        state.versions_by_originator,
        version.originator_id,
        [version],
        &[version | &1]
      )
    else
      state.versions_by_originator
    end

    updated_state = %{state |
      versions: Map.put(state.versions, version.id, version),
      version_count: state.version_count + 1,
      versions_by_item: versions_by_item,
      versions_by_originator: versions_by_originator
    }

    {:reply, {:ok, version}, updated_state}
  end

  def handle_call({:get_version, id}, _from, state) do
    {:reply, Map.get(state.versions, id), state}
  end

  def handle_call({:get_versions_for_item, item_type, item_id}, _from, state) do
    item_key = {item_type, item_id}
    versions = Map.get(state.versions_by_item, item_key, [])
    sorted = Enum.sort_by(versions, & &1.inserted_at, {:desc, DateTime})
    {:reply, sorted, state}
  end

  def handle_call({:get_versions_by_originator, originator_id, opts}, _from, state) do
    versions = Map.get(state.versions_by_originator, originator_id, [])
    limit = Keyword.get(opts, :limit, 100)
    result = versions |> Enum.sort_by(& &1.inserted_at, {:desc, DateTime}) |> Enum.take(limit)
    {:reply, result, state}
  end

  def handle_call({:query_versions, opts}, _from, state) do
    versions = Map.values(state.versions)

    # Apply filters
    filtered = Enum.filter(versions, fn v ->
      match_event?(v, opts) and
      match_originator?(v, opts) and
      match_origin?(v, opts) and
      match_time_range?(v, opts)
    end)

    # Sort and limit
    limit = Keyword.get(opts, :limit, 100)
    result = filtered
             |> Enum.sort_by(& &1.inserted_at, {:desc, DateTime})
             |> Enum.take(limit)

    {:reply, result, state}
  end

  def handle_call(:get_stats, _from, state) do
    stats = %{
      total_versions: state.version_count,
      unique_items: map_size(state.versions_by_item),
      unique_originators: map_size(state.versions_by_originator)
    }
    {:reply, stats, state}
  end

  def handle_call(:reset, _from, _state) do
    {:reply, :ok, %__MODULE__{
      versions: %{},
      version_count: 0,
      versions_by_item: %{},
      versions_by_originator: %{}
    }}
  end

  defp match_event?(v, opts) do
    case Keyword.get(opts, :event) do
      nil -> true
      event -> v.event == to_string(event)
    end
  end

  defp match_originator?(v, opts) do
    case Keyword.get(opts, :originator_id) do
      nil -> true
      id -> v[:originator_id] == id
    end
  end

  defp match_origin?(v, opts) do
    case Keyword.get(opts, :origin) do
      nil -> true
      origin -> v[:origin] == origin
    end
  end

  defp match_time_range?(v, opts) do
    since = Keyword.get(opts, :since)
    until_time = Keyword.get(opts, :until)

    since_ok = is_nil(since) or DateTime.compare(v.inserted_at, since) in [:gt, :eq]
    until_ok = is_nil(until_time) or DateTime.compare(v.inserted_at, until_time) in [:lt, :eq]

    since_ok and until_ok
  end
end

defmodule AuditBench.VersionBuilder do
  @moduledoc """
  Version building utilities for benchmarking.
  """

  @doc "Build version from changeset"
  def build_from_changeset(changeset, event, opts \\ []) do
    model = changeset.data
    schema = model.__struct__

    %{
      event: event,
      item_type: to_string(schema),
      item_id: get_id(model),
      item_changes: get_changes(changeset, event),
      originator_id: get_originator_id(opts),
      origin: Keyword.get(opts, :origin),
      meta: Keyword.get(opts, :meta, %{})
    }
  end

  @doc "Build version for delete"
  def build_delete(model, opts \\ []) do
    schema = model.__struct__

    %{
      event: "delete",
      item_type: to_string(schema),
      item_id: get_id(model),
      item_changes: serialize_model(model),
      originator_id: get_originator_id(opts),
      origin: Keyword.get(opts, :origin),
      meta: Keyword.get(opts, :meta, %{})
    }
  end

  @doc "Build version for restore"
  def build_restore(model, restored_from_version_id, opts \\ []) do
    schema = model.__struct__

    %{
      event: "restore",
      item_type: to_string(schema),
      item_id: get_id(model),
      item_changes: %{},
      originator_id: get_originator_id(opts),
      origin: Keyword.get(opts, :origin),
      meta: Map.merge(
        Keyword.get(opts, :meta, %{}),
        %{"restored_from_version_id" => restored_from_version_id}
      )
    }
  end

  defp get_id(model) do
    case Map.get(model, :id) do
      nil -> nil
      id when is_binary(id) -> id
      id -> to_string(id)
    end
  end

  defp get_originator_id(opts) do
    case Keyword.get(opts, :originator) do
      nil -> nil
      %{id: id} when is_binary(id) -> id
      %{id: id} -> to_string(id)
      id when is_binary(id) -> id
      _ -> nil
    end
  end

  defp get_changes(changeset, "insert") do
    changeset.changes
    |> Enum.reject(fn {_, v} -> is_nil(v) end)
    |> Enum.into(%{})
    |> stringify_keys()
  end

  defp get_changes(changeset, _event) do
    stringify_keys(changeset.changes)
  end

  defp serialize_model(model) do
    model
    |> Map.from_struct()
    |> Map.drop([:__meta__, :__struct__])
    |> Enum.reject(fn {_, v} -> is_nil(v) end)
    |> Enum.into(%{})
    |> stringify_keys()
  end

  defp stringify_keys(map) do
    map
    |> Enum.map(fn {k, v} -> {to_string(k), v} end)
    |> Enum.into(%{})
  end
end

defmodule AuditBench.DiffCalculator do
  @moduledoc """
  Diff calculation utilities for benchmarking.
  """

  @doc "Calculate diff between two versions"
  def diff(v1, v2) do
    changes1 = v1[:item_changes] || %{}
    changes2 = v2[:item_changes] || %{}

    all_keys = MapSet.union(
      MapSet.new(Map.keys(changes1)),
      MapSet.new(Map.keys(changes2))
    )

    Enum.reduce(all_keys, %{}, fn key, acc ->
      val1 = Map.get(changes1, key)
      val2 = Map.get(changes2, key)

      if val1 != val2 do
        Map.put(acc, key, {val1, val2})
      else
        acc
      end
    end)
  end

  @doc "Calculate diff for a list of versions (sequential changes)"
  def diff_sequence(versions) when length(versions) < 2 do
    []
  end

  def diff_sequence(versions) do
    versions
    |> Enum.sort_by(& &1.inserted_at, DateTime)
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [v1, v2] ->
      %{
        from_version: v1.id,
        to_version: v2.id,
        changes: diff(v1, v2),
        timestamp: v2.inserted_at
      }
    end)
  end

  @doc "Generate human-readable change description"
  def describe_changes(changes) when map_size(changes) == 0 do
    "No changes"
  end

  def describe_changes(changes) do
    changes
    |> Enum.map(fn {field, {old_val, new_val}} ->
      "#{field}: #{inspect(old_val)} -> #{inspect(new_val)}"
    end)
    |> Enum.join(", ")
  end
end

defmodule AuditBench.ComplianceChecker do
  @moduledoc """
  Compliance checking utilities for benchmarking.
  """

  @doc "Check if audit trail is complete for a record"
  def check_trail_completeness(versions) do
    if Enum.empty?(versions) do
      {:error, :no_versions}
    else
      sorted = Enum.sort_by(versions, & &1.inserted_at, DateTime)
      first = hd(sorted)

      if first.event == "insert" do
        {:ok, :complete}
      else
        {:warning, :missing_insert}
      end
    end
  end

  @doc "Check for gaps in audit trail"
  def check_for_gaps(versions) do
    if length(versions) < 2 do
      {:ok, :no_gaps}
    else
      sorted = Enum.sort_by(versions, & &1.inserted_at, DateTime)

      gaps = sorted
             |> Enum.chunk_every(2, 1, :discard)
             |> Enum.filter(fn [v1, v2] ->
               # Check if there's a gap > 24 hours between versions
               DateTime.diff(v2.inserted_at, v1.inserted_at, :hour) > 24
             end)

      if Enum.empty?(gaps) do
        {:ok, :no_gaps}
      else
        {:warning, :gaps_detected, length(gaps)}
      end
    end
  end

  @doc "Verify originator tracking compliance"
  def check_originator_compliance(versions) do
    missing_originator = Enum.filter(versions, fn v ->
      is_nil(v[:originator_id])
    end)

    if Enum.empty?(missing_originator) do
      {:ok, :compliant}
    else
      {:warning, :missing_originators, length(missing_originator)}
    end
  end

  @doc "Generate compliance report"
  def generate_compliance_report(versions) do
    completeness = check_trail_completeness(versions)
    gaps = check_for_gaps(versions)
    originator = check_originator_compliance(versions)

    events_by_type = Enum.group_by(versions, & &1.event)
                     |> Enum.map(fn {k, v} -> {k, length(v)} end)
                     |> Map.new()

    %{
      total_versions: length(versions),
      completeness: completeness,
      gaps: gaps,
      originator_compliance: originator,
      events_by_type: events_by_type,
      date_range: if(not Enum.empty?(versions),
        do: {
          Enum.min_by(versions, & &1.inserted_at, DateTime).inserted_at,
          Enum.max_by(versions, & &1.inserted_at, DateTime).inserted_at
        },
        else: nil
      ),
      generated_at: DateTime.utc_now()
    }
  end
end

# =============================================================================
# Setup
# =============================================================================

alias AuditBench.{Helpers, MockVersionStore, VersionBuilder, DiffCalculator, ComplianceChecker}

# Start required processes
{:ok, _pid} = MockVersionStore.start_link()

# Pre-generate test data
small_version_set = Enum.map(1..10, fn _ -> Helpers.random_version() end)
medium_version_set = Enum.map(1..100, fn _ -> Helpers.random_version() end)
large_version_set = Enum.map(1..1000, fn _ -> Helpers.random_version() end)

# Pre-populate version store with some data
Enum.each(1..500, fn _ ->
  MockVersionStore.insert_version(Helpers.random_version())
end)

# Create a sequence of versions for the same item (for diff testing)
fixed_item_id = Helpers.random_uuid()
fixed_item_type = "User"
item_version_sequence = Enum.map(1..20, fn i ->
  version = Helpers.random_version()
  %{version |
    item_type: fixed_item_type,
    item_id: fixed_item_id,
    inserted_at: DateTime.add(DateTime.utc_now(), -86_400 + (i * 3600), :second)
  }
end)

# Pre-generate changesets
changesets = Enum.map(1..50, fn _ -> Helpers.random_changeset() end)
models = Enum.map(1..50, fn _ -> Helpers.random_model() end)

# =============================================================================
# Benchmark Suite 1: Event Logging Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 1: Event Logging Performance")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_audit/VersionStore.insert/single" => fn ->
      MockVersionStore.insert_version(Helpers.random_version())
    end,
    "prismatic_audit/VersionStore.insert/with_meta" => fn ->
      version = Helpers.random_version()
                |> Map.put(:meta, Helpers.random_meta())
      MockVersionStore.insert_version(version)
    end,
    "prismatic_audit/VersionStore.insert/batch_10" => fn ->
      Enum.each(1..10, fn _ ->
        MockVersionStore.insert_version(Helpers.random_version())
      end)
    end,
    "prismatic_audit/VersionStore.insert/batch_50" => fn ->
      Enum.each(1..50, fn _ ->
        MockVersionStore.insert_version(Helpers.random_version())
      end)
    end,
    "prismatic_audit/Version.create/struct" => fn ->
      Helpers.random_version()
    end,
    "prismatic_audit/Changes.create/map" => fn ->
      Helpers.random_changes()
    end,
    "prismatic_audit/Meta.create/map" => fn ->
      Helpers.random_meta()
    end,
    "prismatic_audit/UUID.generate/simple" => fn ->
      Ecto.UUID.generate()
    end,
    "prismatic_audit/DateTime.utc_now/truncated" => fn ->
      DateTime.utc_now() |> DateTime.truncate(:second)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 2: Version Building Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 2: Version Building Performance")
IO.puts(String.duplicate("=", 80))

sample_changeset = Helpers.random_changeset()
sample_model = Helpers.random_model()
sample_originator = %{id: Helpers.random_uuid()}

Benchee.run(
  %{
    "prismatic_audit/VersionBuilder.build/insert" => fn ->
      VersionBuilder.build_from_changeset(sample_changeset, "insert")
    end,
    "prismatic_audit/VersionBuilder.build/update" => fn ->
      VersionBuilder.build_from_changeset(sample_changeset, "update")
    end,
    "prismatic_audit/VersionBuilder.build/delete" => fn ->
      VersionBuilder.build_delete(sample_model)
    end,
    "prismatic_audit/VersionBuilder.build/restore" => fn ->
      VersionBuilder.build_restore(sample_model, Helpers.random_uuid())
    end,
    "prismatic_audit/VersionBuilder.build/with_originator" => fn ->
      VersionBuilder.build_from_changeset(sample_changeset, "insert", originator: sample_originator)
    end,
    "prismatic_audit/VersionBuilder.build/with_origin" => fn ->
      VersionBuilder.build_from_changeset(sample_changeset, "insert", origin: "api")
    end,
    "prismatic_audit/VersionBuilder.build/with_meta" => fn ->
      VersionBuilder.build_from_changeset(sample_changeset, "insert", meta: Helpers.random_meta())
    end,
    "prismatic_audit/VersionBuilder.build/complete" => fn ->
      VersionBuilder.build_from_changeset(
        sample_changeset,
        "update",
        originator: sample_originator,
        origin: "admin_panel",
        meta: Helpers.random_meta()
      )
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 3: Trail Generation Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 3: Trail Generation Performance")
IO.puts(String.duplicate("=", 80))

# Insert test item versions
test_item_id = Helpers.random_uuid()
test_originator_id = Helpers.random_uuid()

Enum.each(1..20, fn _ ->
  version = Helpers.random_version()
            |> Map.put(:item_id, test_item_id)
            |> Map.put(:item_type, "TestItem")
  MockVersionStore.insert_version(version)
end)

Enum.each(1..30, fn _ ->
  version = Helpers.random_version()
            |> Map.put(:originator_id, test_originator_id)
  MockVersionStore.insert_version(version)
end)

Benchee.run(
  %{
    "prismatic_audit/VersionStore.get/versions_for_item" => fn ->
      MockVersionStore.get_versions_for_item("TestItem", test_item_id)
    end,
    "prismatic_audit/VersionStore.get/versions_by_originator" => fn ->
      MockVersionStore.get_versions_by_originator(test_originator_id)
    end,
    "prismatic_audit/VersionStore.get/versions_with_limit" => fn ->
      MockVersionStore.get_versions_by_originator(test_originator_id, limit: 10)
    end,
    "prismatic_audit/VersionStore.query/by_event_type" => fn ->
      MockVersionStore.query_versions(event: :update, limit: 50)
    end,
    "prismatic_audit/VersionStore.query/by_origin" => fn ->
      MockVersionStore.query_versions(origin: "api", limit: 50)
    end,
    "prismatic_audit/VersionStore.query/by_time_range" => fn ->
      since = DateTime.add(DateTime.utc_now(), -86_400, :second)
      MockVersionStore.query_versions(since: since, limit: 50)
    end,
    "prismatic_audit/VersionStore.query/combined_filters" => fn ->
      since = DateTime.add(DateTime.utc_now(), -86_400 * 7, :second)
      MockVersionStore.query_versions(
        event: :update,
        origin: "api",
        since: since,
        limit: 100
      )
    end,
    "prismatic_audit/VersionStore.get/single_version" => fn ->
      versions = MockVersionStore.get_versions_for_item("TestItem", test_item_id)
      if not Enum.empty?(versions) do
        MockVersionStore.get_version(hd(versions).id)
      end
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 4: Diff Calculation Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 4: Diff Calculation Performance")
IO.puts(String.duplicate("=", 80))

version1 = %{
  item_changes: %{
    "name" => "Old Name",
    "email" => "old@example.com",
    "status" => "active"
  }
}

version2 = %{
  item_changes: %{
    "name" => "New Name",
    "email" => "old@example.com",
    "status" => "inactive",
    "role" => "admin"
  }
}

Benchee.run(
  %{
    "prismatic_audit/DiffCalculator.diff/two_versions" => fn ->
      DiffCalculator.diff(version1, version2)
    end,
    "prismatic_audit/DiffCalculator.diff/identical_versions" => fn ->
      DiffCalculator.diff(version1, version1)
    end,
    "prismatic_audit/DiffCalculator.diff/empty_to_full" => fn ->
      DiffCalculator.diff(%{item_changes: %{}}, version2)
    end,
    "prismatic_audit/DiffCalculator.diff_sequence/small" => fn ->
      DiffCalculator.diff_sequence(Enum.take(item_version_sequence, 5))
    end,
    "prismatic_audit/DiffCalculator.diff_sequence/medium" => fn ->
      DiffCalculator.diff_sequence(Enum.take(item_version_sequence, 10))
    end,
    "prismatic_audit/DiffCalculator.diff_sequence/large" => fn ->
      DiffCalculator.diff_sequence(item_version_sequence)
    end,
    "prismatic_audit/DiffCalculator.describe_changes/simple" => fn ->
      diff = DiffCalculator.diff(version1, version2)
      DiffCalculator.describe_changes(diff)
    end,
    "prismatic_audit/MapSet.union/operations" => fn ->
      keys1 = MapSet.new(Map.keys(version1.item_changes))
      keys2 = MapSet.new(Map.keys(version2.item_changes))
      MapSet.union(keys1, keys2)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 5: Compliance Check Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 5: Compliance Check Performance")
IO.puts(String.duplicate("=", 80))

# Create compliant version set (starts with insert)
compliant_versions = [
  Map.put(Helpers.random_version(), :event, "insert"),
  Map.put(Helpers.random_version(), :event, "update"),
  Map.put(Helpers.random_version(), :event, "update")
]

# Create non-compliant version set (missing insert)
non_compliant_versions = [
  Map.put(Helpers.random_version(), :event, "update"),
  Map.put(Helpers.random_version(), :event, "update")
]

# Create versions with gaps
versions_with_gaps = Enum.map(1..5, fn i ->
  version = Helpers.random_version()
  %{version | inserted_at: DateTime.add(DateTime.utc_now(), -86_400 * 3 * i, :second)}
end)

Benchee.run(
  %{
    "prismatic_audit/ComplianceChecker.check_trail/compliant" => fn ->
      ComplianceChecker.check_trail_completeness(compliant_versions)
    end,
    "prismatic_audit/ComplianceChecker.check_trail/non_compliant" => fn ->
      ComplianceChecker.check_trail_completeness(non_compliant_versions)
    end,
    "prismatic_audit/ComplianceChecker.check_gaps/clean" => fn ->
      ComplianceChecker.check_for_gaps(compliant_versions)
    end,
    "prismatic_audit/ComplianceChecker.check_gaps/with_gaps" => fn ->
      ComplianceChecker.check_for_gaps(versions_with_gaps)
    end,
    "prismatic_audit/ComplianceChecker.check_originator/compliance" => fn ->
      ComplianceChecker.check_originator_compliance(medium_version_set)
    end,
    "prismatic_audit/ComplianceChecker.generate_report/small" => fn ->
      ComplianceChecker.generate_compliance_report(small_version_set)
    end,
    "prismatic_audit/ComplianceChecker.generate_report/medium" => fn ->
      ComplianceChecker.generate_compliance_report(medium_version_set)
    end,
    "prismatic_audit/ComplianceChecker.generate_report/large" => fn ->
      ComplianceChecker.generate_compliance_report(large_version_set)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 6: Query Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 6: Query Performance")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_audit/VersionStore.query/no_filters" => fn ->
      MockVersionStore.query_versions(limit: 100)
    end,
    "prismatic_audit/VersionStore.query/single_filter" => fn ->
      MockVersionStore.query_versions(event: :update)
    end,
    "prismatic_audit/VersionStore.query/multiple_filters" => fn ->
      MockVersionStore.query_versions(event: :update, origin: "api")
    end,
    "prismatic_audit/VersionStore.query/time_bounded" => fn ->
      since = DateTime.add(DateTime.utc_now(), -86_400, :second)
      until_time = DateTime.utc_now()
      MockVersionStore.query_versions(since: since, until: until_time)
    end,
    "prismatic_audit/VersionStore.get_stats/simple" => fn ->
      MockVersionStore.get_stats()
    end,
    "prismatic_audit/Enum.filter/in_memory_small" => fn ->
      Enum.filter(small_version_set, fn v -> v.event == "update" end)
    end,
    "prismatic_audit/Enum.filter/in_memory_large" => fn ->
      Enum.filter(large_version_set, fn v -> v.event == "update" end)
    end,
    "prismatic_audit/Enum.group_by/event" => fn ->
      Enum.group_by(medium_version_set, & &1.event)
    end,
    "prismatic_audit/Enum.sort_by/timestamp" => fn ->
      Enum.sort_by(medium_version_set, & &1.inserted_at, {:desc, DateTime})
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 7: Serialization Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 7: Serialization Performance")
IO.puts(String.duplicate("=", 80))

sample_version = Helpers.random_version()

Benchee.run(
  %{
    "prismatic_audit/Serialization.convert/version_to_map" => fn ->
      %{
        id: sample_version.id,
        event: sample_version.event,
        item_type: sample_version.item_type,
        item_id: sample_version.item_id,
        item_changes: sample_version.item_changes,
        originator_id: sample_version[:originator_id],
        origin: sample_version[:origin],
        meta: sample_version[:meta],
        inserted_at: sample_version.inserted_at
      }
    end,
    "prismatic_audit/Serialization.encode/version_to_json" => fn ->
      Jason.encode!(sample_version)
    end,
    "prismatic_audit/Serialization.encode/versions_list_to_json" => fn ->
      Jason.encode!(small_version_set)
    end,
    "prismatic_audit/Serialization.encode/changes_to_json" => fn ->
      Jason.encode!(sample_version.item_changes)
    end,
    "prismatic_audit/Serialization.decode/json_to_version" => fn ->
      json = Jason.encode!(sample_version)
      Jason.decode!(json)
    end,
    "prismatic_audit/Map.transform/stringify_keys" => fn ->
      map = %{name: "Test", email: "test@example.com", status: :active}
      Enum.map(map, fn {k, v} -> {to_string(k), v} end) |> Map.new()
    end,
    "prismatic_audit/Map.transform/atomize_keys" => fn ->
      map = %{"name" => "Test", "email" => "test@example.com", "status" => "active"}
      Enum.map(map, fn {k, v} -> {String.to_existing_atom(k), v} end) |> Map.new()
    end,
    "prismatic_audit/Map.merge/deep" => fn ->
      base = %{meta: %{ip: "1.2.3.4"}}
      extra = %{meta: %{user_agent: "Mozilla"}}
      Map.merge(base, extra, fn _k, v1, v2 -> Map.merge(v1, v2) end)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 8: Export Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 8: Export Performance")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_audit/Export.transform/small_set" => fn ->
      small_version_set
      |> Enum.map(fn v ->
        %{
          id: v.id,
          event: v.event,
          item_type: v.item_type,
          item_id: v.item_id,
          changes: v.item_changes,
          timestamp: v.inserted_at |> DateTime.to_iso8601()
        }
      end)
    end,
    "prismatic_audit/Export.transform/medium_set" => fn ->
      medium_version_set
      |> Enum.map(fn v ->
        %{
          id: v.id,
          event: v.event,
          item_type: v.item_type,
          item_id: v.item_id,
          changes: v.item_changes,
          timestamp: v.inserted_at |> DateTime.to_iso8601()
        }
      end)
    end,
    "prismatic_audit/Export.encode/to_json" => fn ->
      medium_version_set
      |> Enum.map(fn v ->
        %{id: v.id, event: v.event, changes: v.item_changes}
      end)
      |> Jason.encode!()
    end,
    "prismatic_audit/Export.stream/with_stream" => fn ->
      large_version_set
      |> Stream.map(fn v ->
        %{id: v.id, event: v.event}
      end)
      |> Enum.to_list()
    end,
    "prismatic_audit/Export.generate/csv_rows" => fn ->
      Enum.map(small_version_set, fn v ->
        [v.id, v.event, v.item_type, v.item_id, v.inserted_at |> DateTime.to_iso8601()]
        |> Enum.join(",")
      end)
    end,
    "prismatic_audit/Export.aggregate/by_event" => fn ->
      medium_version_set
      |> Enum.group_by(& &1.event)
      |> Enum.map(fn {event, versions} ->
        {event, %{count: length(versions), latest: Enum.max_by(versions, & &1.inserted_at, DateTime)}}
      end)
      |> Map.new()
    end,
    "prismatic_audit/Export.generate/time_series" => fn ->
      medium_version_set
      |> Enum.group_by(fn v ->
        DateTime.truncate(v.inserted_at, :second)
        |> Map.take([:year, :month, :day, :hour])
      end)
      |> Enum.map(fn {time, versions} -> {time, length(versions)} end)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 9: Restoration Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 9: Restoration Performance")
IO.puts(String.duplicate("=", 80))

restore_version = Helpers.random_version()
restore_model = Helpers.random_model()

Benchee.run(
  %{
    "prismatic_audit/Restore.find/version_for_restore" => fn ->
      versions = item_version_sequence
      target_time = DateTime.add(DateTime.utc_now(), -43_200, :second)

      Enum.find(versions, fn v ->
        DateTime.compare(v.inserted_at, target_time) in [:lt, :eq]
      end)
    end,
    "prismatic_audit/Restore.apply/changes" => fn ->
      changes = %{"name" => "Restored Name", "status" => "active"}
      Map.merge(restore_model, Enum.map(changes, fn {k, v} -> {String.to_existing_atom(k), v} end) |> Map.new())
    end,
    "prismatic_audit/Restore.build/version" => fn ->
      VersionBuilder.build_restore(restore_model, Helpers.random_uuid())
    end,
    "prismatic_audit/Restore.traverse/version_chain" => fn ->
      versions = item_version_sequence
      |> Enum.sort_by(& &1.inserted_at, DateTime)

      # Traverse to build cumulative state
      Enum.reduce(versions, %{}, fn v, acc ->
        Map.merge(acc, v.item_changes)
      end)
    end,
    "prismatic_audit/Restore.compute/point_in_time_state" => fn ->
      versions = item_version_sequence
      target_time = DateTime.add(DateTime.utc_now(), -43_200, :second)

      applicable = Enum.filter(versions, fn v ->
        DateTime.compare(v.inserted_at, target_time) in [:lt, :eq]
      end)
      |> Enum.sort_by(& &1.inserted_at, DateTime)

      Enum.reduce(applicable, %{}, fn v, acc ->
        Map.merge(acc, v.item_changes)
      end)
    end,
    "prismatic_audit/Restore.validate/target" => fn ->
      version = Helpers.random_version()
      model = restore_model

      version.item_type == to_string(model.__struct__)
    end,
    "prismatic_audit/Restore.transform/atomize_data" => fn ->
      # Using known atoms that exist in the runtime
      restore_data = %{"name" => "Test", "email" => "test@example.com"}

      Enum.map(restore_data, fn {k, v} ->
        # Safe: using String.to_existing_atom for known atom keys
        atom_key = String.to_existing_atom(k)
        {atom_key, v}
      end)
      |> Map.new()
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 10: Concurrent Audit Operations
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 10: Concurrent Audit Operations")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_audit/Concurrent.inserts/2_procs" => fn ->
      Task.async_stream(1..2, fn _ ->
        Enum.each(1..25, fn _ ->
          MockVersionStore.insert_version(Helpers.random_version())
        end)
      end, max_concurrency: 2)
      |> Stream.run()
    end,
    "prismatic_audit/Concurrent.inserts/4_procs" => fn ->
      Task.async_stream(1..4, fn _ ->
        Enum.each(1..12, fn _ ->
          MockVersionStore.insert_version(Helpers.random_version())
        end)
      end, max_concurrency: 4)
      |> Stream.run()
    end,
    "prismatic_audit/Concurrent.inserts/8_procs" => fn ->
      Task.async_stream(1..8, fn _ ->
        Enum.each(1..6, fn _ ->
          MockVersionStore.insert_version(Helpers.random_version())
        end)
      end, max_concurrency: 8)
      |> Stream.run()
    end,
    "prismatic_audit/Concurrent.queries/parallel" => fn ->
      queries = [
        fn -> MockVersionStore.query_versions(event: :insert) end,
        fn -> MockVersionStore.query_versions(event: :update) end,
        fn -> MockVersionStore.query_versions(event: :delete) end,
        fn -> MockVersionStore.query_versions(origin: "api") end
      ]

      Task.async_stream(queries, fn query -> query.() end, max_concurrency: 4)
      |> Enum.to_list()
    end,
    "prismatic_audit/Concurrent.operations/mixed" => fn ->
      operations = Enum.map(1..10, fn i ->
        case rem(i, 3) do
          0 -> fn -> MockVersionStore.insert_version(Helpers.random_version()) end
          1 -> fn -> MockVersionStore.query_versions(event: :update, limit: 10) end
          2 -> fn -> MockVersionStore.get_stats() end
        end
      end)

      Task.async_stream(operations, fn op -> op.() end, max_concurrency: 4)
      |> Enum.to_list()
    end,
    "prismatic_audit/Sequential.inserts/baseline_50" => fn ->
      Enum.each(1..50, fn _ ->
        MockVersionStore.insert_version(Helpers.random_version())
      end)
    end,
    "prismatic_audit/Concurrent.compliance/parallel_checks" => fn ->
      version_sets = Enum.chunk_every(medium_version_set, 10)

      Task.async_stream(version_sets, fn versions ->
        ComplianceChecker.generate_compliance_report(versions)
      end, max_concurrency: 4)
      |> Enum.to_list()
    end,
    "prismatic_audit/Concurrent.diff/parallel_calculations" => fn ->
      pairs = item_version_sequence
              |> Enum.chunk_every(2, 1, :discard)

      Task.async_stream(pairs, fn [v1, v2] ->
        DiffCalculator.diff(v1, v2)
      end, max_concurrency: 4)
      |> Enum.to_list()
    end
  },
  warmup: 1,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Cleanup
# =============================================================================

GenServer.stop(MockVersionStore)

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Audit Benchmark Suite Complete")
IO.puts(String.duplicate("=", 80))
