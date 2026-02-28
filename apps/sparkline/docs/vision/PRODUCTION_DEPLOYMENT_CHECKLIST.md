# Vision Analysis Production Deployment Checklist

**Last Updated**: 2025-12-31
**Component**: Sparkline Vision Analysis
**Issue**: GitLab #1245

## Table of Contents
- [Pre-Deployment Requirements](#pre-deployment-requirements)
- [Deployment Steps](#deployment-steps)
- [Monitoring & Validation](#monitoring--validation)
- [Rollback Plan](#rollback-plan)
- [Emergency Procedures](#emergency-procedures)

---

## Pre-Deployment Requirements

### API Credentials

- [ ] **OpenAI API Key obtained**
  - [ ] Key has GPT-4V access enabled
  - [ ] Billing limits configured in OpenAI dashboard
  - [ ] Key tested in staging environment

- [ ] **Anthropic API Key obtained** (optional)
  - [ ] Claude 3 Opus access confirmed
  - [ ] API rate limits understood
  - [ ] Key tested in staging environment

### Environment Variables

- [ ] **Required variables configured**:
  ```bash
  VISION_ANALYSIS_ENABLED=false  # Start with disabled
  OPENAI_API_KEY=sk-...         # Required if using OpenAI
  ```

- [ ] **Optional variables reviewed**:
  ```bash
  VISION_PROVIDER=openai              # Default provider (openai/anthropic)
  VISION_MAX_COST=0.30                # Max USD per analysis
  VISION_RATE_LIMIT=100               # Analyses per hour
  VISION_MAX_CONCURRENT=5             # Concurrent analyses
  VISION_DAILY_COST_LIMIT=100.00      # Daily spending limit USD
  VISION_COST_ALERT_PERCENTAGE=0.80   # Alert at 80% of limit
  TESSERACT_PATH=/usr/bin/tesseract   # OCR binary path
  TESSERACT_LANG=eng                  # OCR language
  OCR_CONFIDENCE_THRESHOLD=0.70       # Min OCR confidence
  TRUTH_LAUNDERING_THRESHOLD=0.50     # Truth laundering detection
  OPENAI_MAX_TOKENS=1000              # Max tokens per request
  ANTHROPIC_MAX_TOKENS=1000           # Max tokens for Anthropic
  ```

### Infrastructure

- [ ] **Tesseract OCR installed**:
  ```bash
  # Verify installation
  tesseract --version

  # Install if needed (Ubuntu/Debian)
  apt-get install tesseract-ocr tesseract-ocr-eng

  # Install if needed (macOS)
  brew install tesseract
  ```

- [ ] **Cost monitoring configured**:
  - [ ] Daily cost tracking dashboard
  - [ ] Alert channels configured (email/Slack)
  - [ ] Budget alerts set in cloud provider

- [ ] **Rate limiting configured**:
  - [ ] Application-level rate limits set
  - [ ] API gateway rate limits configured
  - [ ] DDoS protection enabled

---

## Deployment Steps

### Phase 1: Initial Deployment (Feature Disabled)

1. [ ] **Deploy application with feature flag disabled**:
   ```bash
   VISION_ANALYSIS_ENABLED=false
   ```

2. [ ] **Verify deployment**:
   ```elixir
   # In production console
   Sparkline.Vision.FeatureFlags.status()
   # Should show enabled: false
   ```

3. [ ] **Test API connectivity**:
   ```elixir
   # Test OpenAI connection
   config = Sparkline.Vision.FeatureFlags.openai_config()
   # Verify API key is present
   ```

### Phase 2: Limited Rollout (10% Traffic)

4. [ ] **Enable for 10% of users**:
   ```bash
   VISION_ANALYSIS_ENABLED=true
   ```

   Use percentage-based rollout in application:
   ```elixir
   if FeatureFlags.enabled_for_user?(user_id, 10) do
     # Enable vision features
   end
   ```

5. [ ] **Monitor for 24 hours**:
   - [ ] Check error rates
   - [ ] Monitor API response times
   - [ ] Track cost accumulation
   - [ ] Review truth laundering detections

### Phase 3: Gradual Increase

6. [ ] **Increase to 25% traffic** (Day 2)
   - [ ] Update rollout percentage
   - [ ] Monitor metrics
   - [ ] Check cost projections

7. [ ] **Increase to 50% traffic** (Day 3)
   - [ ] Verify system stability
   - [ ] Review user feedback
   - [ ] Check API rate limits

8. [ ] **Increase to 100% traffic** (Day 4-5)
   - [ ] Full production enablement
   - [ ] Continue monitoring

---

## Monitoring & Validation

### Real-time Monitoring

- [ ] **Cost Tracking**:
  ```elixir
  # Check current daily spend
  Sparkline.Vision.CostTracker.daily_total()

  # Check if near limit
  Sparkline.Vision.CostTracker.near_limit?()
  ```

- [ ] **Error Rates**:
  ```elixir
  # Monitor vision analysis errors
  Sparkline.Vision.Metrics.error_rate()

  # Check specific provider errors
  Sparkline.Vision.Metrics.provider_errors(:openai)
  ```

- [ ] **Performance Metrics**:
  ```elixir
  # Average analysis time
  Sparkline.Vision.Metrics.avg_analysis_time()

  # Queue depth
  Sparkline.Vision.Metrics.queue_depth()
  ```

### Daily Validation

- [ ] **Cost Review**:
  - [ ] Total daily spend within budget
  - [ ] Cost per analysis reasonable
  - [ ] No unexpected spikes

- [ ] **Quality Metrics**:
  - [ ] OCR accuracy above threshold
  - [ ] Truth laundering detection rate
  - [ ] User satisfaction metrics

- [ ] **System Health**:
  - [ ] API rate limits not exceeded
  - [ ] Response times acceptable
  - [ ] Error rate below 1%

---

## Rollback Plan

### Immediate Rollback (< 1 minute)

1. [ ] **Disable feature flag**:
   ```bash
   # Update environment variable
   VISION_ANALYSIS_ENABLED=false

   # Or in application console
   Application.put_env(:sparkline, [Sparkline.Vision, :enabled], false)
   ```

2. [ ] **Verify disabled**:
   ```elixir
   Sparkline.Vision.FeatureFlags.enabled?()
   # Should return false
   ```

### Partial Rollback

- [ ] **Reduce traffic percentage**:
  ```elixir
  # Reduce from 100% to 10%
  # Update percentage in enabled_for_user? calls
  ```

- [ ] **Switch providers**:
  ```bash
  # Change from OpenAI to Anthropic
  VISION_PROVIDER=anthropic
  ```

- [ ] **Reduce rate limits**:
  ```bash
  VISION_RATE_LIMIT=10
  VISION_MAX_CONCURRENT=1
  ```

---

## Emergency Procedures

### High Cost Alert

**If daily spend exceeds 80% of limit**:

1. [ ] Review cost breakdown by user/feature
2. [ ] Identify anomalous usage patterns
3. [ ] Consider temporary rate limit reduction
4. [ ] Alert stakeholders

### API Provider Outage

**If OpenAI/Anthropic APIs are down**:

1. [ ] Switch to alternate provider:
   ```bash
   VISION_PROVIDER=anthropic  # If OpenAI is down
   ```

2. [ ] Enable fallback mode (OCR only):
   ```elixir
   Application.put_env(:sparkline, [Sparkline.Vision, :llm_fallback], false)
   ```

3. [ ] Notify users of degraded functionality

### Security Incident

**If API keys are compromised**:

1. [ ] **Immediate actions**:
   - [ ] Rotate API keys in provider dashboard
   - [ ] Update environment variables
   - [ ] Restart application

2. [ ] **Investigation**:
   - [ ] Review access logs
   - [ ] Check for unauthorized usage
   - [ ] Calculate potential cost impact

### Performance Degradation

**If response times exceed SLA**:

1. [ ] Reduce concurrent analyses:
   ```bash
   VISION_MAX_CONCURRENT=2
   ```

2. [ ] Implement request queuing
3. [ ] Scale infrastructure if needed
4. [ ] Consider caching frequent analyses

---

## Contact Information

### Primary Contacts

- **Product Owner**: [Name] - [Email/Slack]
- **Tech Lead**: [Name] - [Email/Slack]
- **DevOps**: [Name] - [Email/Slack]

### Escalation Path

1. On-call engineer
2. Tech lead
3. Engineering manager
4. CTO (for cost overruns > $1000)

### External Support

- **OpenAI Support**: support@openai.com
- **Anthropic Support**: support@anthropic.com
- **Status Pages**:
  - OpenAI: https://status.openai.com
  - Anthropic: https://status.anthropic.com

---

## Post-Deployment Review

### Week 1 Review

- [ ] Total analyses performed: _____
- [ ] Average cost per analysis: $_____
- [ ] Total cost: $_____
- [ ] Error rate: _____%
- [ ] Average response time: _____ms
- [ ] Truth laundering detections: _____
- [ ] User feedback summary: _____

### Optimization Opportunities

- [ ] Caching frequent analyses
- [ ] Batch processing optimizations
- [ ] Provider selection logic
- [ ] Cost reduction strategies
- [ ] Performance improvements

### Lessons Learned

- [ ] What went well:
- [ ] What could be improved:
- [ ] Action items for next deployment:

---

**Document Status**: Ready for deployment
**Next Review**: After Phase 1 deployment
**Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
