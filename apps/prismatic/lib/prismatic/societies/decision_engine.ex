defmodule Prismatic.Societies.DecisionEngine do
  @moduledoc """
  Decision engine for society task assignment and execution planning.

  Implements various decision-making policies:
  - Priority-based assignment
  - Risk assessment
  - Consensus voting
  - Capability matching
  - Load balancing

  ## Decision Policies

  - `:priority` - Assign based on task priority
  - `:capability` - Match required capabilities to agents
  - `:load_balanced` - Distribute evenly across agents
  - `:risk_based` - Consider risk levels
  - `:voting` - Consensus-based decision
  - `:round_robin` - Simple round-robin assignment

  """

  alias Prismatic.Societies.Schema.{SocietyMember, SocietyTask}

  @type policy :: :priority | :capability | :load_balanced | :risk_based | :voting | :round_robin
  @type decision :: %{
          selected_members: [String.t()],
          execution_plan: map(),
          risk_assessment: map(),
          confidence: float()
        }

  @doc """
  Decides which society members should handle a task.

  ## Arguments

  - `task` - Society task struct
  - `available_members` - List of available society members
  - `policy` - Decision policy to use (default: :capability)

  ## Returns

  - `{:ok, decision}` - Decision made successfully
  - `{:error, reason}` - No suitable members found

  ## Examples

      decision = DecisionEngine.assign_task(task, members, :capability)

      decision.selected_members
      # => ["agent-001", "agent-002"]

      decision.confidence
      # => 0.85

  """
  @spec assign_task(SocietyTask.t(), [SocietyMember.t()], policy()) ::
          {:ok, decision()} | {:error, term()}
  def assign_task(task, available_members, policy \\ :capability)

  @spec assign_task(term(), term(), term()) :: term()
  def assign_task(_task, [], _policy) do
    {:error, :no_available_members}
  end

  @spec assign_task(term(), term(), term()) :: term()
  def assign_task(task, members, :priority) do
    # Prioritize members with highest contribution scores
    selected =
      members
      |> Enum.sort_by(& &1.contribution_score, :desc)
      |> Enum.take(calculate_team_size(task))
      |> Enum.map(& &1.agent_id)

    decision = %{
      selected_members: selected,
      execution_plan: build_execution_plan(task, selected),
      risk_assessment: assess_risk(task, members),
      confidence: 0.7,
      reasoning: "Selected based on contribution scores"
    }

    {:ok, decision}
  end

  @spec assign_task(term(), term(), term()) :: term()
  def assign_task(task, members, :capability) do
    # Match required capabilities to member capabilities
    required_caps = extract_required_capabilities(task)

    selected =
      members
      |> Enum.filter(fn member ->
        has_required_capabilities?(member, required_caps)
      end)
      |> Enum.take(calculate_team_size(task))
      |> Enum.map(& &1.agent_id)

    if Enum.empty?(selected) do
      {:error, :no_matching_capabilities}
    else
      decision = %{
        selected_members: selected,
        execution_plan: build_execution_plan(task, selected),
        risk_assessment: assess_risk(task, members),
        confidence: calculate_confidence(selected, required_caps),
        reasoning: "Matched capabilities: #{inspect(required_caps)}"
      }

      {:ok, decision}
    end
  end

  @spec assign_task(term(), term(), term()) :: term()
  def assign_task(task, members, :load_balanced) do
    # Select members with lowest current task load
    selected =
      members
      |> Enum.sort_by(& &1.tasks_completed, :asc)
      |> Enum.take(calculate_team_size(task))
      |> Enum.map(& &1.agent_id)

    decision = %{
      selected_members: selected,
      execution_plan: build_execution_plan(task, selected),
      risk_assessment: assess_risk(task, members),
      confidence: 0.6,
      reasoning: "Load balanced distribution"
    }

    {:ok, decision}
  end

  @spec assign_task(term(), term(), term()) :: term()
  def assign_task(task, members, :risk_based) do
    # Assess risk and select accordingly
    risk = assess_risk(task, members)

    selected =
      case risk.level do
        :high ->
          # High risk - select most experienced members
          members
          |> Enum.filter(&(&1.role in [:leader, :specialist]))
          |> Enum.take(calculate_team_size(task))
          |> Enum.map(& &1.agent_id)

        :medium ->
          # Medium risk - balanced selection
          members
          |> Enum.take(calculate_team_size(task))
          |> Enum.map(& &1.agent_id)

        :low ->
          # Low risk - any available members
          members
          |> Enum.shuffle()
          |> Enum.take(calculate_team_size(task))
          |> Enum.map(& &1.agent_id)
      end

    decision = %{
      selected_members: selected,
      execution_plan: build_execution_plan(task, selected),
      risk_assessment: risk,
      confidence: risk_to_confidence(risk.level),
      reasoning: "Risk-based selection for #{risk.level} risk task"
    }

    {:ok, decision}
  end

  @spec assign_task(term(), term(), term()) :: term()
  def assign_task(task, members, :voting) do
    # Simulate voting among leader/specialist members
    voters = Enum.filter(members, &(&1.role in [:leader, :specialist]))

    # Simple voting simulation - in reality would poll agents
    votes =
      Enum.map(voters, fn voter ->
        # Each voter ranks candidates
        candidates = Enum.filter(members, &(&1.agent_id != voter.agent_id))
        ranked = Enum.shuffle(candidates) |> Enum.take(3)
        %{voter: voter.agent_id, votes: Enum.map(ranked, & &1.agent_id)}
      end)

    # Tally votes
    selected = tally_votes(votes) |> Enum.take(calculate_team_size(task))

    decision = %{
      selected_members: selected,
      execution_plan: build_execution_plan(task, selected),
      risk_assessment: assess_risk(task, members),
      confidence: 0.8,
      reasoning: "Consensus voting with #{length(votes)} voters",
      voting_results: votes
    }

    {:ok, decision}
  end

  @spec assign_task(term(), term(), term()) :: term()
  def assign_task(task, members, :round_robin) do
    # Simple round-robin assignment
    selected =
      members
      |> Enum.take(calculate_team_size(task))
      |> Enum.map(& &1.agent_id)

    decision = %{
      selected_members: selected,
      execution_plan: build_execution_plan(task, selected),
      risk_assessment: assess_risk(task, members),
      confidence: 0.5,
      reasoning: "Round-robin assignment"
    }

    {:ok, decision}
  end

  ## Private Helpers

  defp extract_required_capabilities(task) do
    task.requirements
    |> Map.get("capabilities", [])
    |> Enum.map(&to_string/1)
  end

  defp has_required_capabilities?(member, required_caps) do
    member_caps = MapSet.new(member.capabilities)

    Enum.all?(required_caps, fn cap ->
      MapSet.member?(member_caps, cap)
    end)
  end

  defp calculate_team_size(task) do
    # Determine optimal team size based on task complexity
    case task.priority do
      :critical -> 3
      :high -> 2
      _ -> 1
    end
  end

  defp build_execution_plan(task, selected_members) do
    %{
      task_id: task.id,
      assigned_to: selected_members,
      estimated_duration_ms: task.estimated_duration_ms || :timer.hours(2),
      steps: generate_execution_steps(task),
      checkpoints: generate_checkpoints(task)
    }
  end

  defp generate_execution_steps(_task) do
    # Simplified - real implementation would analyze task and generate steps
    [
      %{step: 1, action: "Analyze requirements", duration_estimate: :timer.minutes(15)},
      %{step: 2, action: "Create implementation plan", duration_estimate: :timer.minutes(30)},
      %{step: 3, action: "Execute implementation", duration_estimate: :timer.hours(1)},
      %{step: 4, action: "Test and validate", duration_estimate: :timer.minutes(30)},
      %{step: 5, action: "Generate artifacts", duration_estimate: :timer.minutes(15)}
    ]
  end

  defp generate_checkpoints(_task) do
    [
      %{name: "Requirements analyzed", percentage: 20},
      %{name: "Plan approved", percentage: 40},
      %{name: "Implementation complete", percentage: 70},
      %{name: "Tests passing", percentage: 90},
      %{name: "Artifacts generated", percentage: 100}
    ]
  end

  defp assess_risk(task, _members) do
    # Simplified risk assessment
    risk_level =
      cond do
        task.priority == :critical -> :high
        task.priority == :high -> :medium
        true -> :low
      end

    %{
      level: risk_level,
      factors: [
        %{factor: "Priority", impact: task.priority},
        %{factor: "Complexity", impact: estimate_complexity(task)}
      ],
      mitigation: suggest_mitigation(risk_level)
    }
  end

  defp estimate_complexity(task) do
    # Estimate based on description length and requirements
    desc_length = String.length(task.description || "")

    cond do
      desc_length > 500 -> :high
      desc_length > 200 -> :medium
      true -> :low
    end
  end

  defp suggest_mitigation(:high), do: "Assign experienced members, increase monitoring"
  defp suggest_mitigation(:medium), do: "Regular checkpoints, pair programming"
  defp suggest_mitigation(:low), do: "Standard oversight"

  defp calculate_confidence(selected_members, required_caps) do
    # Higher confidence if all required capabilities covered
    if Enum.empty?(required_caps) do
      0.5
    else
      # Simplified - would check actual capability coverage
      min(0.9, 0.5 + length(selected_members) * 0.1)
    end
  end

  defp risk_to_confidence(:high), do: 0.95
  defp risk_to_confidence(:medium), do: 0.75
  defp risk_to_confidence(:low), do: 0.6

  defp tally_votes(votes) do
    # Count votes for each candidate
    votes
    |> Enum.flat_map(& &1.votes)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_candidate, count} -> count end, :desc)
    |> Enum.map(fn {candidate, _count} -> candidate end)
  end
end
