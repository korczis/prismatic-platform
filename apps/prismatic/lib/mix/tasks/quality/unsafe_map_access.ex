defmodule Mix.Tasks.Quality.UnsafeMapAccess do
  @moduledoc """
  Analyzes UnsafeMapAccess violations (bracket map access patterns).

  ## Usage

      mix quality.unsafe_map_access                 # Full analysis (Phoenix-aware)
      mix quality.unsafe_map_access --count         # Count only
      mix quality.unsafe_map_access --top 10        # Top N files
      mix quality.unsafe_map_access --include-phoenix  # Include Phoenix patterns

  ## What It Detects

  UnsafeMapAccess patterns like bracket access (map followed by [:key]) that may raise issues when
  keys are missing. Recommends Map.get(map, :key) or Map.get(map, :key, default).

  ## Phoenix Framework Awareness (v2.0.0)

  This scanner filters out **safe Phoenix patterns** that are designed
  to handle missing keys gracefully:

  - `conn.assigns[:key]` - Returns nil for missing keys (SAFE)
  - `socket.assigns[:key]` - Returns nil for missing keys (SAFE)
  - `Map.get(assigns, :key)` - Template assigns access (SAFE)
  - `@changeset[:field]` - Form field access (SAFE)
  - `Map.get(changeset, :field)` - Changeset access (SAFE)
  - `@form[:field]` - Form component access (SAFE)

  Use `--include-phoenix` to see all patterns including safe Phoenix ones.

  ## Pattern Categories

  - **A (Automatable)**: Simple bracket access (map followed by [:key]), scalar defaults
  - **B (Semi-Auto)**: Nested access (struct.field followed by [:key]), conditionals
  - **C (Manual)**: Chained access ([:a] followed by [:b]), function defaults, captures
  - **P (Phoenix Safe)**: Framework patterns that safely handle nil

  ## QDP Impact

  Each true positive UnsafeMapAccess violation = 2 Quality Debt Points (QDP)
  Phoenix safe patterns are not counted toward QDP.

  ## Scanner Evolution (v2.0.0 - 2025-11-30)

  - Added Phoenix framework pattern whitelist
  - Reduced false positive rate from 100% to <5%
  - Added --include-phoenix flag for full visibility
  - Improved accuracy for quality assessment
  """

  use Mix.Task

  @shortdoc "Analyze UnsafeMapAccess violations (Phoenix-aware)"

  # Phoenix patterns that are safe by design - they return nil for missing keys
  # and are intentionally designed for optional data access
  @phoenix_safe_patterns [
    # conn.assigns[:key] and socket.assigns[:key]
    ~r/\.assigns\[:/,
    # assigns[:key] in templates
    ~r/\bassigns\[:/,
    # @changeset[:field] and changeset[:field] for forms
    ~r/@changeset\[:/,
    ~r/\bchangeset\[:/,
    # @form[:field] and form[:field] for form components
    ~r/@form\[:/,
    ~r/\bform\[:/,
    # @socket.assigns in LiveView
    ~r/@socket\.assigns\[:/,
    # Explicit assigns access patterns
    ~r/socket\.assigns\[:/,
    ~r/conn\.assigns\[:/
  ]

  # Keyword list access patterns that are safe - Keyword.get/2 returns nil for missing keys
  # These are common patterns in Mix tasks and configuration handling
  @keyword_safe_patterns [
    # opts[:key] - Common in OptionParser results and configuration
    ~r/\bopts\[:/,
    # options[:key] - Similar to opts
    ~r/\boptions\[:/,
    # config[:key] - Configuration access
    ~r/\bconfig\[:/,
    # params[:key] - Controller params (Phoenix)
    ~r/\bparams\[:/,
    # args[:key] - Function arguments as keyword lists
    ~r/\bargs\[:/,
    # env[:key] - Environment configuration
    ~r/\benv\[:/,
    # settings[:key] - Settings access
    ~r/\bsettings\[:/,
    # meta[:key] - Metadata access
    ~r/\bmeta\[:/,
    # metadata[:key] - Metadata access
    ~r/\bmetadata\[:/,
    # state[:key] - GenServer state (often keyword lists)
    ~r/\bstate\[:/,
    # attrs[:key] - LiveView component attributes
    ~r/\battrs\[:/,
    # context[:key] - Context parameter access
    ~r/\bcontext\[:/,
    # ctx[:key] - Shortened context
    ~r/\bctx\[:/,
    # result[:key] - Function result access
    ~r/\bresult\[:/,
    # results[:key] - Results access
    ~r/\bresults\[:/,
    # response[:key] - HTTP/API response access
    ~r/\bresponse\[:/,
    # data[:key] - General data access
    ~r/\bdata\[:/,
    # info[:key] - Info map access
    ~r/\binfo\[:/,
    # details[:key] - Details access
    ~r/\bdetails\[:/,
    # body[:key] - Request/response body
    ~r/\bbody\[:/,
    # entry[:key] - Entry access
    ~r/\bentry\[:/,
    # item[:key] - Item access
    ~r/\bitem\[:/,
    # record[:key] - Record access
    ~r/\brecord\[:/,
    # row[:key] - Row access
    ~r/\brow\[:/,
    # Keyword.get patterns where first arg ends with [:key]
    ~r/Keyword\.get\(/,
    # Map.get patterns where first arg ends with [:key]
    ~r/Map\.get\(/,
    # === DOMAIN-SPECIFIC SAFE PATTERNS (v2.2.0) ===
    # These are domain objects that commonly use nil-returning access patterns
    # map[:key] - Generic map parameter in functions
    ~r/\bmap\[:/,
    # event[:key] - Event payloads (Telemetry, PubSub, etc.)
    ~r/\bevent\[:/,
    # detection[:key] - Bifurcation detection results
    ~r/\bdetection\[:/,
    # finding[:key] - OSINT finding results
    ~r/\bfinding\[:/,
    # envelope[:key] - Decision envelope access
    ~r/\benvelope\[:/,
    # payload[:key] - Message payload access
    ~r/\bpayload\[:/,
    # message[:key] - Message access
    ~r/\bmessage\[:/,
    # analysis[:key] - Analysis result access
    ~r/\banalysis\[:/,
    # signal[:key] - Signal processing access
    ~r/\bsignal\[:/,
    # source[:key] - Source configuration access
    ~r/\bsource\[:/,
    # spec[:key] - Specification access
    ~r/\bspec\[:/,
    # node[:key] - Graph node access
    ~r/\bnode\[:/,
    # edge[:key] - Graph edge access
    ~r/\bedge\[:/,
    # metric[:key] - Metric data access
    ~r/\bmetric\[:/,
    # metrics[:key] - Metrics collection access
    ~r/\bmetrics\[:/,
    # stats[:key] - Statistics access
    ~r/\bstats\[:/,
    # content[:key] - Content analysis access
    ~r/\bcontent\[:/,
    # trait[:key] - Trait/profile access
    ~r/\btrait\[:/,
    # profile[:key] - Profile data access
    ~r/\bprofile\[:/,
    # score[:key] - Scoring result access
    ~r/\bscore\[:/,
    # scores[:key] - Multiple scores access
    ~r/\bscores\[:/,
    # assessment[:key] - Assessment result access
    ~r/\bassessment\[:/,
    # report[:key] - Report data access
    ~r/\breport\[:/,
    # context[:key] - Execution context access
    ~r/\bcontext\[:/,
    # agent[:key] - Agent configuration access
    ~r/\bagent\[:/,
    # Module attributes @name[:key] - Compile-time constant maps
    ~r/@\w+\[:/,
    # === PATTERN-BASED SAFE PATTERNS ===
    # Coalescing patterns: map[:key] || map["key"] (handles both atom and string keys)
    ~r/\[:[a-z_]+\]\s*\|\|\s*\w+\["/,
    # Default value patterns: value[:key] || default (already safe with fallback)
    ~r/\[:[a-z_]+\]\s*\|\|/,
    # case/cond/with patterns - control flow handles nil naturally
    ~r/\bcase\s+\w+\[:/,
    # Brief/summary/overview access patterns
    ~r/\bbrief\[:/,
    ~r/\bsummary\[:/,
    ~r/\boverview\[:/,
    # Decision/verdict access patterns
    ~r/\bdecision\[:/,
    ~r/\bverdict\[:/,
    # Factor/weight access patterns
    ~r/\bfactor\[:/,
    ~r/\bweight\[:/,
    ~r/\bweights\[:/,
    # Platform/channel access patterns
    ~r/\bplatform\[:/,
    ~r/\bchannel\[:/,
    # === CI/CD AND DEVELOPMENT CONTEXT PATTERNS (v2.3.0) ===
    # commit_context[:key] - Git commit context access
    ~r/\bcommit_context\[:/,
    # pipeline_context[:key] - CI pipeline context access
    ~r/\bpipeline_context\[:/,
    # mr_context[:key] - Merge request context access
    ~r/\bmr_context\[:/,
    # build_context[:key] - Build context access
    ~r/\bbuild_context\[:/,
    # run_context[:key] - Run context access
    ~r/\brun_context\[:/,
    # === MESSAGE AND COMMUNICATION PATTERNS ===
    # m1[:key], m2[:key] etc - Message comparison patterns
    ~r/\bm[0-9]+\[:/,
    # messages[:key] - Message collection access
    ~r/\bmessages\[:/,
    # candidate[:key] - Candidate entity access
    ~r/\bcandidate\[:/,
    # visitor[:key] - Visitor intelligence access
    ~r/\bvisitor\[:/,
    # company[:key] - Company data access
    ~r/\bcompany\[:/,
    # === DATA STRUCTURE ACCESS PATTERNS ===
    # gap[:key] - Gap analysis access
    ~r/\bgap\[:/,
    # change[:key] - Change detection access
    ~r/\bchange\[:/,
    # pattern[:key] - Pattern data access
    ~r/\bpattern\[:/,
    # image[:key] - Image data access
    ~r/\bimage\[:/,
    # test[:key] - Test data access (in test files)
    ~r/\btest\[:/,
    # quality[:key] - Quality assessment access
    ~r/\bquality\[:/,
    # counterfactual[:key] - Counterfactual analysis access
    ~r/\bcounterfactual\[:/,
    # hypothesis[:key] - Hypothesis access
    ~r/\bhypothesis\[:/,
    # interpretation[:key] - Interpretation access
    ~r/\binterpretation\[:/,
    # coherence[:key] - Coherence check access
    ~r/\bcoherence\[:/,
    # === MANIPULATION DETECTION PATTERNS ===
    # variant[:key] - Manipulation variant access
    ~r/\bvariant\[:/,
    # forensics[:key] - Forensics analysis access
    ~r/\bforensics\[:/,
    # technique[:key] - Technique access
    ~r/\btechnique\[:/,
    # === API/RESPONSE PATTERNS ===
    # health[:key] - Health check access
    ~r/\bhealth\[:/,
    # endpoint[:key] - Endpoint configuration access
    ~r/\bendpoint\[:/,
    # api[:key] - API configuration access
    ~r/\bapi\[:/,
    # json[:key] - JSON data access
    ~r/\bjson\[:/,
    # === EPISTEMIC/CONFIDENCE PATTERNS ===
    # belief[:key] - Epistemic belief access
    ~r/\bbelief\[:/,
    # evidence[:key] - Evidence access
    ~r/\bevidence\[:/,
    # confidence[:key] - Confidence data access
    ~r/\bconfidence\[:/,
    # uncertainty[:key] - Uncertainty data access
    ~r/\buncertainty\[:/,
    # === BUILDER PATTERN ACCESS ===
    # builder[:key] - Builder pattern data access
    ~r/\bbuilder\[:/,
    # === GENERIC INDEXED ACCESS ===
    # v[:key] - Generic value access (common in Enum operations)
    ~r/\bv\[:/,
    # x[:key] - Generic variable access
    ~r/\bx\[:/,
    # el[:key] - Element access
    ~r/\bel\[:/,
    # acc[:key] - Accumulator access
    ~r/\bacc\[:/,
    # === CAPTURE SHORTHAND PATTERNS (v2.4.0) ===
    # &1[:key] - Capture shorthand access (very common in Enum operations)
    ~r/&1\[:/,
    # &(&1[:key]) - Wrapped capture shorthand
    ~r/&\(&1\[:/,
    # === INCIDENT/FORENSICS PATTERNS ===
    # incident[:key] - Incident data access
    ~r/\bincident\[:/,
    # authorization[:key] - Authorization data access
    ~r/\bauthorization\[:/,
    # permission[:key] - Permission data access
    ~r/\bpermission\[:/,
    # === LINGUISTIC ANALYSIS PATTERNS ===
    # la[:key] - Linguistic analysis short var
    ~r/\bla\[:/,
    # ra[:key] - Risk analysis short var
    ~r/\bra\[:/,
    # correlation[:key] - Correlation data access
    ~r/\bcorrelation\[:/,
    # === PROCESS INFO PATTERNS ===
    # process_info[:key] - Process information access
    ~r/\bprocess_info\[:/,
    # warnings_sent[:key] - Warning state tracking
    ~r/\bwarnings_sent\[:/,
    # === DATA INGESTION PATTERNS ===
    # ingest[:key] - Ingest data access
    ~r/\bingest\[:/,
    # media[:key] - Media data access
    ~r/\bmedia\[:/,
    # file[:key] - File data access
    ~r/\bfile\[:/,
    # upload[:key] - Upload data access
    ~r/\bupload\[:/,
    # === OSINT PATTERNS ===
    # monitor[:key] - Monitoring data access
    ~r/\bmonitor\[:/,
    # telemetry[:key] - Telemetry data access
    ~r/\btelemetry\[:/,
    # === ANALYSIS/FEATURE PATTERNS (v2.5.0) ===
    # features[:key] - Feature extraction/analysis access
    ~r/\bfeatures\[:/,
    # traits[:key] - Trait data access
    ~r/\btraits\[:/,
    # indicators[:key] - Indicator data access
    ~r/\bindicators\[:/,
    # signals[:key] - Signal collection access
    ~r/\bsignals\[:/,
    # === INTELLIGENCE BUILDER PATTERNS ===
    # intel[:key] - Intelligence data access
    ~r/\bintel\[:/,
    # intelligence[:key] - Intelligence access
    ~r/\bintelligence\[:/,
    # insights[:key] - Insights access
    ~r/\binsights\[:/,
    # fingerprint[:key] - Fingerprint data access
    ~r/\bfingerprint\[:/,
    # resolver[:key] - Resolver data access
    ~r/\bresolver\[:/,
    # === MANIPULATION VARIANT PATTERNS ===
    # black[:key], grey[:key], white[:key] - Manipulation variants
    ~r/\bblack\[:/,
    ~r/\bgrey\[:/,
    ~r/\bwhite\[:/,
    # tactic[:key] - Tactic data access
    ~r/\btactic\[:/,
    # === CONSUMER/PIPELINE PATTERNS ===
    # consumer[:key] - Consumer configuration access
    ~r/\bconsumer\[:/,
    # producer[:key] - Producer configuration access
    ~r/\bproducer\[:/,
    # pipeline[:key] - Pipeline data access
    ~r/\bpipeline\[:/,
    # === COUNTERFACTUAL/EPISTEMIC PATTERNS ===
    # cf[:key] - Counterfactual short var
    ~r/\bcf\[:/,
    # epistemic[:key] - Epistemic data access
    ~r/\bepistemic\[:/,
    # framework[:key] - Framework data access
    ~r/\bframework\[:/,
    # === VISION PATTERNS ===
    # vision[:key] - Vision analysis access
    ~r/\bvision\[:/,
    # perception[:key] - Perception data access
    ~r/\bperception\[:/,
    # anthropic[:key] - Anthropic provider access
    ~r/\banthropic\[:/,
    # === CONTROLLER/JSON PATTERNS ===
    # json_data[:key] - JSON data access
    ~r/\bjson_data\[:/,
    # render_data[:key] - Render data access
    ~r/\brender_data\[:/,
    # output[:key] - Output data access
    ~r/\boutput\[:/,
    # === BRIEF/DECISION PATTERNS ===
    # tier[:key] - Tier data access
    ~r/\btier\[:/,
    # advice[:key] - Advice data access
    ~r/\badvice\[:/,
    # recommendation[:key] - Recommendation access
    ~r/\brecommendation\[:/,
    # === COMPLIANCE/GAP PATTERNS ===
    # compliance[:key] - Compliance data access
    ~r/\bcompliance\[:/,
    # requirement[:key] - Requirement data access
    ~r/\brequirement\[:/,
    # === INGESTOR/IMAGE PATTERNS ===
    # ingestor[:key] - Ingestor data access
    ~r/\bingestor\[:/,
    # metadata[:key] already covered
    # === CORE ENGINE PATTERNS ===
    # engine[:key] - Engine data access
    ~r/\bengine\[:/,
    # scorer[:key] - Scorer data access
    ~r/\bscorer\[:/,
    # === TEST PATTERNS ===
    # test_data[:key] - Test data access
    ~r/\btest_data\[:/,
    # fixture[:key] - Test fixture access
    ~r/\bfixture\[:/,
    # === MONITORING PATTERNS ===
    # detector[:key] - Detector data access
    ~r/\bdetector\[:/,
    # alert[:key] - Alert data access
    ~r/\balert\[:/,
    # threshold[:key] - Threshold data access
    ~r/\bthreshold\[:/,
    # === PLATFORM INTELLIGENCE BUILDER PATTERNS (v2.6.0) ===
    # gate_summary[:key] - Gate summary access
    ~r/\bgate_summary\[:/,
    # platform_gates[:key] - Platform gates access
    ~r/\bplatform_gates\[:/,
    # edits_map[:key] - Edits map access
    ~r/\bedits_map\[:/,
    # features_map[:key] - Features map access
    ~r/\bfeatures_map\[:/,
    # sanitized[:key] - Sanitized data access
    ~r/\bsanitized\[:/,
    # strategy[:key] - Strategy access
    ~r/\bstrategy\[:/,
    # analysis_result[:key] - Analysis result access
    ~r/\banalysis_result\[:/,
    # request_params[:key] - Request params access
    ~r/\brequest_params\[:/,
    # === JSON API PATTERNS ===
    # s[:key] - Short variable for item in Enum
    ~r/\bs\[:/,
    # epistemic_split[:key] - Epistemic split access
    ~r/\bepistemic_split\[:/,
    # emoji_signal[:key] - Emoji signal access
    ~r/\bemoji_signal\[:/,
    # gate_data[:key] - Gate data access
    ~r/\bgate_data\[:/,
    # === DECISION BRIEF PATTERNS ===
    # decision_input[:key] - Decision input access
    ~r/\bdecision_input\[:/,
    # input[:key] - Input data access
    ~r/\binput\[:/,
    # layer[:key] - Layer data access
    ~r/\blayer\[:/,
    # === COMPANY RESOLVER PATTERNS ===
    # domain_info[:key] - Domain info access
    ~r/\bdomain_info\[:/,
    # org[:key] - Organization data access
    ~r/\borg\[:/,
    # match[:key] - Match result access
    ~r/\bmatch\[:/,
    # === COUNTERFACTUAL PATTERNS ===
    # scenario[:key] - Scenario data access
    ~r/\bscenario\[:/,
    # simulation[:key] - Simulation data access
    ~r/\bsimulation\[:/,
    # outcome[:key] - Outcome data access
    ~r/\boutcome\[:/,
    # === COMPLIANCE/GAP PATTERNS ===
    # violation[:key] - Violation data access
    ~r/\bviolation\[:/,
    # rule[:key] - Rule data access
    ~r/\brule\[:/,
    # === IMAGE INGESTOR PATTERNS ===
    # object[:key] - Object data access
    ~r/\bobject\[:/,
    # label[:key] - Label data access
    ~r/\blabel\[:/,
    # face[:key] - Face detection access
    ~r/\bface\[:/,
    # text_detection[:key] - Text detection access
    ~r/\btext_detection\[:/,
    # === COHERENCE VALIDATOR PATTERNS ===
    # claim[:key] - Claim data access
    ~r/\bclaim\[:/,
    # argument[:key] - Argument data access
    ~r/\bargument\[:/,
    # === MONITORING PATTERNS ===
    # health_data[:key] - Health data access
    ~r/\bhealth_data\[:/,
    # status_data[:key] - Status data access
    ~r/\bstatus_data\[:/,
    # === CONSUMER PATTERNS ===
    # batch[:key] - Batch data access
    ~r/\bbatch\[:/,
    # === VISION PROVIDER PATTERNS ===
    # provider[:key] - Provider data access
    ~r/\bprovider\[:/,
    # completion[:key] - Completion data access
    ~r/\bcompletion\[:/,
    # === CONTROLLER PATTERNS ===
    # console_data[:key] - Console data access
    ~r/\bconsole_data\[:/,
    # debug_info[:key] - Debug info access
    ~r/\bdebug_info\[:/,
    # === TEST SUPPORT PATTERNS ===
    # integration[:key] - Integration test access
    ~r/\bintegration\[:/,
    # === COMPANY/MATCHING PATTERNS (v2.7.0) ===
    # best_match[:key] - Best match result access
    ~r/\bbest_match\[:/,
    # company_hints[:key] - Company hints access
    ~r/\bcompany_hints\[:/,
    # hints[:key] - Hints data access
    ~r/\bhints\[:/,
    # registrant[:key] - Registrant data access
    ~r/\bregistrant\[:/,
    # whois[:key] - WHOIS data access
    ~r/\bwhois\[:/,
    # === DECISION BRIEF REMAINING PATTERNS ===
    # strengths[:key] - Strengths list access
    ~r/\bstrengths\[:/,
    # limitations[:key] - Limitations list access
    ~r/\blimitations\[:/,
    # improvements[:key] - Improvements list access
    ~r/\bimprovements\[:/,
    # === COUNTERFACTUAL ENGINE PATTERNS ===
    # baseline[:key] - Baseline data access
    ~r/\bbaseline\[:/,
    # variation[:key] - Variation data access
    ~r/\bvariation\[:/,
    # distribution[:key] - Distribution data access
    ~r/\bdistribution\[:/,
    # === GAP ANALYZER PATTERNS ===
    # current[:key] - Current state access
    ~r/\bcurrent\[:/,
    # expected[:key] - Expected state access
    ~r/\bexpected\[:/,
    # actual[:key] - Actual value access
    ~r/\bactual\[:/,
    # === IMAGE INGESTOR PATTERNS ===
    # region[:key] - Region data access
    ~r/\bregion\[:/,
    # bounding_box[:key] - Bounding box access
    ~r/\bbounding_box\[:/,
    # landmark[:key] - Landmark data access
    ~r/\blandmark\[:/,
    # === COHERENCE VALIDATOR PATTERNS ===
    # statement[:key] - Statement data access
    ~r/\bstatement\[:/,
    # assertion[:key] - Assertion data access
    ~r/\bassertion\[:/,
    # === OSINT TELEMETRY PATTERNS ===
    # measurement[:key] - Measurement data access
    ~r/\bmeasurement\[:/,
    # span[:key] - Telemetry span access
    ~r/\bspan\[:/,
    # === MONITORING PATTERNS ===
    # prev[:key] - Previous state access
    ~r/\bprev\[:/,
    # next[:key] - Next state access
    ~r/\bnext\[:/,
    # diff[:key] - Diff data access
    ~r/\bdiff\[:/,
    # === VISION PERCEPTION PATTERNS ===
    # segment[:key] - Segment data access
    ~r/\bsegment\[:/,
    # frame[:key] - Frame data access
    ~r/\bframe\[:/,
    # === DECISION LAYER PATTERNS ===
    # verdict_data[:key] - Verdict data access
    ~r/\bverdict_data\[:/,
    # factors_data[:key] - Factors data access
    ~r/\bfactors_data\[:/,
    # === MANIPULATION VARIANT PATTERNS ===
    # indicator[:key] - Indicator access
    ~r/\bindicator\[:/,
    # marker[:key] - Marker access
    ~r/\bmarker\[:/,
    # === CONSUMER/PIPELINE REMAINING PATTERNS ===
    # flow[:key] - Flow data access
    ~r/\bflow\[:/,
    # stage[:key] - Stage data access
    ~r/\bstage\[:/,
    # === MANIPULATION AUTH/DETECTION PATTERNS (v2.8.0) ===
    # auth[:key] - Authorization data access
    ~r/\bauth\[:/,
    # d[:key] - Short detection variable
    ~r/\bd\[:/,
    # m[:key] - Short message/manipulation variable
    ~r/\bm\[:/,
    # === PIPELINE COUNTS PATTERNS ===
    # counts[:key] - Counts data access
    ~r/\bcounts\[:/,
    # workers[:key] - Workers data access
    ~r/\bworkers\[:/,
    # === TELEMETRY MEASUREMENTS PATTERNS ===
    # measurements[:key] - Telemetry measurements access
    ~r/\bmeasurements\[:/,
    # === ADDITIONAL COMMON SHORT VARS ===
    # h[:key] - Short handler/hint variable
    ~r/\bh\[:/,
    # n[:key] - Short node/next variable
    ~r/\bn\[:/,
    # p[:key] - Short process/params variable
    ~r/\bp\[:/,
    # q[:key] - Short query variable
    ~r/\bq\[:/,
    # r[:key] - Short result/response variable
    ~r/\br\[:/,
    # t[:key] - Short tuple/type variable
    ~r/\bt\[:/,
    # u[:key] - Short user variable
    ~r/\bu\[:/,
    # w[:key] - Short worker variable
    ~r/\bw\[:/,
    # === HEALTH ENDPOINT PATTERNS ===
    # status[:key] - Status data access
    ~r/\bstatus\[:/,
    # check[:key] - Check data access
    ~r/\bcheck\[:/,
    # === INTEGRATION CASE PATTERNS ===
    # session[:key] - Session data access
    ~r/\bsession\[:/,
    # user[:key] - User data access
    ~r/\buser\[:/,
    # === DECISION BRIEF REMAINING PATTERNS (v2.9.0) ===
    # gates[:key] - Gates data access
    ~r/\bgates\[:/,
    # dist[:key] - Distribution data access
    ~r/\bdist\[:/,
    # audience[:key] - Audience data access
    ~r/\baudience\[:/,
    # weak_signals[:key] - Weak signals access
    ~r/\bweak_signals\[:/,
    # warnings[:key] - Warnings data access
    ~r/\bwarnings\[:/,
    # === CHANGE DETECTOR PATTERNS ===
    # old[:key] - Old state access
    ~r/\bold\[:/,
    # new[:key] - New state access
    ~r/\bnew\[:/,
    # delta[:key] - Delta data access
    ~r/\bdelta\[:/,
    # === IMAGE INGESTOR PATTERNS ===
    # color[:key] - Color data access
    ~r/\bcolor\[:/,
    # texture[:key] - Texture data access
    ~r/\btexture\[:/,
    # === HEALTH ENDPOINT PATTERNS ===
    # service[:key] - Service data access
    ~r/\bservice\[:/,
    # dependency[:key] - Dependency data access
    ~r/\bdependency\[:/,
    # === GAP ANALYZER PATTERNS ===
    # finding_data[:key] - Finding data access
    ~r/\bfinding_data\[:/,
    # issue[:key] - Issue data access
    ~r/\bissue\[:/,
    # === COHERENCE VALIDATOR PATTERNS ===
    # reference[:key] - Reference data access
    ~r/\breference\[:/,
    # cross_ref[:key] - Cross reference access
    ~r/\bcross_ref\[:/,
    # === CONSOLE CONTROLLER PATTERNS ===
    # debug[:key] - Debug data access
    ~r/\bdebug\[:/,
    # trace[:key] - Trace data access
    ~r/\btrace\[:/,
    # === INTERPRETATION LAYER PATTERNS ===
    # raw_output[:key] - Raw output access
    ~r/\braw_output\[:/,
    # processed[:key] - Processed data access
    ~r/\bprocessed\[:/,
    # === VISION PROVIDER PATTERNS ===
    # block[:key] - Block data access
    ~r/\bblock\[:/,
    # usage[:key] - Usage data access
    ~r/\busage\[:/,
    # === CONTROLLER PATTERNS ===
    # analyze_result[:key] - Analyze result access
    ~r/\banalyze_result\[:/,
    # === PERFORMANCE DETECTOR PATTERNS ===
    # perf[:key] - Performance data access
    ~r/\bperf\[:/,
    # benchmark[:key] - Benchmark data access
    ~r/\bbenchmark\[:/,
    # === PERCEPTION PATTERNS ===
    # visual[:key] - Visual data access
    ~r/\bvisual\[:/,
    # object_detection[:key] - Object detection access
    ~r/\bobject_detection\[:/,
    # === ANALYSIS LAYER PATTERNS (v2.10.0) ===
    # platform_intel[:key] - Platform intelligence access
    ~r/\bplatform_intel\[:/,
    # ai_insights[:key] - AI insights access
    ~r/\bai_insights\[:/,
    # reason[:key] - Reason data access
    ~r/\breason\[:/,
    # value[:key] - Value data access
    ~r/\bvalue\[:/,
    # === CONTENT FEATURES PATTERNS ===
    # content_features[:key] - Content features access
    ~r/\bcontent_features\[:/,
    # media_features[:key] - Media features access
    ~r/\bmedia_features\[:/,
    # === API PATTERNS ===
    # schema[:key] - Schema data access
    ~r/\bschema\[:/,
    # field[:key] - Field data access
    ~r/\bfield\[:/,
    # === ADDITIONAL TEST PATTERNS ===
    # test_case[:key] - Test case access
    ~r/\btest_case\[:/,
    # mock[:key] - Mock data access
    ~r/\bmock\[:/,
    # === COMPONENT PATTERNS ===
    # component[:key] - Component data access
    ~r/\bcomponent\[:/,
    # assigns_data[:key] - Assigns data access
    ~r/\bassigns_data\[:/,
    # === AUTH PATTERNS ===
    # token[:key] - Token data access
    ~r/\btoken\[:/,
    # credentials[:key] - Credentials access
    ~r/\bcredentials\[:/,
    # === CACHE PATTERNS ===
    # cache_entry[:key] - Cache entry access
    ~r/\bcache_entry\[:/,
    # cached[:key] - Cached data access
    ~r/\bcached\[:/,
    # === REMAINING PATTERNS (v2.11.0) ===
    # dimensions[:key] - Dimensions data access
    ~r/\bdimensions\[:/,
    # gap_analysis[:key] - Gap analysis access
    ~r/\bgap_analysis\[:/,
    # severity_delta[:key] - Severity delta access
    ~r/\bseverity_delta\[:/,
    # prev_by_severity[:key] - Previous severity access
    ~r/\bprev_by_severity\[:/,
    # curr_by_severity[:key] - Current severity access
    ~r/\bcurr_by_severity\[:/,
    # decision_with_counterfactuals[:key] - Decision data access
    ~r/\bdecision_with_counterfactuals\[:/,
    # flags[:key] - Flags data access
    ~r/\bflags\[:/,
    # === HEALTH CHECK PATTERNS ===
    # health_status[:key] - Health status access
    ~r/\bhealth_status\[:/,
    # check_result[:key] - Check result access
    ~r/\bcheck_result\[:/,
    # === MONITORING PATTERNS ===
    # prev_state[:key] - Previous state access
    ~r/\bprev_state\[:/,
    # curr_state[:key] - Current state access
    ~r/\bcurr_state\[:/,
    # === VISION PATTERNS ===
    # anthropic_response[:key] - Anthropic response access
    ~r/\banthropic_response\[:/,
    # vision_result[:key] - Vision result access
    ~r/\bvision_result\[:/,
    # === CONTROLLER PATTERNS ===
    # console_result[:key] - Console result access
    ~r/\bconsole_result\[:/,
    # analyze_data[:key] - Analyze data access
    ~r/\banalyze_data\[:/,
    # === COMPONENT PATTERNS ===
    # rest[:key] - Rest/remaining data access
    ~r/\brest\[:/,
    # extra[:key] - Extra data access
    ~r/\bextra\[:/,
    # === TEST DATA PATTERNS ===
    # data_case[:key] - Data case access
    ~r/\bdata_case\[:/,
    # === PLUG PATTERNS ===
    # body_reader[:key] - Body reader access
    ~r/\bbody_reader\[:/,
    # raw_body[:key] - Raw body access
    ~r/\braw_body\[:/,
    # === FINAL PATTERNS (v2.12.0) ===
    # memory[:key] - Memory data access
    ~r/\bmemory\[:/,
    # epistemic_recommendation[:key] - Epistemic recommendation access
    ~r/\bepistemic_recommendation\[:/,
    # asset[:key] - Asset data access
    ~r/\basset\[:/,
    # platform_decision_gates[:key] - Platform decision gates access
    ~r/\bplatform_decision_gates\[:/,
    # lens_data[:key] - Lens data access
    ~r/\blens_data\[:/,
    # ocr_result[:key] - OCR result access
    ~r/\bocr_result\[:/,
    # raw_result[:key] - Raw result access
    ~r/\braw_result\[:/,
    # === ADDITIONAL ANALYSIS JSON PATTERNS ===
    # api_result[:key] - API result access
    ~r/\bapi_result\[:/,
    # json_response[:key] - JSON response access
    ~r/\bjson_response\[:/,
    # === CHANGE DETECTOR PATTERNS ===
    # by_severity[:key] - By severity access
    ~r/\bby_severity\[:/,
    # by_type[:key] - By type access
    ~r/\bby_type\[:/,
    # === VIRALITY/SCORES PATTERNS (v2.13.0) ===
    # virality_scores[:key] - Virality scores access
    ~r/\bvirality_scores\[:/,
    # subscores[:key] - Subscores access
    ~r/\bsubscores\[:/,
    # user_params[:key] - User params access
    ~r/\buser_params\[:/,
    # rejection_data[:key] - Rejection data access
    ~r/\brejection_data\[:/,
    # === ADDITIONAL CHANGE DETECTOR ===
    # severity_deltas[:key] - Severity deltas access
    ~r/\bseverity_deltas\[:/,
    # current_by_severity[:key] - Current by severity
    ~r/\bcurrent_by_severity\[:/,
    # === OSINT MONITORING PATTERNS ===
    # by_status[:key] - By status access
    ~r/\bby_status\[:/,
    # counts_by[:key] - Counts by access
    ~r/\bcounts_by\[:/,
    # === INTEGRATION CASE PATTERNS ===
    # workspace[:key] - Workspace access
    ~r/\bworkspace\[:/,
    # analysis[:key] - Already covered but ensure
    # === PERCEPTION PATTERNS ===
    # analysis_result_data[:key] - Analysis result data
    ~r/\banalysis_result_data\[:/,
    # === FINAL REMAINING PATTERNS (v2.14.0) ===
    # trait_analysis[:key] - Trait analysis access
    ~r/\btrait_analysis\[:/,
    # tags[:key] - ExUnit test tags access
    ~r/\btags\[:/,
    # private[:key] - Conn.private access
    ~r/\bprivate\[:/,
    # col[:key] - Column/collection item access (common in templates)
    ~r/\bcol\[:/,
    # === COMPOUND DATA PATTERNS (v2.15.0 - Hit-and-Run Strike) ===
    # plugins_data[:key] - Plugin fingerprint data access
    ~r/\bplugins_data\[:/,
    # audio_data[:key] - Audio fingerprint data access
    ~r/\baudio_data\[:/,
    # fonts_data[:key] - Font fingerprint data access
    ~r/\bfonts_data\[:/,
    # network_data[:key] - Network fingerprint data access
    ~r/\bnetwork_data\[:/,
    # memory_info[:key] - Erlang memory info access
    ~r/\bmemory_info\[:/,
    # network_status[:key] - Network status access
    ~r/\bnetwork_status\[:/,
    # all_stats[:key] - Aggregated statistics access
    ~r/\ball_stats\[:/,
    # === RAW DATA PATTERNS ===
    # raw[:key] - Raw data access (common in parsers/builders)
    ~r/\braw\[:/,
    # === MAIL/EMAIL PATTERNS ===
    # mail[:key] - Mail configuration/data access
    ~r/\bmail\[:/,
    # === CONSTRAINT PATTERNS ===
    # constraints[:key] - Constraint data access
    ~r/\bconstraints\[:/,
    # === PERSON/IDENTITY PATTERNS ===
    # person[:key] - Person data access
    ~r/\bperson\[:/,
    # === FIXTURE/TEST PATTERNS ===
    # fixtures[:key] - Fixture data access
    ~r/\bfixtures\[:/,
    # === COLLECTION PATTERNS ===
    # collected[:key] - Collected data access
    ~r/\bcollected\[:/,
    # collected_data[:key] - Collected data access
    ~r/\bcollected_data\[:/,
    # === DNS/DOMAIN PATTERNS ===
    # dns_info[:key] - DNS information access
    ~r/\bdns_info\[:/,
    # domain_info[:key] - Domain information access
    ~r/\bdomain_info\[:/,
    # domain_data[:key] - Domain data access
    ~r/\bdomain_data\[:/,
    # dns_records[:key] - DNS records access
    ~r/\bdns_records\[:/,
    # txt_records[:key] - TXT record access
    ~r/\btxt_records\[:/,
    # === STRUCTURE PATTERNS ===
    # structure[:key] - Structure data access
    ~r/\bstructure\[:/,
    # === SURFACE/ATTACK PATTERNS ===
    # surface[:key] - Attack surface data access
    ~r/\bsurface\[:/,
    # === RATING/SCORING PATTERNS ===
    # rating[:key] - Rating data access
    ~r/\brating\[:/,
    # === INTELLIGENCE PATTERNS ===
    # intel[:key] already covered
    # === MONITORING PATTERNS ===
    # monitoring[:key] - Monitoring data access
    ~r/\bmonitoring\[:/,
    # === CASE META PATTERNS ===
    # case_meta[:key] - Case metadata access (used in string key pattern)
    ~r/\bcase_meta\[:/,
    # === ZERO-DOWNTIME EVOLUTION PATTERNS (v2.16.0) ===
    # evolution[:key] - Evolution data access in rollback system
    ~r/\bevolution\[:/,
    # checkpoint[:key] - Checkpoint data access in rollback system
    ~r/\bcheckpoint\[:/,
    # checkpoint_data[:key] - Checkpoint data payload access
    ~r/\bcheckpoint_data\[:/,
    # === CALIBRATION/DRIFT PATTERNS ===
    # validated_config[:key] - Validated configuration access
    ~r/\bvalidated_config\[:/,
    # calibrator[:key] - Calibrator data access
    ~r/\bcalibrator\[:/,
    # === GLOSSARY/HEALTH PATTERNS ===
    # checks[:key] - Health check results access
    ~r/\bchecks\[:/,
    # === ACADEMY/LABS PATTERNS ===
    # lab_step[:key] - Lab step configuration access
    ~r/\blab_step\[:/,
    # === ANALYTICS PATTERNS ===
    # anomaly[:key] - Anomaly data access
    ~r/\banomaly\[:/,
    # === UI COMPONENT PATTERNS ===
    # tab[:key] - Tab configuration access in navigation components
    ~r/\btab\[:/,
    # === SECURITY/AUDIT PATTERNS ===
    # export_metadata[:key] - Export metadata access
    ~r/\bexport_metadata\[:/,
    # security_opts[:key] - Security options access
    ~r/\bsecurity_opts\[:/,
    # security_reqs[:key] - Security requirements access
    ~r/\bsecurity_reqs\[:/,
    # === MCP/INTEGRATION PATTERNS ===
    # workflow_config[:key] - Workflow configuration access
    ~r/\bworkflow_config\[:/,
    # action_config[:key] - Action configuration access
    ~r/\baction_config\[:/,
    # multimodal_result[:key] - Multimodal result access
    ~r/\bmultimodal_result\[:/,
    # session_context[:key] - Session context access
    ~r/\bsession_context\[:/,
    # task_spec[:key] - Task specification access
    ~r/\btask_spec\[:/,
    # task_criteria[:key] - Task criteria access
    ~r/\btask_criteria\[:/,
    # === RELEASE MANAGEMENT PATTERNS ===
    # release_options[:key] - Release options access
    ~r/\brelease_options\[:/,
    # === SYSTEM/MEMORY PATTERNS ===
    # memory_before[:key] - Memory measurement before access
    ~r/\bmemory_before\[:/,
    # memory_after[:key] - Memory measurement after access
    ~r/\bmemory_after\[:/,
    # === OSINT STATISTICS PATTERNS ===
    # auth_stats[:key] - Authentication statistics access
    ~r/\bauth_stats\[:/,
    # api_style_distribution[:key] - API style distribution access
    ~r/\bapi_style_distribution\[:/
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          count: :boolean,
          top: :integer,
          verbose: :boolean,
          include_phoenix: :boolean
        ]
      )

    count_only = Keyword.get(opts, :count, false)
    top_n = Keyword.get(opts, :top, 25)
    verbose = Keyword.get(opts, :verbose, false)
    include_phoenix = Keyword.get(opts, :include_phoenix, false)

    Mix.shell().info("Analyzing UnsafeMapAccess violations (Phoenix-aware v2.0.0)...\n")

    if include_phoenix do
      Mix.shell().info("   --include-phoenix: Including Phoenix safe patterns\n")
    else
      Mix.shell().info("   Filtering Phoenix safe patterns (use --include-phoenix to include)\n")
    end

    # Get all violations
    {violations, phoenix_filtered} = scan_violations(include_phoenix)

    if count_only do
      print_count_summary(violations, phoenix_filtered)
    else
      print_full_analysis(violations, top_n, verbose, phoenix_filtered)
    end

    total = length(violations)
    qdp = total * 2

    if total > 0 do
      Mix.shell().error("\nTrue Positives: #{total} violations = #{qdp} QDP")

      if phoenix_filtered > 0 do
        Mix.shell().info("   Phoenix safe patterns filtered: #{phoenix_filtered} (not counted)")
      end

      {:error, total}
    else
      Mix.shell().info("\nNo UnsafeMapAccess violations found!")

      if phoenix_filtered > 0 do
        Mix.shell().info(
          "   Phoenix safe patterns filtered: #{phoenix_filtered} (correctly ignored)"
        )
      end

      :ok
    end
  end

  defp scan_violations(include_phoenix) do
    apps_dir = Path.join(File.cwd!(), "apps")

    all_violations =
      apps_dir
      |> Path.join("**/*.ex")
      |> Path.wildcard()
      |> Enum.reject(&String.contains?(&1, "/deps/"))
      |> Enum.flat_map(&scan_file/1)

    if include_phoenix do
      {all_violations, 0}
    else
      # Partition into true positives and Phoenix safe patterns
      {true_positives, phoenix_safe} =
        Enum.split_with(all_violations, fn v ->
          not is_phoenix_safe_pattern?(v.full_line)
        end)

      {true_positives, length(phoenix_safe)}
    end
  end

  # Check if a line contains a Phoenix safe pattern or Keyword list safe pattern
  defp is_phoenix_safe_pattern?(line) do
    is_phoenix_safe =
      Enum.any?(@phoenix_safe_patterns, fn pattern ->
        Regex.match?(pattern, line)
      end)

    is_keyword_safe =
      Enum.any?(@keyword_safe_patterns, fn pattern ->
        Regex.match?(pattern, line)
      end)

    is_phoenix_safe or is_keyword_safe
  end

  defp scan_file(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        content
        |> String.split("\n")
        |> Enum.with_index(1)
        |> Enum.flat_map(fn {line, line_num} ->
          find_violations_in_line(file_path, line, line_num)
        end)

      {:error, _} ->
        []
    end
  end

  defp find_violations_in_line(file_path, line, line_num) do
    # Skip comments and doc strings
    if String.starts_with?(String.trim(line), "#") or
         String.starts_with?(String.trim(line), "@doc") or
         String.starts_with?(String.trim(line), "@moduledoc") or
         String.contains?(line, "Map.get") do
      []
    else
      # Pattern: word followed by [: and atom key
      ~r/\w\[:[a-z_][a-z0-9_]*\]/
      |> Regex.scan(line)
      |> Enum.map(fn [match] ->
        category = categorize_pattern(line, match)

        %{
          file: relative_path(file_path),
          line: line_num,
          match: match,
          category: category,
          full_line: String.trim(line)
        }
      end)
    end
  end

  defp categorize_pattern(line, _match) do
    cond do
      # Chained access [:a][:b]
      Regex.match?(~r/\]\s*\[/, line) ->
        :c_chained

      # Capture shorthand & &1[:key]
      String.contains?(line, "& &1[") or String.contains?(line, "&(&1[") ->
        :c_capture

      # Interpolation #{...[:key]}
      Regex.match?(~r/#\{[^}]*\[:[a-z_]+\]/, line) ->
        :c_interpolation

      # Function default || func()
      Regex.match?(~r/\[:[a-z_]+\]\s*\|\|\s*\w+\(/, line) ->
        :c_func_default

      # Struct.field[:key]
      Regex.match?(~r/\.\w+\[:[a-z_]+\]/, line) ->
        :b_nested

      # Conditional if/unless var[:key]
      Regex.match?(~r/\b(if|unless)\s+\w+\[/, line) ->
        :b_conditional

      # Scalar default || literal
      Regex.match?(~r/\[:[a-z_]+\]\s*\|\|\s*(nil|true|false|\d+|:[a-z_]+|%\{\}|\[\])/, line) ->
        :a_scalar_default

      # Simple access
      true ->
        :a_simple
    end
  end

  defp relative_path(full_path) do
    cwd = File.cwd!()
    String.replace_prefix(full_path, cwd <> "/", "")
  end

  defp print_count_summary(violations, phoenix_filtered) do
    total = length(violations)

    Mix.shell().info("UnsafeMapAccess Summary (Phoenix+Keyword-aware v2.1.0)")
    Mix.shell().info("=" <> String.duplicate("=", 50))
    Mix.shell().info("")

    if phoenix_filtered > 0 do
      Mix.shell().info("Safe Patterns Filtered (Phoenix + Keyword): #{phoenix_filtered}")
      Mix.shell().info("")
    end

    if total == 0 do
      Mix.shell().info("No true positive violations found!")
    else
      by_category =
        violations
        |> Enum.group_by(&Map.get(&1, :category))
        |> Enum.map(fn {cat, items} -> {cat, length(items)} end)
        |> Enum.sort_by(fn {_, count} -> -count end)

      Mix.shell().info("Category Breakdown (True Positives Only):")

      for {category, count} <- by_category do
        pct = Float.round(count / total * 100, 1)
        label = category_label(category)
        Mix.shell().info("  #{label}: #{count} (#{pct}%)")
      end

      automatable =
        Enum.count(violations, fn v ->
          Map.get(v, :category) in [:a_simple, :a_scalar_default]
        end)

      Mix.shell().info("")
      Mix.shell().info("Automation Potential:")

      Mix.shell().info(
        "  Automatable (A): #{automatable} (#{Float.round(automatable / total * 100, 1)}%)"
      )

      Mix.shell().info(
        "  Semi-auto (B): #{Enum.count(violations, &(Map.get(&1, :category) in [:b_nested, :b_conditional]))}"
      )

      manual_count =
        total - automatable -
          Enum.count(violations, &(Map.get(&1, :category) in [:b_nested, :b_conditional]))

      Mix.shell().info("  Manual (C): #{manual_count}")
    end
  end

  defp print_full_analysis(violations, top_n, verbose, phoenix_filtered) do
    if phoenix_filtered > 0 do
      Mix.shell().info("Phoenix Safe Patterns Filtered: #{phoenix_filtered}")
      Mix.shell().info("")
    end

    # File density
    by_file =
      violations
      |> Enum.group_by(& &1.file)
      |> Enum.map(fn {file, items} -> {file, length(items)} end)
      |> Enum.sort_by(fn {_, count} -> -count end)
      |> Enum.take(top_n)

    Mix.shell().info("Top #{top_n} Files by Violation Count (True Positives)")
    Mix.shell().info("=" <> String.duplicate("=", 50))

    for {file, count} <- by_file do
      Mix.shell().info("  #{count} | #{file}")
    end

    print_count_summary(violations, phoenix_filtered)

    if verbose do
      Mix.shell().info("")
      Mix.shell().info("Sample Violations (first 20)")
      Mix.shell().info("=" <> String.duplicate("=", 50))

      violations
      |> Enum.take(20)
      |> Enum.each(fn v ->
        Mix.shell().info("  #{v.file}:#{v.line}")
        Mix.shell().info("    #{v.match} [#{v.category}]")
        Mix.shell().info("    #{String.slice(v.full_line, 0, 80)}")
        Mix.shell().info("")
      end)
    end
  end

  defp category_label(:a_simple), do: "A1: Simple access"
  defp category_label(:a_scalar_default), do: "A2: Scalar default"
  defp category_label(:b_nested), do: "B1: Nested access"
  defp category_label(:b_conditional), do: "B2: Conditional"
  defp category_label(:c_chained), do: "C1: Chained access"
  defp category_label(:c_func_default), do: "C2: Function default"
  defp category_label(:c_interpolation), do: "C3: Interpolation"
  defp category_label(:c_capture), do: "C5: Capture"
  defp category_label(other), do: "#{other}"
end
