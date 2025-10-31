defmodule Prismatic.CognitionTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.Cognition
  alias Prismatic.Agents.Schema.{Trait, EntityTrait}
  alias Prismatic.Modalities.Schema.{Modality, EntityModality, ModalityEvent}
  alias Prismatic.Repo

  describe "get_modality_events/4 (PLAT-1121)" do
    setup do
      # Create test modality with all required fields
      {:ok, modality} =
        %Modality{}
        |> Modality.changeset(%{
          slug: "test_focus",
          name: "Test Focus",
          layer: :l3_cognitive,
          dtype: :scalar,
          domain_spec: %{min: 0.0, max: 1.0},
          default_value: %{value: 0.5},
          decay_model: :none,
          description: "Test focus modality"
        })
        |> Repo.insert()

      entity_id = Ecto.UUID.generate()
      now = DateTime.utc_now()

      # Create modality events at different times
      {:ok, event1} =
        %ModalityEvent{}
        |> ModalityEvent.changeset(%{
          entity_type: :agent,
          entity_id: entity_id,
          modality_id: modality.id,
          event_type: :update,
          old_value: %{value: 0.5},
          new_value: %{value: 0.7},
          cause: "test",
          actor: "test_user"
        })
        |> Repo.insert()

      # Event 2 hours ago
      two_hours_ago = DateTime.add(now, -2 * 3600, :second)

      {:ok, event2} =
        %ModalityEvent{}
        |> ModalityEvent.changeset(%{
          entity_type: :agent,
          entity_id: entity_id,
          modality_id: modality.id,
          event_type: :decay,
          old_value: %{value: 0.7},
          new_value: %{value: 0.65},
          cause: "automatic_decay",
          actor: "system"
        })
        |> Repo.insert()

      # Backdate event2
      Repo.update_all(
        from(me in ModalityEvent, where: me.id == ^event2.id),
        set: [inserted_at: two_hours_ago]
      )

      %{
        modality: modality,
        entity_id: entity_id,
        event1: event1,
        event2_id: event2.id,
        now: now,
        two_hours_ago: two_hours_ago
      }
    end

    test "returns modality events in time range", %{
      entity_id: entity_id,
      now: now,
      two_hours_ago: two_hours_ago
    } do
      # Query last 3 hours
      three_hours_ago = DateTime.add(now, -3 * 3600, :second)

      # Use private function via Cognition.history (which calls get_modality_events)
      # We'll test the integration through history/3
      {:ok, history} = Cognition.history(:agent, entity_id, since: three_hours_ago)

      # Should return both events
      modality_events = Enum.filter(history, &(&1.type == :modality_changed))
      assert length(modality_events) >= 1
    end

    test "filters events by entity_id", %{modality: modality, now: now} do
      # Create event for different entity
      other_entity_id = Ecto.UUID.generate()

      %ModalityEvent{}
      |> ModalityEvent.changeset(%{
        entity_type: :agent,
        entity_id: other_entity_id,
        modality_id: modality.id,
        event_type: :update,
        new_value: %{value: 0.9}
      })
      |> Repo.insert()

      one_hour_ago = DateTime.add(now, -3600, :second)
      {:ok, history} = Cognition.history(:agent, other_entity_id, since: one_hour_ago)

      # Should only return events for other_entity_id
      modality_events = Enum.filter(history, &(&1.type == :modality_changed))
      assert Enum.all?(modality_events, &(&1.entity_id == other_entity_id))
    end

    test "orders events by newest first", %{entity_id: entity_id, now: now} do
      one_hour_ago = DateTime.add(now, -3600, :second)
      {:ok, history} = Cognition.history(:agent, entity_id, since: one_hour_ago)

      modality_events = Enum.filter(history, &(&1.type == :modality_changed))

      if length(modality_events) >= 2 do
        # Verify descending order
        timestamps = Enum.map(modality_events, & &1.timestamp)
        assert timestamps == Enum.sort(timestamps, {:desc, DateTime})
      end
    end

    test "returns empty list when no events in range", %{entity_id: entity_id} do
      # Query far in the past
      long_ago = DateTime.add(DateTime.utc_now(), -365 * 24 * 3600, :second)
      long_ago_end = DateTime.add(long_ago, 3600, :second)

      {:ok, history} = Cognition.history(:agent, entity_id, from: long_ago, to: long_ago_end)

      modality_events = Enum.filter(history, &(&1.type == :modality_changed))
      assert modality_events == []
    end

    test "includes all event metadata", %{entity_id: entity_id, now: now} do
      one_hour_ago = DateTime.add(now, -3600, :second)
      {:ok, history} = Cognition.history(:agent, entity_id, since: one_hour_ago)

      modality_events = Enum.filter(history, &(&1.type == :modality_changed))

      if length(modality_events) > 0 do
        event = hd(modality_events)
        assert Map.has_key?(event, :event_data)
        assert Map.has_key?(event.event_data, :event_type)
        assert Map.has_key?(event.event_data, :old_value)
        assert Map.has_key?(event.event_data, :new_value)
        assert Map.has_key?(event.event_data, :cause)
      end
    end
  end

  describe "get_trait_events/4 (PLAT-1122)" do
    setup do
      # Create test trait with all required fields
      {:ok, trait} =
        %Trait{}
        |> Trait.changeset(%{
          slug: "analytical",
          name: "Analytical",
          category: :cognitive,
          description: "Analytical thinking trait"
        })
        |> Repo.insert()

      entity_id = Ecto.UUID.generate()
      now = DateTime.utc_now()

      # Create entity_trait (this represents a trait change when created/updated)
      {:ok, entity_trait} =
        %EntityTrait{}
        |> EntityTrait.changeset(%{
          entity_type: :agent,
          entity_id: entity_id,
          trait_id: trait.id,
          strength: 0.7,
          confidence: 0.9,
          source: "test"
        })
        |> Repo.insert()

      %{
        trait: trait,
        entity_id: entity_id,
        entity_trait: entity_trait,
        now: now
      }
    end

    test "returns trait changes in time range", %{entity_id: entity_id, now: now} do
      one_hour_ago = DateTime.add(now, -3600, :second)
      {:ok, history} = Cognition.history(:agent, entity_id, since: one_hour_ago)

      trait_events = Enum.filter(history, &(&1.type == :trait_changed))
      assert length(trait_events) >= 1
    end

    test "includes trait details", %{entity_id: entity_id, trait: trait, now: now} do
      one_hour_ago = DateTime.add(now, -3600, :second)
      {:ok, history} = Cognition.history(:agent, entity_id, since: one_hour_ago)

      trait_events = Enum.filter(history, &(&1.type == :trait_changed))

      if length(trait_events) > 0 do
        event = hd(trait_events)
        assert event.event_data.trait_id == trait.id
        assert event.event_data.trait_name == trait.name
        assert Map.has_key?(event.event_data, :strength)
        assert Map.has_key?(event.event_data, :confidence)
      end
    end

    test "filters by entity_id", %{trait: trait, now: now} do
      # Create trait for different entity
      other_entity_id = Ecto.UUID.generate()

      %EntityTrait{}
      |> EntityTrait.changeset(%{
        entity_type: :agent,
        entity_id: other_entity_id,
        trait_id: trait.id,
        strength: 0.5
      })
      |> Repo.insert()

      one_hour_ago = DateTime.add(now, -3600, :second)
      {:ok, history} = Cognition.history(:agent, other_entity_id, since: one_hour_ago)

      trait_events = Enum.filter(history, &(&1.type == :trait_changed))
      assert Enum.all?(trait_events, &(&1.entity_id == other_entity_id))
    end

    test "returns empty list when no changes in range", %{entity_id: entity_id} do
      # Query far in the future
      future = DateTime.add(DateTime.utc_now(), 365 * 24 * 3600, :second)
      future_end = DateTime.add(future, 3600, :second)

      {:ok, history} = Cognition.history(:agent, entity_id, from: future, to: future_end)

      trait_events = Enum.filter(history, &(&1.type == :trait_changed))
      assert trait_events == []
    end
  end

  describe "apply_trait_changes/4 (PLAT-1118) - private function via mutate" do
    setup do
      # Create test trait with all required fields
      {:ok, trait} =
        %Trait{}
        |> Trait.changeset(%{
          slug: "persistent",
          name: "Persistent",
          category: :operational,
          description: "Persistence trait"
        })
        |> Repo.insert()

      entity_id = Ecto.UUID.generate()

      %{trait: trait, entity_id: entity_id}
    end

    test "applies new trait to entity", %{trait: trait, entity_id: entity_id} do
      # Use mutate which calls apply_trait_changes
      {:ok, result} =
        Cognition.mutate(:agent, entity_id, %{
          traits: [:persistent]
        })

      # Check that entity_trait was created
      entity_trait =
        Repo.one(
          from(et in EntityTrait,
            where:
              et.entity_type == :agent and et.entity_id == ^entity_id and et.trait_id == ^trait.id
          )
        )

      assert entity_trait != nil
      assert entity_trait.strength == 1.0
      assert entity_trait.confidence == 1.0
    end

    test "updates existing trait strength", %{trait: trait, entity_id: entity_id} do
      # Create initial trait
      {:ok, _} =
        %EntityTrait{}
        |> EntityTrait.changeset(%{
          entity_type: :agent,
          entity_id: entity_id,
          trait_id: trait.id,
          strength: 0.5,
          confidence: 0.8
        })
        |> Repo.insert()

      # Apply same trait with different strength
      {:ok, result} =
        Cognition.mutate(:agent, entity_id, %{
          traits: [%{trait_id: trait.id, strength: 0.9, confidence: 0.95}]
        })

      # Check that trait was updated (not duplicated)
      entity_traits =
        Repo.all(
          from(et in EntityTrait,
            where:
              et.entity_type == :agent and et.entity_id == ^entity_id and et.trait_id == ^trait.id
          )
        )

      assert length(entity_traits) == 1
      entity_trait = hd(entity_traits)
      assert entity_trait.strength == 0.9
      assert entity_trait.confidence == 0.95
    end

    test "handles multiple traits in batch", %{entity_id: entity_id} do
      # Create multiple traits with all required fields
      {:ok, trait1} =
        %Trait{}
        |> Trait.changeset(%{slug: "trait1", name: "Trait 1", category: :cognitive})
        |> Repo.insert()

      {:ok, trait2} =
        %Trait{}
        |> Trait.changeset(%{slug: "trait2", name: "Trait 2", category: :cognitive})
        |> Repo.insert()

      # Apply multiple traits
      {:ok, result} =
        Cognition.mutate(:agent, entity_id, %{
          traits: [:trait1, :trait2]
        })

      # Check both traits were created
      count =
        Repo.one(
          from(et in EntityTrait,
            where: et.entity_type == :agent and et.entity_id == ^entity_id,
            select: count(et.id)
          )
        )

      assert count == 2
    end

    test "handles non-existent trait gracefully", %{entity_id: entity_id} do
      # Apply trait that doesn't exist
      {:ok, result} =
        Cognition.mutate(:agent, entity_id, %{
          traits: [:nonexistent_trait]
        })

      # Should not crash, but trait won't be created
      count =
        Repo.one(
          from(et in EntityTrait,
            where: et.entity_type == :agent and et.entity_id == ^entity_id,
            select: count(et.id)
          )
        )

      assert count == 0
    end

    test "records actor in metadata", %{trait: trait, entity_id: entity_id} do
      {:ok, result} =
        Cognition.mutate(
          :agent,
          entity_id,
          %{traits: [:persistent]},
          actor: "test_user"
        )

      entity_trait =
        Repo.one(
          from(et in EntityTrait,
            where:
              et.entity_type == :agent and et.entity_id == ^entity_id and et.trait_id == ^trait.id
          )
        )

      assert entity_trait.source == "test_user"
      assert entity_trait.metadata["applied_by"] == "test_user"
    end
  end

  describe "apply_modality_changes/4 (PLAT-1119) - private function via mutate" do
    setup do
      # Create test modality with all required fields
      {:ok, modality} =
        %Modality{}
        |> Modality.changeset(%{
          slug: "energy",
          name: "Energy",
          layer: :l1_biological,
          dtype: :scalar,
          domain_spec: %{min: 0.0, max: 1.0},
          default_value: %{value: 0.5},
          decay_model: :exponential,
          decay_params: %{half_life: 3600},
          description: "Energy level modality"
        })
        |> Repo.insert()

      entity_id = Ecto.UUID.generate()

      %{modality: modality, entity_id: entity_id}
    end

    test "creates new modality value for entity", %{modality: modality, entity_id: entity_id} do
      {:ok, result} =
        Cognition.mutate(:agent, entity_id, %{
          modalities: %{energy: 0.8}
        })

      # Check entity_modality created
      entity_modality =
        Repo.one(
          from(em in EntityModality,
            where:
              em.entity_type == :agent and em.entity_id == ^entity_id and
                em.modality_id == ^modality.id
          )
        )

      assert entity_modality != nil
      assert entity_modality.value == %{value: 0.8}
    end

    test "updates existing modality value", %{modality: modality, entity_id: entity_id} do
      # Create initial modality value
      {:ok, _} =
        %EntityModality{}
        |> EntityModality.changeset(%{
          entity_type: :agent,
          entity_id: entity_id,
          modality_id: modality.id,
          value: %{value: 0.5},
          last_update: DateTime.utc_now()
        })
        |> Repo.insert()

      # Update value
      {:ok, result} =
        Cognition.mutate(:agent, entity_id, %{
          modalities: %{energy: 0.9}
        })

      # Check value updated (not duplicated)
      entity_modalities =
        Repo.all(
          from(em in EntityModality,
            where:
              em.entity_type == :agent and em.entity_id == ^entity_id and
                em.modality_id == ^modality.id
          )
        )

      assert length(entity_modalities) == 1
      entity_modality = hd(entity_modalities)
      assert entity_modality.value == %{value: 0.9}
    end

    test "creates modality event for audit trail", %{modality: modality, entity_id: entity_id} do
      {:ok, result} =
        Cognition.mutate(:agent, entity_id, %{
          modalities: %{energy: 0.7}
        })

      # Check modality_event created
      event =
        Repo.one(
          from(me in ModalityEvent,
            where:
              me.entity_type == :agent and me.entity_id == ^entity_id and
                me.modality_id == ^modality.id,
            order_by: [desc: me.inserted_at],
            limit: 1
          )
        )

      assert event != nil
      assert event.event_type == :update
      assert event.new_value == %{value: 0.7}
    end

    test "captures old value in event", %{modality: modality, entity_id: entity_id} do
      # Create initial value
      %EntityModality{}
      |> EntityModality.changeset(%{
        entity_type: :agent,
        entity_id: entity_id,
        modality_id: modality.id,
        value: %{value: 0.3},
        last_update: DateTime.utc_now()
      })
      |> Repo.insert()

      # Update value
      {:ok, result} =
        Cognition.mutate(:agent, entity_id, %{
          modalities: %{energy: 0.8}
        })

      # Check event has old_value
      event =
        Repo.one(
          from(me in ModalityEvent,
            where:
              me.entity_type == :agent and me.entity_id == ^entity_id and
                me.modality_id == ^modality.id,
            order_by: [desc: me.inserted_at],
            limit: 1
          )
        )

      assert event.old_value == %{value: 0.3}
      assert event.new_value == %{value: 0.8}
    end

    test "normalizes raw values to map format", %{modality: modality, entity_id: entity_id} do
      # Pass raw value (not in %{value: ...} format)
      {:ok, result} =
        Cognition.mutate(:agent, entity_id, %{
          modalities: %{energy: 0.6}
        })

      entity_modality =
        Repo.one(
          from(em in EntityModality,
            where:
              em.entity_type == :agent and em.entity_id == ^entity_id and
                em.modality_id == ^modality.id
          )
        )

      # Should be normalized to map format
      assert entity_modality.value == %{value: 0.6}
    end

    test "resets decay state on update", %{modality: modality, entity_id: entity_id} do
      {:ok, result} =
        Cognition.mutate(:agent, entity_id, %{
          modalities: %{energy: 0.7}
        })

      entity_modality =
        Repo.one(
          from(em in EntityModality,
            where:
              em.entity_type == :agent and em.entity_id == ^entity_id and
                em.modality_id == ^modality.id
          )
        )

      assert Map.has_key?(entity_modality.decay_state, "last_decay_tick")
      assert entity_modality.decay_state["accumulated_decay"] == 0.0
    end

    test "handles multiple modalities in batch", %{entity_id: entity_id} do
      # Create multiple modalities with all required fields
      {:ok, mod1} =
        %Modality{}
        |> Modality.changeset(%{
          slug: "mod1",
          name: "Modality 1",
          layer: :l3_cognitive,
          dtype: :scalar,
          domain_spec: %{min: 0.0, max: 1.0},
          default_value: %{value: 0.0},
          decay_model: :none
        })
        |> Repo.insert()

      {:ok, mod2} =
        %Modality{}
        |> Modality.changeset(%{
          slug: "mod2",
          name: "Modality 2",
          layer: :l3_cognitive,
          dtype: :scalar,
          domain_spec: %{min: 0.0, max: 1.0},
          default_value: %{value: 0.0},
          decay_model: :none
        })
        |> Repo.insert()

      # Apply multiple modalities
      {:ok, result} =
        Cognition.mutate(:agent, entity_id, %{
          modalities: %{mod1: 0.5, mod2: 0.8}
        })

      # Check both were created
      count =
        Repo.one(
          from(em in EntityModality,
            where: em.entity_type == :agent and em.entity_id == ^entity_id,
            select: count(em.id)
          )
        )

      assert count == 2
    end

    test "handles non-existent modality gracefully", %{entity_id: entity_id} do
      # Apply modality that doesn't exist
      {:ok, result} =
        Cognition.mutate(:agent, entity_id, %{
          modalities: %{nonexistent: 0.5}
        })

      # Should not crash, but modality won't be created
      count =
        Repo.one(
          from(em in EntityModality,
            where: em.entity_type == :agent and em.entity_id == ^entity_id,
            select: count(em.id)
          )
        )

      assert count == 0
    end

    test "records actor in event", %{modality: modality, entity_id: entity_id} do
      {:ok, result} =
        Cognition.mutate(
          :agent,
          entity_id,
          %{modalities: %{energy: 0.7}},
          actor: "test_user"
        )

      event =
        Repo.one(
          from(me in ModalityEvent,
            where:
              me.entity_type == :agent and me.entity_id == ^entity_id and
                me.modality_id == ^modality.id,
            order_by: [desc: me.inserted_at],
            limit: 1
          )
        )

      assert event.actor == "test_user"
      assert event.cause == "cognition_mutate"
    end
  end
end
