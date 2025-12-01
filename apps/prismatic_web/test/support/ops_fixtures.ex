defmodule PrismaticWeb.OpsFixtures do
  @moduledoc """
  This module defines test fixtures for the Ops Suite.
  """

  alias PrismaticWeb.Ops.Metric
  alias PrismaticWeb.Ops.Operation
  alias PrismaticWeb.Ops.Playbook
  alias PrismaticWeb.Repo

  @doc """
  Generate a unique operation name.
  """
  def unique_operation_name, do: "operation#{System.unique_integer()}"

  @doc """
  Generate an operation fixture.
  """
  def operation_fixture(attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
        name: unique_operation_name(),
        description: "Test operation description",
        taxonomy: :tactical,
        classification_level: :internal,
        status: :pending,
        priority: :medium,
        tags: ["test", "fixture"],
        metadata: %{},
        created_by: Map.get(attrs, :created_by, Ecto.UUID.generate()),
        estimated_duration_minutes: 60
      })

    attrs
    |> Operation.create_changeset()
    |> Repo.insert!()
  end

  @doc """
  Generate a playbook fixture.
  """
  def playbook_fixture(attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
        name: "playbook#{System.unique_integer()}",
        description: "Test playbook description",
        taxonomy: :tactical,
        classification_level: :internal,
        status: :active,
        template: "Test playbook template",
        metadata: %{},
        created_by: Map.get(attrs, :created_by, Ecto.UUID.generate())
      })

    attrs
    |> Playbook.create_changeset()
    |> Repo.insert!()
  end

  @doc """
  Generate a metric fixture.
  """
  def metric_fixture(attrs \\ %{}) do
    attrs =
      Enum.into(attrs, %{
        metric_name: "test_metric_#{System.unique_integer()}",
        metric_type: :counter,
        value: 42.0,
        taxonomy: :tactical,
        classification_level: :internal,
        operation_id: Map.get(attrs, :operation_id),
        metadata: %{},
        recorded_by: Map.get(attrs, :recorded_by, Ecto.UUID.generate()),
        recorded_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      })

    attrs
    |> Metric.create_changeset()
    |> Repo.insert!()
  end
end
