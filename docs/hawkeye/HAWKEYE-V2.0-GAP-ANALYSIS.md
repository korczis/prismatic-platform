# HAWKEYE v2.0 (PROBABILISTIC) - Gap Analysis & Implementation Roadmap

**Date**: 2025-12-17
**Version**: v2.0 (PROBABILISTIC INFERENCE)
**Current Implementation**: v1.3 (HARDENED - 75% Complete)
**Status**: Gap analysis for upgrade to v2.0

---

## Executive Summary

**Current State**: HAWKEYE v1.3 (HARDENED) deployed to production with 75% completion
- ✅ IP → Company identification (40-50% rate)
- ✅ Email → Person enrichment (15-25% of engaged visitors)
- ✅ Real-time dashboard with epistemic framework
- ⚠️ **Missing**: Visit-only decision-maker inference (v2.0 core feature)

**v2.0 Upgrade Goal**: Add probabilistic decision-maker inference WITHOUT email requirement
- 🎯 **Core Innovation**: Behavior → Role inference → Candidate shortlist (3-10 names with confidence scores)
- 🎯 **Market Differentiation**: 25-40% visitor value (vs 4-8% email-dependent)
- 🎯 **GDPR-Defensible**: Probabilistic framing avoids definite identity claims

**Effort Estimate**: 3-4 weeks (120-160 developer hours)
**Budget Impact**: +$2K/year (+$200/month for enhanced people data)

---

## 📊 Feature Comparison: v1.3 vs v2.0

| Feature | v1.3 HARDENED (Current) | v2.0 PROBABILISTIC (Target) | Gap |
|---------|-------------------------|----------------------------|-----|
| **Company ID** | ✅ IP → Company (40-50%) | ✅ Same | None |
| **Person ID** | ✅ Email → Person (15-25% engaged) | ✅ Same | None |
| **Role Inference** | ❌ Not implemented | 🎯 **NEW**: Behavior → Roles (confidence scores) | **MISSING** |
| **Candidate Shortlist** | ❌ Not implemented | 🎯 **NEW**: 3-10 candidates with match scores | **MISSING** |
| **Feature Extraction** | ⚠️ Basic (page views, time) | 🎯 **NEW**: 25 behavioral features | **PARTIAL** |
| **Probabilistic Output** | ❌ No probabilistic framing | 🎯 **NEW**: Confidence scores, evidence collection | **MISSING** |
| **Visit-Only Value** | ❌ Requires email for person data | ✅ Intelligence without email | **CRITICAL GAP** |
| **Value Reach** | 4-8% of visitors | **25-40% of visitors** | **5-10x improvement** |

---

## 🏗️ Technical Architecture Gap Analysis

### Layer 1: Tracking & Collection

| Component | v1.3 Status | v2.0 Requirement | Gap |
|-----------|------------|------------------|-----|
| Beacon endpoint | ✅ `POST /api/v1/beacon` | ✅ Same | None |
| Event capture | ✅ Pageview, click, scroll | ✅ Same | None |
| TimescaleDB storage | ✅ `visitor_sessions`, `visitor_events` | ✅ Same | None |
| Broadway pipeline | ✅ 10K+ events/second | ✅ Same | None |

**Status**: ✅ **COMPLETE** - No changes needed

---

### Layer 2: Company Identification

| Component | v1.3 Status | v2.0 Requirement | Gap |
|-----------|------------|------------------|-----|
| IP enrichment | ✅ IPInfo, MaxMind | ✅ Same | None |
| Company cache | ✅ ETS with TTL | ✅ Same | None |
| Company data storage | ✅ JSONB `company_data` field | ✅ Same | None |
| Identification rate | ✅ 40-50% | ✅ Same | None |

**Status**: ✅ **COMPLETE** - No changes needed

---

### Layer 3: Behavioral Feature Extraction ⚠️ **PARTIAL**

| Component | v1.3 Status | v2.0 Requirement | Gap |
|-----------|------------|------------------|-----|
| **Page Intent Signals** | ⚠️ Basic tracking | 🎯 12 features: viewed_pricing, viewed_demo, viewed_enterprise, etc. | **NEEDS ENHANCEMENT** |
| **Intensity Signals** | ✅ Time, pages viewed | ✅ 5 features: pages_viewed, time_on_site, depth_score, return_visitor, scroll_depth | ✅ Mostly complete |
| **Timing Signals** | ❌ Not tracked | 🎯 3 features: business_hours_visit, weekday_visit, time_of_day | **MISSING** |
| **Company Context** | ✅ Basic company data | 🎯 5 features: company_size, industry, revenue, location, is_tech | ✅ Data available, needs feature extraction |
| **Feature Extractor Module** | ❌ Not implemented | 🎯 `FeatureExtractor` module with 25 features | **MISSING** |

**Status**: ⚠️ **40% COMPLETE** - Need feature extraction module

**Implementation Needed**:
```elixir
# New module required
defmodule PrismaticVisitorIntelligence.FeatureExtractor do
  @doc "Extracts 25 behavioral features from session events"
  def extract_features(session_id) do
    # Page intent signals (12)
    # Intensity signals (5)
    # Timing signals (3)
    # Company context (5)
  end
end
```

**Effort**: 2-3 days

---

### Layer 4: Role Inference ❌ **MISSING**

| Component | v1.3 Status | v2.0 Requirement | Gap |
|-----------|------------|------------------|-----|
| **Role Scoring** | ❌ Not implemented | 🎯 Rule-based probabilistic scoring for 5 roles | **MISSING** |
| **Confidence Scores** | ❌ No scoring | 🎯 0.0-1.0 confidence with evidence | **MISSING** |
| **Evidence Collection** | ❌ No evidence tracking | 🎯 Transparent evidence for each role | **MISSING** |
| **5 Role Categories** | ❌ Not defined | 🎯 sales_leadership, marketing_leadership, technical_leadership, procurement, c_suite | **MISSING** |
| **RoleInference Module** | ❌ Not implemented | 🎯 Complete module with weighted scoring | **MISSING** |

**Status**: ❌ **0% COMPLETE** - Core v2.0 differentiator missing

**Implementation Needed**:
```elixir
# New module required
defmodule PrismaticVisitorIntelligence.RoleInference do
  @sales_weights %{viewed_pricing: 0.35, viewed_demo: 0.25, ...}
  @technical_weights %{viewed_api_docs: 0.40, ...}
  @procurement_weights %{viewed_pricing: 0.30, ...}

  def infer_roles(features) do
    # Calculate confidence scores for each role
    # Return sorted list with evidence
  end
end
```

**Effort**: 4-5 days (includes calibration)

---

### Layer 5: Candidate Matching ⚠️ **PARTIAL**

| Component | v1.3 Status | v2.0 Requirement | Gap |
|-----------|------------|------------------|-----|
| **People Enrichment** | ✅ Hunter.io, PeopleDataLabs, Lusha | ✅ Same sources | None |
| **Company → People Lookup** | ✅ Fetches people for company | ✅ Same | None |
| **Candidate Scoring** | ❌ No scoring algorithm | 🎯 Match score = role_match(50%) + seniority(30%) + recency(20%) | **MISSING** |
| **Top N Selection** | ❌ Returns all | 🎯 Top 3-10 candidates with scores | **MISSING** |
| **Match Score Display** | ❌ No scores | 🎯 Percentage match scores (72%, 65%, 48%) | **MISSING** |
| **CandidateScorer Module** | ❌ Not implemented | 🎯 Complete scoring module | **MISSING** |

**Status**: ⚠️ **30% COMPLETE** - Data fetching exists, scoring missing

**Implementation Needed**:
```elixir
# New module required
defmodule PrismaticVisitorIntelligence.CandidateScorer do
  @doc "Scores company people against inferred roles"
  def score_candidates(people, inferred_roles, features) do
    # role_match * 0.5 + seniority_score * 0.3 + current_role_bonus * 0.2
    # Return top 3-10 with match scores
  end
end
```

**Effort**: 3-4 days

---

### Layer 6: Dashboard & API ⚠️ **PARTIAL**

| Component | v1.3 Status | v2.0 Requirement | Gap |
|-----------|------------|------------------|-----|
| **Company Panel** | ✅ Company intelligence displayed | ✅ Same | None |
| **Inferred Roles Panel** | ❌ Not implemented | 🎯 **NEW**: Role confidence bars with evidence | **MISSING** |
| **Candidate Shortlist Panel** | ❌ Not implemented | 🎯 **NEW**: 3-10 candidates with match scores + disclaimers | **MISSING** |
| **Probabilistic Disclaimers** | ❌ No disclaimers | 🎯 **NEW**: "⚠️ PROBABILISTIC INFERENCE (not confirmed visitor)" | **MISSING** |
| **Evidence Display** | ❌ No evidence tracking | 🎯 **NEW**: "Evidence: Viewed /pricing (3 min), /case-studies (2 min)" | **MISSING** |
| **Dashboard Routes** | ✅ `/dashboard/visitors`, `/visitor-intelligence` | ✅ Same routes, enhanced panels | ⚠️ Need UI updates |

**Status**: ⚠️ **40% COMPLETE** - Dashboard exists, new panels needed

**Implementation Needed**:
1. **Inferred Roles Panel** (LiveView component)
   ```heex
   <div class="inferred-roles-panel">
     <h3>Likely Roles (Inferred)</h3>
     <%= for role <- @inferred_roles do %>
       <div class="role-bar">
         <span><%= role.role %></span>
         <div class="confidence-bar" style="width: <%= role.confidence * 100 %>%"></div>
         <span><%= role.confidence * 100 %>%</span>
       </div>
       <ul class="evidence">
         <%= for evidence <- role.evidence do %>
           <li><%= evidence %></li>
         <% end %>
       </ul>
     <% end %>
   </div>
   ```

2. **Candidate Shortlist Panel** (LiveView component)
   ```heex
   <div class="candidate-shortlist-panel">
     <h3>Top Candidates (Public Data Match)</h3>
     <%= for candidate <- @candidates do %>
       <div class="candidate-card">
         <h4><%= candidate.name %> - <%= candidate.title %></h4>
         <span class="match-score"><%= candidate.match_score %>% match</span>
         <a href="<%= candidate.linkedin_url %>">LinkedIn →</a>
       </div>
     <% end %>
     <p class="disclaimer">⚠️ PROBABILISTIC INFERENCE (not confirmed visitor)</p>
   </div>
   ```

**Effort**: 3-4 days (UI + integration)

---

## 📦 Database Schema Changes

### Current Schema (v1.3)
```sql
✅ visitor_sessions (session_id, ip, company_data JSONB, ...)
✅ visitor_events (id, session_id, event_type, page_url, ...)
✅ visitor_candidates (id, session_id, email, name, title, linkedin_url, ...)
✅ visitor_inferences (id, session_id, epistemic_state, confidence, ...)
```

### Required Changes for v2.0

#### 1. Add `behavioral_features` JSONB column ⚠️
```sql
ALTER TABLE visitor_sessions
ADD COLUMN behavioral_features JSONB;

CREATE INDEX idx_behavioral_features_gin
ON visitor_sessions USING GIN (behavioral_features);
```

**Purpose**: Store extracted 25 features for role inference

**Effort**: 1 migration, 30 minutes

---

#### 2. Add `inferred_roles` JSONB column ⚠️
```sql
ALTER TABLE visitor_sessions
ADD COLUMN inferred_roles JSONB;

CREATE INDEX idx_inferred_roles_gin
ON visitor_sessions USING GIN (inferred_roles);
```

**Purpose**: Store probabilistic role confidence scores
```json
{
  "sales_leadership": {"confidence": 0.85, "evidence": ["viewed_pricing", "viewed_demo"]},
  "procurement": {"confidence": 0.60, "evidence": ["viewed_enterprise", "business_hours"]}
}
```

**Effort**: 1 migration, 30 minutes

---

#### 3. Add `match_score` to `visitor_candidates` ⚠️
```sql
ALTER TABLE visitor_candidates
ADD COLUMN match_score DECIMAL(5, 2);

CREATE INDEX idx_candidates_match_score
ON visitor_candidates (session_id, match_score DESC);
```

**Purpose**: Store candidate match percentage (0.00-100.00)

**Effort**: 1 migration, 30 minutes

---

## 🧪 Testing Requirements

### Unit Tests (NEW)

| Module | Tests Needed | Status |
|--------|--------------|--------|
| `FeatureExtractor` | 25 features × 2 tests = 50 tests | ❌ **MISSING** |
| `RoleInference` | 5 roles × 3 tests = 15 tests | ❌ **MISSING** |
| `CandidateScorer` | Scoring algorithm tests = 10 tests | ❌ **MISSING** |
| **Total New Tests** | **75 tests** | ❌ **0% COMPLETE** |

**Effort**: 2-3 days

---

### Integration Tests (NEW)

| Flow | Test Scenario | Status |
|------|---------------|--------|
| E2E Inference | Visit → Features → Roles → Candidates | ❌ **MISSING** |
| Dashboard Display | Roles panel + Candidates panel rendering | ❌ **MISSING** |
| Confidence Calibration | Validate confidence scores correlate with reality | ❌ **MISSING** |
| **Total Integration Tests** | **10-15 tests** | ❌ **0% COMPLETE** |

**Effort**: 2-3 days

---

## 💰 Cost Analysis: v1.3 → v2.0 Upgrade

| Category | v1.3 Current | v2.0 Target | Δ |
|----------|-------------|-------------|---|
| **Development** | $40K (done) | +$12K (3 weeks) | **+$12K** |
| **Infrastructure** | $450/month | $450/month | $0 |
| **IP Lookup** | $249/month | $249/month | $0 |
| **People Enrichment** | $200/month | $400/month | **+$200/month** |
| **Testing/QA** | Included | +$2K | **+$2K** |
| **TOTAL Year 1 Impact** | $70K | **+$16.4K** | **23% increase** |
| **Monthly Ops Impact** | $549 | $749 | **+$200/month** |

**Break-Even Analysis**:
- v1.3: 12 customers @ $49/month = $588
- v2.0: 15 customers @ $99/month = $1,485 (with higher pricing justified by unique value)

**ROI Justification**:
- 5-10x broader reach (25-40% vs 4-8% visitors get value)
- Unique market differentiation (visit-only inference)
- Higher pricing tier enabled ($99 vs $49)

---

## ⏱️ Implementation Roadmap

### Phase 1: Feature Extraction (Week 1)
**Duration**: 5 days
**Effort**: 40 hours

- [ ] **Day 1-2**: Implement `FeatureExtractor` module
  - Page intent signals (12 features)
  - Intensity signals (5 features)
  - Timing signals (3 features)
  - Company context (5 features)

- [ ] **Day 3**: Add `behavioral_features` JSONB column migration

- [ ] **Day 4**: Integrate feature extraction into Broadway pipeline

- [ ] **Day 5**: Unit tests for `FeatureExtractor` (50 tests)

**Deliverable**: All sessions have 25 behavioral features extracted

---

### Phase 2: Role Inference (Week 2)
**Duration**: 5 days
**Effort**: 40 hours

- [ ] **Day 1-2**: Implement `RoleInference` module
  - Weighted scoring for 5 roles
  - Confidence calculation
  - Evidence collection

- [ ] **Day 3**: Add `inferred_roles` JSONB column migration

- [ ] **Day 4**: Integrate role inference into pipeline

- [ ] **Day 5**: Unit tests + calibration with sample data (15 tests)

**Deliverable**: Sessions have probabilistic role inferences with evidence

---

### Phase 3: Candidate Scoring (Week 3)
**Duration**: 5 days
**Effort**: 40 hours

- [ ] **Day 1-2**: Implement `CandidateScorer` module
  - Match score algorithm
  - Top N selection
  - Role alignment scoring

- [ ] **Day 3**: Add `match_score` column to `visitor_candidates`

- [ ] **Day 4**: Integrate candidate scoring

- [ ] **Day 5**: Unit tests for scoring algorithm (10 tests)

**Deliverable**: Candidates have match scores (72%, 65%, 48%)

---

### Phase 4: Dashboard Enhancement (Week 4)
**Duration**: 5 days
**Effort**: 40 hours

- [ ] **Day 1-2**: Build Inferred Roles Panel (LiveView component)
  - Confidence bars
  - Evidence display
  - Flowbite UI styling

- [ ] **Day 3-4**: Build Candidate Shortlist Panel
  - Candidate cards with match scores
  - LinkedIn links
  - Probabilistic disclaimers

- [ ] **Day 5**: Integration tests + E2E flow testing (10-15 tests)

**Deliverable**: Production dashboard with 3 panels (Company + Roles + Candidates)

---

## 🚨 Critical Success Factors

### 1. Inference Accuracy Validation ⚠️

**Challenge**: Confidence scores must correlate with actual visitor identity

**Mitigation**:
- Beta test with 10 customers
- Track email confirmations vs inferred roles
- Calibrate weights based on real data
- Target: 50%+ of candidate shortlists should include actual visitor

**Effort**: 1-2 weeks post-deployment (included in budget)

---

### 2. Customer Education 📚

**Challenge**: Customers must understand probabilistic vs deterministic output

**Mitigation**:
- Clear dashboard disclaimers: "⚠️ PROBABILISTIC INFERENCE (not confirmed visitor)"
- Documentation explaining confidence scores
- Sales enablement materials
- Beta customer onboarding sessions

**Effort**: 3-4 days (documentation + materials)

---

### 3. GDPR Compliance Review 📋

**Challenge**: Ensure inference approach has documented legal basis

**Mitigation**:
- Legal review of probabilistic framing ($2K budget)
- Documented legitimate interest balancing test
- Transparent data processing disclosures
- Clear opt-out mechanisms

**Effort**: External legal review (2-3 days turnaround)

---

## 📊 Risk Assessment

| Risk | Likelihood | Impact | Mitigation |
|------|-----------|--------|------------|
| **Inference accuracy too low** | Medium | High | Beta testing + calibration |
| **Customer confusion on probabilistic output** | High | Medium | Clear disclaimers + education |
| **GDPR legal challenge** | Low | High | Legal review + documented basis |
| **People data quality insufficient** | Medium | Medium | Multi-source fallback chain |
| **Timeline overrun** | Medium | Medium | Phased delivery + MVP scope control |
| **Cost overrun** | Low | Medium | Fixed-scope contract + buffer |

---

## ✅ Go/No-Go Decision Criteria

### ✅ **GO** if:
- ✅ You want **unique market differentiation** (visit-only inference)
- ✅ You accept **3-4 week development timeline**
- ✅ You can fund **$16.4K additional investment**
- ✅ You're comfortable with **probabilistic output** (not deterministic)
- ✅ You can **educate customers** on confidence scores
- ✅ You want **5-10x broader reach** (25-40% vs 4-8%)
- ✅ You need **higher pricing justification** ($99 vs $49)

### ❌ **NO-GO** if:
- ❌ You prefer **deterministic certainty** over probabilistic inference
- ❌ You can't invest **additional $16.4K**
- ❌ You need **immediate launch** (can't wait 3-4 weeks)
- ❌ You're uncomfortable with **confidence scores** and disclaimers
- ❌ You prefer **simpler value proposition** (email → person)

---

## 📈 Expected Outcomes (v2.0 vs v1.3)

| Metric | v1.3 HARDENED | v2.0 PROBABILISTIC | Improvement |
|--------|---------------|-------------------|-------------|
| **Visitors Getting Value** | 4-8% | **25-40%** | **5-10x** |
| **Email Required** | Yes (person ID) | Optional (upgrade) | **Major UX win** |
| **Market Differentiation** | Weak (email = commodity) | **Strong (unique)** | **Competitive moat** |
| **Pricing Power** | $49/month (Starter) | **$99/month (Pro)** | **2x pricing** |
| **Commercial Appeal** | Moderate (honest but limited) | **High (unique + honest)** | **Sales enablement** |
| **GDPR Risk** | Low (documented) | **Low (inference-based)** | **Same safety** |
| **Customer Education Need** | Low (simple) | **Moderate (need explanation)** | **Trade-off accepted** |

---

## 🎯 Recommendation

**PROCEED with v2.0 Upgrade** ✅

**Rationale**:
1. **Unique Value**: No competitor offers visit-only decision-maker inference
2. **5-10x Reach**: 25-40% visitors get actionable intelligence (vs 4-8%)
3. **Pricing Power**: Justifies $99/month tier (vs $49)
4. **Manageable Risk**: 3-4 weeks, $16K, probabilistic framing is GDPR-defensible
5. **Commercial Differentiation**: Strong competitive moat vs email-dependent tools

**Trade-offs Accepted**:
- ⚠️ 3-4 weeks additional development
- ⚠️ $16.4K additional investment
- ⚠️ Need customer education on probabilistic output
- ⚠️ Inference accuracy depends on calibration (beta testing mitigates)

---

## 📋 Next Steps

### Immediate (Today)
1. **Decision**: Korcak approves v2.0 upgrade GO/NO-GO
2. **Budget**: Confirm $16.4K funding available
3. **Timeline**: Commit to 3-4 week development window

### Week 1 (Feature Extraction)
1. Start `FeatureExtractor` module implementation
2. Add `behavioral_features` JSONB migration
3. Integrate into Broadway pipeline
4. Unit testing (50 tests)

### Week 2 (Role Inference)
1. Implement `RoleInference` module
2. Add `inferred_roles` JSONB migration
3. Calibrate scoring weights
4. Unit testing (15 tests)

### Week 3 (Candidate Scoring)
1. Implement `CandidateScorer` module
2. Add `match_score` column
3. Integrate scoring pipeline
4. Unit testing (10 tests)

### Week 4 (Dashboard)
1. Build Inferred Roles Panel
2. Build Candidate Shortlist Panel
3. Integration testing (10-15 tests)
4. Production deployment

### Post-Deployment (Beta)
1. Onboard 10 beta customers
2. Collect inference accuracy data
3. Calibrate confidence scores
4. Iterate based on feedback

---

## 📊 Summary Statistics

**Current State (v1.3)**:
- ✅ 75% complete
- ✅ Production deployed
- ⚠️ Limited differentiation (email-dependent)
- ⚠️ 4-8% visitor value

**Target State (v2.0)**:
- 🎯 100% complete
- 🎯 Unique market positioning
- 🎯 25-40% visitor value
- 🎯 5-10x broader reach

**Investment Required**:
- 💰 $16.4K additional (23% increase)
- ⏱️ 3-4 weeks development
- 👥 1 developer + QA support

**Expected ROI**:
- 📈 2x pricing power ($99 vs $49)
- 📈 5-10x value reach
- 📈 Unique competitive moat
- 📈 Higher customer lifetime value

---

**Status**: ✅ **READY FOR GO/NO-GO DECISION**

**Next Action**: Korcak approval required to proceed

---

*Generated: 2025-12-17 by Claude Opus 4.1*
*Authority: ARCHER SUPREME*
*Document Type: Technical Gap Analysis + Implementation Roadmap*
*Platform Version: 5.7.0 (HAWKEYE INTEGRATION)*
