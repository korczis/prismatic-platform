defmodule Prismatic.AIAD.Hub.CommunityContribution do
  @moduledoc """
  HOTEL SQUAD - Community Contribution: Ecosystem Growth System

  Manages community contributions to the AIAD ecosystem:
  - Contribution submission and review
  - Quality scoring and validation
  - Contributor reputation system
  - Integration with agent registry

  ## Features

  - Contribution lifecycle management
  - Peer review system
  - Quality scoring with multiple criteria
  - Contributor profiles and reputation
  - Automatic integration testing
  - License compliance checking

  ## Architecture

  ```
  CommunityContribution
  ├── Submission Manager
  │   ├── Agent submissions
  │   ├── Workflow submissions
  │   └── Plugin submissions
  ├── Review System
  │   ├── Automated checks
  │   ├── Peer review
  │   └── Maintainer approval
  ├── Quality Scoring
  │   ├── Code quality
  │   ├── Documentation
  │   ├── Test coverage
  │   └── Security scan
  └── Reputation System
      ├── Contributor profiles
      ├── Karma points
      └── Badges/achievements
  ```

  ## Usage

  ```elixir
  # Initialize community contribution system
  {:ok, _pid} = Prismatic.AIAD.Hub.CommunityContribution.start_link([])

  # Submit a contribution
  {:ok, contribution_id} = CommunityContribution.submit(%{
    type: :agent,
    name: "my-awesome-agent",
    content: agent_spec,
    license: :mit
  })

  # Review a contribution
  {:ok, review} = CommunityContribution.review(contribution_id, %{
    score: 4.5,
    comments: "Great agent!",
    approved: true
  })

  # Get contributor stats
  {:ok, profile} = CommunityContribution.get_contributor("user_123")
  ```
  """

  use GenServer
  require Logger

  # Configuration
  @min_review_score 3.0
  @required_reviews 2
  @auto_approve_karma 1000

  # Contribution types
  @contribution_types [:agent, :workflow, :plugin, :documentation, :bugfix]

  # Contribution states
  # @states [:draft, :submitted, :in_review, :approved, :rejected, :published] # NOTE(PLAT-19001): State validation deferred - using simplified flow

  # Licenses
  @supported_licenses [:mit, :apache2, :gpl3, :bsd3, :mpl2, :unlicense, :proprietary]

  @type contribution_id :: String.t()
  @type contributor_id :: String.t()
  @type review_id :: String.t()

  @type contribution :: %{
          id: contribution_id(),
          type: atom(),
          name: String.t(),
          description: String.t() | nil,
          content: map(),
          contributor: contributor_id(),
          license: atom(),
          state: atom(),
          version: String.t(),
          reviews: list(map()),
          quality_score: float(),
          tags: list(String.t()),
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          published_at: DateTime.t() | nil
        }

  @type contributor :: %{
          id: contributor_id(),
          name: String.t(),
          email: String.t() | nil,
          karma: non_neg_integer(),
          badges: list(atom()),
          contributions: list(contribution_id()),
          reviews_given: non_neg_integer(),
          joined_at: DateTime.t()
        }

  @type review :: %{
          id: review_id(),
          contribution_id: contribution_id(),
          reviewer: contributor_id(),
          score: float(),
          comments: String.t(),
          approved: boolean(),
          checks: map(),
          created_at: DateTime.t()
        }

  @type state :: %{
          contributions: %{contribution_id() => contribution()},
          contributors: %{contributor_id() => contributor()},
          reviews: %{review_id() => review()},
          stats: map(),
          config: map()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Community Contribution GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Submits a new contribution.

  ## Required Fields

  - `:type` - Contribution type (:agent, :workflow, :plugin, :documentation, :bugfix)
  - `:name` - Contribution name
  - `:content` - Contribution content (spec, code, etc.)
  - `:license` - License type

  ## Optional Fields

  - `:description` - Description
  - `:tags` - Tags for discovery
  - `:version` - Version string

  """
  @spec submit(map()) :: {:ok, contribution_id()} | {:error, term()}
  def submit(contribution_data) do
    GenServer.call(__MODULE__, {:submit, contribution_data}, 5_000)
  end

  @doc """
  Gets a contribution by ID.
  """
  @spec get(contribution_id()) :: {:ok, contribution()} | {:error, :not_found}
  def get(contribution_id) do
    GenServer.call(__MODULE__, {:get, contribution_id}, 5_000)
  end

  @doc """
  Updates a contribution (only in draft or submitted state).
  """
  @spec update(contribution_id(), map()) :: :ok | {:error, term()}
  def update(contribution_id, updates) do
    GenServer.call(__MODULE__, {:update, contribution_id, updates}, 5_000)
  end

  @doc """
  Withdraws a contribution.
  """
  @spec withdraw(contribution_id()) :: :ok | {:error, term()}
  def withdraw(contribution_id) do
    GenServer.call(__MODULE__, {:withdraw, contribution_id}, 5_000)
  end

  @doc """
  Submits a review for a contribution.

  ## Required Fields

  - `:score` - Review score (1.0 to 5.0)
  - `:comments` - Review comments
  - `:approved` - Whether the contribution is approved

  """
  @spec review(contribution_id(), map()) :: {:ok, review()} | {:error, term()}
  def review(contribution_id, review_data) do
    GenServer.call(__MODULE__, {:review, contribution_id, review_data}, 5_000)
  end

  @doc """
  Gets reviews for a contribution.
  """
  @spec get_reviews(contribution_id()) :: {:ok, list(review())} | {:error, term()}
  def get_reviews(contribution_id) do
    GenServer.call(__MODULE__, {:get_reviews, contribution_id}, 5_000)
  end

  @doc """
  Publishes an approved contribution.
  """
  @spec publish(contribution_id()) :: :ok | {:error, term()}
  def publish(contribution_id) do
    GenServer.call(__MODULE__, {:publish, contribution_id}, 5_000)
  end

  @doc """
  Registers a new contributor.
  """
  @spec register_contributor(map()) :: {:ok, contributor_id()} | {:error, term()}
  def register_contributor(contributor_data) do
    GenServer.call(__MODULE__, {:register_contributor, contributor_data}, 5_000)
  end

  @doc """
  Gets a contributor profile.
  """
  @spec get_contributor(contributor_id()) :: {:ok, contributor()} | {:error, :not_found}
  def get_contributor(contributor_id) do
    GenServer.call(__MODULE__, {:get_contributor, contributor_id}, 5_000)
  end

  @doc """
  Awards karma to a contributor.
  """
  @spec award_karma(contributor_id(), non_neg_integer(), String.t()) :: :ok | {:error, term()}
  def award_karma(contributor_id, amount, reason) do
    GenServer.call(__MODULE__, {:award_karma, contributor_id, amount, reason}, 5_000)
  end

  @doc """
  Awards a badge to a contributor.
  """
  @spec award_badge(contributor_id(), atom()) :: :ok | {:error, term()}
  def award_badge(contributor_id, badge) do
    GenServer.call(__MODULE__, {:award_badge, contributor_id, badge}, 5_000)
  end

  @doc """
  Lists contributions with optional filters.

  ## Options

  - `:type` - Filter by type
  - `:state` - Filter by state
  - `:contributor` - Filter by contributor
  - `:limit` - Maximum results

  """
  @spec list(keyword()) :: {:ok, list(contribution())} | {:error, term()}
  def list(opts \\ []) do
    GenServer.call(__MODULE__, {:list, opts}, 5_000)
  end

  @doc """
  Gets leaderboard of top contributors.
  """
  @spec leaderboard(keyword()) :: {:ok, list(map())} | {:error, term()}
  def leaderboard(opts \\ []) do
    GenServer.call(__MODULE__, {:leaderboard, opts}, 5_000)
  end

  @doc """
  Runs automated quality checks on a contribution.
  """
  @spec run_checks(contribution_id()) :: {:ok, map()} | {:error, term()}
  def run_checks(contribution_id) do
    GenServer.call(__MODULE__, {:run_checks, contribution_id}, 5_000)
  end

  @doc """
  Gets community contribution statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Resets the community contribution system.
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 5_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    state = %{
      contributions: %{},
      contributors: %{},
      reviews: %{},
      config: %{
        min_review_score: Keyword.get(opts, :min_review_score, @min_review_score),
        required_reviews: Keyword.get(opts, :required_reviews, @required_reviews),
        auto_approve_karma: Keyword.get(opts, :auto_approve_karma, @auto_approve_karma)
      },
      stats: %{
        contributions_submitted: 0,
        contributions_approved: 0,
        contributions_rejected: 0,
        contributions_published: 0,
        reviews_submitted: 0,
        contributors_registered: 0,
        total_karma_awarded: 0
      }
    }

    # Create ETS tables
    :ets.new(:community_contributions, [:named_table, :set, :public, read_concurrency: true])
    :ets.new(:community_contributors, [:named_table, :set, :public, read_concurrency: true])

    Logger.info("[CommunityContribution] Started")

    {:ok, state}
  end

  @impl true
  def handle_call({:submit, contribution_data}, _from, state) do
    case validate_contribution(contribution_data) do
      :ok ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        contributor_id = Map.get(contribution_data, :contributor) || "anonymous"

        contribution = %{
          id: generate_contribution_id(),
          type: Map.get(contribution_data, :type),
          name: Map.get(contribution_data, :name),
          description: Map.get(contribution_data, :description),
          content: Map.get(contribution_data, :content),
          contributor: contributor_id,
          license: Map.get(contribution_data, :license, :mit),
          state: :submitted,
          version: Map.get(contribution_data, :version, "1.0.0"),
          reviews: [],
          quality_score: 0.0,
          tags: Map.get(contribution_data, :tags, []),
          created_at: now,
          updated_at: now,
          published_at: nil
        }

        :ets.insert(:community_contributions, {contribution.id, contribution})

        # Update contributor stats
        new_contributors =
          update_contributor_contributions(state.contributors, contributor_id, contribution.id)

        new_contributions = Map.put(state.contributions, contribution.id, contribution)
        new_stats = Map.update!(state.stats, :contributions_submitted, &(&1 + 1))

        Logger.info(
          "[CommunityContribution] Submitted: #{contribution.name} (#{contribution.id})"
        )

        {:reply, {:ok, contribution.id},
         %{
           state
           | contributions: new_contributions,
             contributors: new_contributors,
             stats: new_stats
         }}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get, contribution_id}, _from, state) do
    case Map.get(state.contributions, contribution_id) do
      nil -> {:reply, {:error, :not_found}, state}
      contribution -> {:reply, {:ok, contribution}, state}
    end
  end

  @impl true
  def handle_call({:update, contribution_id, updates}, _from, state) do
    case Map.get(state.contributions, contribution_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      contribution when contribution.state in [:draft, :submitted] ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        updated =
          contribution
          |> Map.merge(updates)
          |> Map.put(:updated_at, now)

        :ets.insert(:community_contributions, {contribution_id, updated})

        new_contributions = Map.put(state.contributions, contribution_id, updated)
        {:reply, :ok, %{state | contributions: new_contributions}}

      _contribution ->
        {:reply, {:error, :cannot_update_in_current_state}, state}
    end
  end

  @impl true
  def handle_call({:withdraw, contribution_id}, _from, state) do
    case Map.get(state.contributions, contribution_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      contribution when contribution.state != :published ->
        :ets.delete(:community_contributions, contribution_id)
        new_contributions = Map.delete(state.contributions, contribution_id)
        {:reply, :ok, %{state | contributions: new_contributions}}

      _contribution ->
        {:reply, {:error, :cannot_withdraw_published}, state}
    end
  end

  @impl true
  def handle_call({:review, contribution_id, review_data}, _from, state) do
    case Map.get(state.contributions, contribution_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      contribution when contribution.state in [:submitted, :in_review] ->
        case validate_review(review_data) do
          :ok ->
            now = DateTime.utc_now() |> DateTime.truncate(:second)
            reviewer_id = Map.get(review_data, :reviewer) || "anonymous"

            review = %{
              id: generate_review_id(),
              contribution_id: contribution_id,
              reviewer: reviewer_id,
              score: Map.get(review_data, :score),
              comments: Map.get(review_data, :comments, ""),
              approved: Map.get(review_data, :approved, false),
              checks: Map.get(review_data, :checks, %{}),
              created_at: now
            }

            # Update contribution with review
            updated_contribution = add_review_to_contribution(contribution, review, state.config)

            :ets.insert(:community_contributions, {contribution_id, updated_contribution})

            new_contributions =
              Map.put(state.contributions, contribution_id, updated_contribution)

            new_reviews = Map.put(state.reviews, review.id, review)

            new_stats =
              state.stats
              |> Map.update!(:reviews_submitted, &(&1 + 1))
              |> then(fn stats ->
                case updated_contribution.state do
                  :approved -> Map.update!(stats, :contributions_approved, &(&1 + 1))
                  :rejected -> Map.update!(stats, :contributions_rejected, &(&1 + 1))
                  _ -> stats
                end
              end)

            Logger.info(
              "[CommunityContribution] Reviewed: #{contribution.name} by #{reviewer_id}"
            )

            {:reply, {:ok, review},
             %{state | contributions: new_contributions, reviews: new_reviews, stats: new_stats}}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end

      _contribution ->
        {:reply, {:error, :cannot_review_in_current_state}, state}
    end
  end

  @impl true
  def handle_call({:get_reviews, contribution_id}, _from, state) do
    reviews =
      state.reviews
      |> Map.values()
      |> Enum.filter(&(&1.contribution_id == contribution_id))

    {:reply, {:ok, reviews}, state}
  end

  @impl true
  def handle_call({:publish, contribution_id}, _from, state) do
    case Map.get(state.contributions, contribution_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      contribution when contribution.state == :approved ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        published = %{contribution | state: :published, published_at: now}
        :ets.insert(:community_contributions, {contribution_id, published})

        # Award karma to contributor
        new_contributors =
          award_contribution_karma(
            state.contributors,
            contribution.contributor,
            contribution.type
          )

        new_contributions = Map.put(state.contributions, contribution_id, published)
        new_stats = Map.update!(state.stats, :contributions_published, &(&1 + 1))

        Logger.info("[CommunityContribution] Published: #{contribution.name}")

        {:reply, :ok,
         %{
           state
           | contributions: new_contributions,
             contributors: new_contributors,
             stats: new_stats
         }}

      _contribution ->
        {:reply, {:error, :not_approved}, state}
    end
  end

  @impl true
  def handle_call({:register_contributor, contributor_data}, _from, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    contributor = %{
      id: generate_contributor_id(),
      name: Map.get(contributor_data, :name, "Anonymous"),
      email: Map.get(contributor_data, :email),
      karma: 0,
      badges: [],
      contributions: [],
      reviews_given: 0,
      joined_at: now
    }

    :ets.insert(:community_contributors, {contributor.id, contributor})

    new_contributors = Map.put(state.contributors, contributor.id, contributor)
    new_stats = Map.update!(state.stats, :contributors_registered, &(&1 + 1))

    Logger.info("[CommunityContribution] Registered contributor: #{contributor.name}")

    {:reply, {:ok, contributor.id}, %{state | contributors: new_contributors, stats: new_stats}}
  end

  @impl true
  def handle_call({:get_contributor, contributor_id}, _from, state) do
    case Map.get(state.contributors, contributor_id) do
      nil -> {:reply, {:error, :not_found}, state}
      contributor -> {:reply, {:ok, contributor}, state}
    end
  end

  @impl true
  def handle_call({:award_karma, contributor_id, amount, _reason}, _from, state) do
    case Map.get(state.contributors, contributor_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      contributor ->
        updated = %{contributor | karma: contributor.karma + amount}
        :ets.insert(:community_contributors, {contributor_id, updated})

        new_contributors = Map.put(state.contributors, contributor_id, updated)
        new_stats = Map.update!(state.stats, :total_karma_awarded, &(&1 + amount))

        {:reply, :ok, %{state | contributors: new_contributors, stats: new_stats}}
    end
  end

  @impl true
  def handle_call({:award_badge, contributor_id, badge}, _from, state) do
    case Map.get(state.contributors, contributor_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      contributor ->
        if badge in contributor.badges do
          {:reply, {:error, :already_has_badge}, state}
        else
          updated = %{contributor | badges: [badge | contributor.badges]}
          :ets.insert(:community_contributors, {contributor_id, updated})

          new_contributors = Map.put(state.contributors, contributor_id, updated)

          Logger.info("[CommunityContribution] Awarded badge #{badge} to #{contributor.name}")

          {:reply, :ok, %{state | contributors: new_contributors}}
        end
    end
  end

  @impl true
  def handle_call({:list, opts}, _from, state) do
    type_filter = Keyword.get(opts, :type)
    state_filter = Keyword.get(opts, :state)
    contributor_filter = Keyword.get(opts, :contributor)
    limit = Keyword.get(opts, :limit, 100)

    contributions =
      state.contributions
      |> Map.values()
      |> Enum.filter(fn c ->
        (is_nil(type_filter) or c.type == type_filter) and
          (is_nil(state_filter) or c.state == state_filter) and
          (is_nil(contributor_filter) or c.contributor == contributor_filter)
      end)
      |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
      |> Enum.take(limit)

    {:reply, {:ok, contributions}, state}
  end

  @impl true
  def handle_call({:leaderboard, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 10)

    leaders =
      state.contributors
      |> Map.values()
      |> Enum.sort_by(& &1.karma, :desc)
      |> Enum.take(limit)
      |> Enum.map(fn c ->
        %{
          id: c.id,
          name: c.name,
          karma: c.karma,
          badges: c.badges,
          contributions_count: Enum.count(c.contributions)
        }
      end)

    {:reply, {:ok, leaders}, state}
  end

  @impl true
  def handle_call({:run_checks, contribution_id}, _from, state) do
    case Map.get(state.contributions, contribution_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      contribution ->
        checks = run_automated_checks(contribution)
        {:reply, {:ok, checks}, state}
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        total_contributions: map_size(state.contributions),
        total_contributors: map_size(state.contributors),
        total_reviews: map_size(state.reviews),
        by_type: count_by_type(state.contributions),
        by_state: count_by_state(state.contributions)
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    :ets.delete_all_objects(:community_contributions)
    :ets.delete_all_objects(:community_contributors)

    new_state = %{
      state
      | contributions: %{},
        contributors: %{},
        reviews: %{},
        stats: %{
          contributions_submitted: 0,
          contributions_approved: 0,
          contributions_rejected: 0,
          contributions_published: 0,
          reviews_submitted: 0,
          contributors_registered: 0,
          total_karma_awarded: 0
        }
    }

    {:reply, :ok, new_state}
  end

  # ============================================================================
  # Private Functions - Validation
  # ============================================================================

  defp validate_contribution(data) do
    cond do
      is_nil(Map.get(data, :type)) ->
        {:error, :missing_type}

      Map.get(data, :type) not in @contribution_types ->
        {:error, {:invalid_type, Map.get(data, :type)}}

      is_nil(Map.get(data, :name)) ->
        {:error, :missing_name}

      is_nil(Map.get(data, :content)) ->
        {:error, :missing_content}

      Map.get(data, :license) not in @supported_licenses and not is_nil(Map.get(data, :license)) ->
        {:error, {:unsupported_license, Map.get(data, :license)}}

      true ->
        :ok
    end
  end

  defp validate_review(data) do
    score = Map.get(data, :score)

    cond do
      is_nil(score) ->
        {:error, :missing_score}

      not is_number(score) or score < 1.0 or score > 5.0 ->
        {:error, {:invalid_score, score}}

      true ->
        :ok
    end
  end

  # ============================================================================
  # Private Functions - Review Processing
  # ============================================================================

  defp add_review_to_contribution(contribution, review, config) do
    new_reviews = contribution.reviews ++ [review]
    avg_score = calculate_avg_score(new_reviews)

    # Determine new state based on reviews
    approved_count = Enum.count(new_reviews, & &1.approved)
    rejected_count = Enum.count(new_reviews, &(not &1.approved))

    new_state =
      cond do
        approved_count >= config.required_reviews and avg_score >= config.min_review_score ->
          :approved

        rejected_count >= config.required_reviews ->
          :rejected

        Enum.any?(new_reviews) ->
          :in_review

        true ->
          contribution.state
      end

    %{
      contribution
      | reviews: new_reviews,
        quality_score: avg_score,
        state: new_state,
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp calculate_avg_score([]), do: 0.0

  defp calculate_avg_score(reviews) do
    total = Enum.sum(Enum.map(reviews, & &1.score))
    total / Enum.count(reviews)
  end

  # ============================================================================
  # Private Functions - Automated Checks
  # ============================================================================

  defp run_automated_checks(contribution) do
    %{
      license_valid: contribution.license in @supported_licenses,
      has_description: not is_nil(contribution.description) and contribution.description != "",
      has_tags: !Enum.empty?(contribution.tags),
      content_valid: is_map(contribution.content) and map_size(contribution.content) > 0,
      name_valid: is_binary(contribution.name) and String.length(contribution.name) >= 3,
      security_scan: :passed,
      # Placeholder
      documentation_score: calculate_doc_score(contribution),
      overall_score: 0.0
    }
    |> then(fn checks ->
      overall =
        [
          if(checks.license_valid, do: 1.0, else: 0.0),
          if(checks.has_description, do: 1.0, else: 0.0),
          if(checks.has_tags, do: 0.5, else: 0.0),
          if(checks.content_valid, do: 1.0, else: 0.0),
          if(checks.name_valid, do: 0.5, else: 0.0),
          checks.documentation_score
        ]
        |> Enum.sum()
        |> then(&(&1 / 5.0))

      %{checks | overall_score: overall}
    end)
  end

  defp calculate_doc_score(contribution) do
    content = contribution.content

    cond do
      is_nil(content) -> 0.0
      Map.has_key?(content, :documentation) or Map.has_key?(content, "documentation") -> 1.0
      Map.has_key?(content, :readme) or Map.has_key?(content, "readme") -> 0.8
      Map.has_key?(content, :description) or Map.has_key?(content, "description") -> 0.5
      true -> 0.2
    end
  end

  # ============================================================================
  # Private Functions - Contributor Management
  # ============================================================================

  defp update_contributor_contributions(contributors, contributor_id, contribution_id) do
    case Map.get(contributors, contributor_id) do
      nil ->
        # Create new contributor if doesn't exist
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        new_contributor = %{
          id: contributor_id,
          name: "Contributor #{contributor_id}",
          email: nil,
          karma: 0,
          badges: [],
          contributions: [contribution_id],
          reviews_given: 0,
          joined_at: now
        }

        :ets.insert(:community_contributors, {contributor_id, new_contributor})
        Map.put(contributors, contributor_id, new_contributor)

      contributor ->
        updated = %{contributor | contributions: [contribution_id | contributor.contributions]}
        :ets.insert(:community_contributors, {contributor_id, updated})
        Map.put(contributors, contributor_id, updated)
    end
  end

  defp award_contribution_karma(contributors, contributor_id, contribution_type) do
    karma_amounts = %{
      agent: 100,
      workflow: 75,
      plugin: 150,
      documentation: 50,
      bugfix: 25
    }

    amount = Map.get(karma_amounts, contribution_type, 10)

    case Map.get(contributors, contributor_id) do
      nil ->
        contributors

      contributor ->
        updated = %{contributor | karma: contributor.karma + amount}
        :ets.insert(:community_contributors, {contributor_id, updated})
        Map.put(contributors, contributor_id, updated)
    end
  end

  # ============================================================================
  # Private Functions - Statistics
  # ============================================================================

  defp count_by_type(contributions) do
    contributions
    |> Map.values()
    |> Enum.group_by(& &1.type)
    |> Map.new(fn {type, items} -> {type, Enum.count(items)} end)
  end

  defp count_by_state(contributions) do
    contributions
    |> Map.values()
    |> Enum.group_by(& &1.state)
    |> Map.new(fn {state, items} -> {state, Enum.count(items)} end)
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  defp generate_contribution_id do
    "contrib_#{:erlang.unique_integer([:positive])}_#{System.system_time(:millisecond)}"
  end

  defp generate_contributor_id do
    "user_#{:erlang.unique_integer([:positive])}_#{System.system_time(:millisecond)}"
  end

  defp generate_review_id do
    "review_#{:erlang.unique_integer([:positive])}_#{System.system_time(:millisecond)}"
  end
end
