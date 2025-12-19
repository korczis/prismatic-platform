defmodule HawkeyeTest.Types do
  @moduledoc """
  Shared type definitions for HAWKEYE testing framework.
  """

  defmodule Company do
    @moduledoc """
    Represents a company in the test dataset.
    """

    @type size_category :: :startup | :smb | :mid_market | :enterprise

    @type t :: %__MODULE__{
            # Identity
            name: String.t(),
            legal_name: String.t() | nil,
            domain: String.t(),
            ico: String.t() | nil,
            # ICO (Czech) or equivalent tax ID

            # Classification
            industry: String.t(),
            size: size_category(),
            employee_count: integer() | nil,

            # Location
            city: String.t(),
            country: String.t(),
            country_code: String.t(),
            # ISO 3166-1 alpha-2
            latitude: float() | nil,
            longitude: float() | nil,
            timezone: String.t(),

            # Technology
            tech_stack: [String.t()],
            website_platform: String.t() | nil,

            # Metadata
            region_code: String.t(),
            # Which region provider this came from
            data_source: String.t() | nil # e.g., "justice.cz", "SEC"
          }

    defstruct [
      :name,
      :legal_name,
      :domain,
      :ico,
      :industry,
      :size,
      :employee_count,
      :city,
      :country,
      :country_code,
      :latitude,
      :longitude,
      :timezone,
      :tech_stack,
      :website_platform,
      :region_code,
      :data_source
    ]
  end

  defmodule Person do
    @moduledoc """
    Represents a person in the test dataset.
    """

    @type gender :: :male | :female | :other

    @type t :: %__MODULE__{
            # Identity
            first_name: String.t(),
            last_name: String.t(),
            full_name: String.t(),
            email: String.t() | nil,

            # Professional
            title: String.t() | nil,
            seniority: :c_level | :vp | :director | :manager | :senior | :mid | :junior | nil,
            department:
              :executive | :engineering | :product | :sales | :marketing | :operations | :other
              | nil,
            decision_maker?: boolean(),

            # Demographics
            gender: gender(),
            age_range: {integer(), integer()} | nil,

            # Localization
            locale: String.t(),
            # e.g., "cs", "en"
            region_code: String.t(),

            # Social
            linkedin_url: String.t() | nil,
            twitter_handle: String.t() | nil,

            # Testing metadata
            expected_confidence: float() | nil # What confidence HAWKEYE should achieve
          }

    defstruct [
      :first_name,
      :last_name,
      :full_name,
      :email,
      :title,
      :seniority,
      :department,
      :decision_maker?,
      :gender,
      :age_range,
      :locale,
      :region_code,
      :linkedin_url,
      :twitter_handle,
      :expected_confidence
    ]
  end

  defmodule IPRange do
    @moduledoc """
    Represents an IP address range (CIDR block).
    """

    @type t :: %__MODULE__{
            cidr: String.t(),
            # e.g., "185.225.16.0/22"
            asn: String.t() | nil,
            # Autonomous System Number
            org: String.t() | nil,
            # Organization name
            type: :corporate | :datacenter | :residential | :mobile | :vpn | :hosting,
            country_code: String.t() | nil,
            region: String.t() | nil
          }

    defstruct [:cidr, :asn, :org, :type, :country_code, :region]
  end

  defmodule ISP do
    @moduledoc """
    Represents an Internet Service Provider.
    """

    @type isp_type :: :residential | :mobile | :business | :datacenter

    @type t :: %__MODULE__{
            name: String.t(),
            type: isp_type(),
            asn: String.t() | nil,
            country_code: String.t(),
            ip_ranges: [IPRange.t()],
            market_share: float() | nil # 0.0 - 1.0
          }

    defstruct [:name, :type, :asn, :country_code, :ip_ranges, :market_share]
  end

  defmodule VisitorJourney do
    @moduledoc """
    Represents a simulated visitor browsing session.
    """

    @type page_view :: {path :: String.t(), duration_seconds :: integer()}

    @type journey_type ::
            :high_intent
            | :evaluation
            | :technical_research
            | :casual_browse
            | :job_seeker
            | :quick_check
            | :bot_traffic

    @type entry_source :: :organic | :direct | :referral | :social | :paid

    @type t :: %__MODULE__{
            session_id: String.t(),

            # Visitor identity (for testing)
            person: Person.t(),
            company: Company.t(),

            # Network
            ip_address: String.t(),
            user_agent: String.t(),
            accept_language: String.t(),

            # Journey
            journey_type: journey_type(),
            entry_source: entry_source(),
            entry_url: String.t(),
            referrer: String.t() | nil,

            # Page views: [{path, duration_seconds}, ...]
            page_views: [page_view()],

            # Timing
            started_at: DateTime.t(),
            day_of_week: 1..7,
            # 1=Monday
            hour_of_day: 0..23,
            timezone: String.t(),

            # Engagement
            scroll_depth: float(),
            # 0.0 - 1.0
            clicks: integer(),
            form_interactions: boolean(),

            # Expected result (for validation)
            expected_confidence: float(),
            expected_status: :gray | :yellow | :green
          }

    defstruct [
      :session_id,
      :person,
      :company,
      :ip_address,
      :user_agent,
      :accept_language,
      :journey_type,
      :entry_source,
      :entry_url,
      :referrer,
      :page_views,
      :started_at,
      :day_of_week,
      :hour_of_day,
      :timezone,
      :scroll_depth,
      :clicks,
      :form_interactions,
      :expected_confidence,
      :expected_status
    ]
  end

  defmodule TestScenario do
    @moduledoc """
    Represents a complete test scenario with expected outcomes.
    """

    @type t :: %__MODULE__{
            name: String.t(),
            description: String.t(),
            region_code: String.t(),

            # Test data
            company: Company.t(),
            person: Person.t(),
            journey: VisitorJourney.t(),

            # Expected outcomes
            expected_company_match: boolean(),
            expected_person_match: boolean(),
            expected_confidence: float(),
            expected_status: :gray | :yellow | :green,

            # Assertions
            assertions: [
              {:company_name, String.t()}
              | {:person_title, String.t()}
              | {:confidence_above, float()}
              | {:status, atom()}
            ],

            # Metadata
            tags: [String.t()],
            priority: :low | :medium | :high | :critical
          }

    defstruct [
      :name,
      :description,
      :region_code,
      :company,
      :person,
      :journey,
      :expected_company_match,
      :expected_person_match,
      :expected_confidence,
      :expected_status,
      :assertions,
      :tags,
      :priority
    ]
  end
end
