defmodule PrismaticWeb.CzechLegal.Schema.CachedEntityTest do
  use PrismaticWeb.DataCase, async: true

  alias PrismaticWeb.CzechLegal.Schema.CachedEntity

  describe "create_changeset/1" do
    test "valid changeset with required fields" do
      attrs = %{
        cache_key: "company:12345678",
        data: %{ares_data: %{ico: "12345678"}}
      }

      changeset = CachedEntity.create_changeset(attrs)

      assert changeset.valid?
      assert get_change(changeset, :cache_key) == "company:12345678"
      assert get_change(changeset, :data) == %{ares_data: %{ico: "12345678"}}
    end

    test "valid changeset with all fields" do
      attrs = %{
        cache_key: "company:12345678",
        entity_id: "12345678",
        entity_type: "company",
        data: %{ares_data: %{ico: "12345678", company_name: "Test s.r.o."}},
        consolidated_profile: %{verified: true},
        priority: "hot",
        expires_at: ~U[2025-12-31 23:59:59Z],
        data_completeness: 0.85,
        source_count: 5,
        verification_score: 0.92
      }

      changeset = CachedEntity.create_changeset(attrs)

      assert changeset.valid?
      assert get_change(changeset, :cache_key) == "company:12345678"
      assert get_change(changeset, :entity_id) == "12345678"
      assert get_change(changeset, :entity_type) == "company"
      assert get_change(changeset, :priority) == "hot"
      assert get_change(changeset, :data_completeness) == 0.85
      assert get_change(changeset, :source_count) == 5
      assert get_change(changeset, :verification_score) == 0.92
    end

    test "invalid without cache_key" do
      attrs = %{data: %{test: "data"}}

      changeset = CachedEntity.create_changeset(attrs)

      refute changeset.valid?
      assert %{cache_key: ["can't be blank"]} = errors_on(changeset)
    end

    test "invalid without data" do
      attrs = %{cache_key: "test:123"}

      changeset = CachedEntity.create_changeset(attrs)

      refute changeset.valid?
      assert %{data: ["can't be blank"]} = errors_on(changeset)
    end

    test "invalid cache_key with special characters" do
      attrs = %{
        cache_key: "test@#$%:123",
        data: %{test: "data"}
      }

      changeset = CachedEntity.create_changeset(attrs)

      refute changeset.valid?
      assert %{cache_key: [error]} = errors_on(changeset)
      assert error =~ "must contain only alphanumeric"
    end

    test "invalid cache_key too long" do
      attrs = %{
        cache_key: String.duplicate("a", 300),
        data: %{test: "data"}
      }

      changeset = CachedEntity.create_changeset(attrs)

      refute changeset.valid?
      assert %{cache_key: ["should be at most 255 character(s)"]} = errors_on(changeset)
    end

    test "invalid priority value" do
      attrs = %{
        cache_key: "test:123",
        data: %{test: "data"},
        priority: "super_hot"
      }

      changeset = CachedEntity.create_changeset(attrs)

      refute changeset.valid?
      assert %{priority: ["must be one of: hot, warm, cold"]} = errors_on(changeset)
    end

    test "invalid entity_type value" do
      attrs = %{
        cache_key: "test:123",
        data: %{test: "data"},
        entity_type: "unknown_type"
      }

      changeset = CachedEntity.create_changeset(attrs)

      refute changeset.valid?

      assert %{entity_type: ["must be one of: company, person, court_case, enforcement, property"]} =
               errors_on(changeset)
    end

    test "invalid data_completeness below 0" do
      attrs = %{
        cache_key: "test:123",
        data: %{test: "data"},
        data_completeness: -0.1
      }

      changeset = CachedEntity.create_changeset(attrs)

      refute changeset.valid?
      assert %{data_completeness: ["must be greater than or equal to 0.0"]} = errors_on(changeset)
    end

    test "invalid data_completeness above 1" do
      attrs = %{
        cache_key: "test:123",
        data: %{test: "data"},
        data_completeness: 1.5
      }

      changeset = CachedEntity.create_changeset(attrs)

      refute changeset.valid?
      assert %{data_completeness: ["must be less than or equal to 1.0"]} = errors_on(changeset)
    end

    test "invalid source_count negative" do
      attrs = %{
        cache_key: "test:123",
        data: %{test: "data"},
        source_count: -5
      }

      changeset = CachedEntity.create_changeset(attrs)

      refute changeset.valid?
      assert %{source_count: ["must be greater than or equal to 0"]} = errors_on(changeset)
    end

    test "invalid verification_score out of range" do
      attrs = %{
        cache_key: "test:123",
        data: %{test: "data"},
        verification_score: 2.0
      }

      changeset = CachedEntity.create_changeset(attrs)

      refute changeset.valid?
      assert %{verification_score: ["must be less than or equal to 1.0"]} = errors_on(changeset)
    end

    test "valid cache_key formats" do
      valid_keys = [
        "company:12345678",
        "person:john-doe",
        "court_case:123ABC",
        "enforcement:2024_001",
        "property:CZ-123-456"
      ]

      for key <- valid_keys do
        attrs = %{cache_key: key, data: %{test: "data"}}
        changeset = CachedEntity.create_changeset(attrs)
        assert changeset.valid?, "Expected #{key} to be valid"
      end
    end

    test "valid entity types" do
      valid_types = ["company", "person", "court_case", "enforcement", "property"]

      for type <- valid_types do
        attrs = %{
          cache_key: "test:123",
          entity_type: type,
          data: %{test: "data"}
        }

        changeset = CachedEntity.create_changeset(attrs)
        assert changeset.valid?, "Expected entity_type #{type} to be valid"
      end
    end

    test "valid priority levels" do
      valid_priorities = ["hot", "warm", "cold"]

      for priority <- valid_priorities do
        attrs = %{
          cache_key: "test:123",
          priority: priority,
          data: %{test: "data"}
        }

        changeset = CachedEntity.create_changeset(attrs)
        assert changeset.valid?, "Expected priority #{priority} to be valid"
      end
    end
  end

  describe "update_changeset/2" do
    setup do
      entity = %CachedEntity{
        id: Ecto.UUID.generate(),
        cache_key: "test:123",
        data: %{original: "data"},
        priority: "cold",
        access_count: 5
      }

      {:ok, entity: entity}
    end

    test "updates data field", %{entity: entity} do
      attrs = %{data: %{updated: "data", new_field: "value"}}

      changeset = CachedEntity.update_changeset(entity, attrs)

      assert changeset.valid?
      assert get_change(changeset, :data) == %{updated: "data", new_field: "value"}
    end

    test "updates priority", %{entity: entity} do
      attrs = %{priority: "hot"}

      changeset = CachedEntity.update_changeset(entity, attrs)

      assert changeset.valid?
      assert get_change(changeset, :priority) == "hot"
    end

    test "updates quality metrics", %{entity: entity} do
      attrs = %{
        data_completeness: 0.75,
        source_count: 10,
        verification_score: 0.88
      }

      changeset = CachedEntity.update_changeset(entity, attrs)

      assert changeset.valid?
      assert get_change(changeset, :data_completeness) == 0.75
      assert get_change(changeset, :source_count) == 10
      assert get_change(changeset, :verification_score) == 0.88
    end

    test "validates priority on update", %{entity: entity} do
      attrs = %{priority: "invalid"}

      changeset = CachedEntity.update_changeset(entity, attrs)

      refute changeset.valid?
      assert %{priority: ["must be one of: hot, warm, cold"]} = errors_on(changeset)
    end

    test "validates quality metrics on update", %{entity: entity} do
      attrs = %{data_completeness: 1.5}

      changeset = CachedEntity.update_changeset(entity, attrs)

      refute changeset.valid?
      assert %{data_completeness: ["must be less than or equal to 1.0"]} = errors_on(changeset)
    end
  end

  describe "access_changeset/1" do
    test "increments access_count" do
      entity = %CachedEntity{
        id: Ecto.UUID.generate(),
        cache_key: "test:123",
        data: %{test: "data"},
        access_count: 5,
        priority: "cold"
      }

      changeset = CachedEntity.access_changeset(entity)

      assert changeset.valid?
      assert get_change(changeset, :access_count) == 6
      assert get_change(changeset, :last_accessed)
    end

    test "handles nil access_count" do
      entity = %CachedEntity{
        id: Ecto.UUID.generate(),
        cache_key: "test:123",
        data: %{test: "data"},
        access_count: nil,
        priority: "cold"
      }

      changeset = CachedEntity.access_changeset(entity)

      assert changeset.valid?
      assert get_change(changeset, :access_count) == 1
    end

    test "sets last_accessed to current time" do
      entity = %CachedEntity{
        id: Ecto.UUID.generate(),
        cache_key: "test:123",
        data: %{test: "data"},
        access_count: 0,
        priority: "cold"
      }

      before = DateTime.add(DateTime.utc_now(), -1, :second)
      changeset = CachedEntity.access_changeset(entity)
      after_time = DateTime.add(DateTime.utc_now(), 1, :second)

      last_accessed = get_change(changeset, :last_accessed)
      assert DateTime.compare(last_accessed, before) in [:gt, :eq]
      assert DateTime.compare(last_accessed, after_time) in [:lt, :eq]
    end

    test "promotes cold to warm at 10 accesses" do
      entity = %CachedEntity{
        id: Ecto.UUID.generate(),
        cache_key: "test:123",
        data: %{test: "data"},
        access_count: 9,
        priority: "cold"
      }

      changeset = CachedEntity.access_changeset(entity)

      assert changeset.valid?
      assert get_change(changeset, :access_count) == 10
      assert get_change(changeset, :priority) == "warm"
    end

    test "promotes warm to hot at 100 accesses" do
      entity = %CachedEntity{
        id: Ecto.UUID.generate(),
        cache_key: "test:123",
        data: %{test: "data"},
        access_count: 99,
        priority: "warm"
      }

      changeset = CachedEntity.access_changeset(entity)

      assert changeset.valid?
      assert get_change(changeset, :access_count) == 100
      assert get_change(changeset, :priority) == "hot"
    end

    test "does not demote from hot" do
      entity = %CachedEntity{
        id: Ecto.UUID.generate(),
        cache_key: "test:123",
        data: %{test: "data"},
        access_count: 150,
        priority: "hot"
      }

      changeset = CachedEntity.access_changeset(entity)

      assert changeset.valid?
      assert get_change(changeset, :access_count) == 151
      # Priority should not change (still hot)
      assert get_change(changeset, :priority) == nil
    end

    test "does not change priority if below threshold" do
      entity = %CachedEntity{
        id: Ecto.UUID.generate(),
        cache_key: "test:123",
        data: %{test: "data"},
        access_count: 5,
        priority: "cold"
      }

      changeset = CachedEntity.access_changeset(entity)

      assert changeset.valid?
      assert get_change(changeset, :access_count) == 6
      # Priority should not change
      assert get_change(changeset, :priority) == nil
    end
  end

  describe "promote_priority_changeset/2" do
    test "promotes from cold to warm" do
      entity = %CachedEntity{
        id: Ecto.UUID.generate(),
        cache_key: "test:123",
        data: %{test: "data"},
        priority: "cold"
      }

      changeset = CachedEntity.promote_priority_changeset(entity, "warm")

      assert changeset.valid?
      assert get_change(changeset, :priority) == "warm"
    end

    test "promotes from cold to hot" do
      entity = %CachedEntity{
        id: Ecto.UUID.generate(),
        cache_key: "test:123",
        data: %{test: "data"},
        priority: "cold"
      }

      changeset = CachedEntity.promote_priority_changeset(entity, "hot")

      assert changeset.valid?
      assert get_change(changeset, :priority) == "hot"
    end

    test "promotes from warm to hot" do
      entity = %CachedEntity{
        id: Ecto.UUID.generate(),
        cache_key: "test:123",
        data: %{test: "data"},
        priority: "warm"
      }

      changeset = CachedEntity.promote_priority_changeset(entity, "hot")

      assert changeset.valid?
      assert get_change(changeset, :priority) == "hot"
    end

    test "validates invalid priority" do
      entity = %CachedEntity{
        id: Ecto.UUID.generate(),
        cache_key: "test:123",
        data: %{test: "data"},
        priority: "cold"
      }

      changeset = CachedEntity.promote_priority_changeset(entity, "invalid")

      refute changeset.valid?
      assert %{priority: ["must be one of: hot, warm, cold"]} = errors_on(changeset)
    end
  end

  describe "default values" do
    test "priority defaults to cold" do
      attrs = %{
        cache_key: "test:123",
        data: %{test: "data"}
      }

      changeset = CachedEntity.create_changeset(attrs)

      # Default is set at the database level, not in changeset
      # But we can verify the schema default
      assert %CachedEntity{priority: "cold"} = struct(CachedEntity)
    end

    test "access_count defaults to 0" do
      # Default is set at the database level
      assert %CachedEntity{access_count: 0} = struct(CachedEntity)
    end
  end
end
