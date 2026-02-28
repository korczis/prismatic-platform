# Sparkline MVP Local QA Checklist

## Overview

This checklist provides manual verification steps for testing the complete Sparkline MVP locally. Use this alongside the automated smoke test script (`scripts/smoke_local.sh`) to ensure comprehensive coverage.

## Prerequisites

- [ ] Local server running on port 4002 (`mix phx.server`)
- [ ] Database migrated (`mix ecto.setup`)
- [ ] Assets compiled (`mix assets.deploy`)

## Quick Automated Test

Run the automated smoke test first:
```bash
chmod +x scripts/smoke_local.sh
./scripts/smoke_local.sh
```

## Manual QA Checklist

### 1. Landing Page & Navigation

- [ ] **Landing Page Loads**
  - Navigate to http://localhost:4002/
  - Verify clean layout with no errors
  - Check that "Sign Up" and "Log In" buttons are visible

- [ ] **Navigation Links**
  - [ ] "Sign Up" button navigates to `/auth/sign-up`
  - [ ] "Log In" button navigates to `/auth/log-in`
  - [ ] Logo/home link returns to landing page

### 2. Authentication Flow

#### 2.1 Sign Up
- [ ] **Registration Form**
  - Navigate to `/auth/sign-up`
  - [ ] Form displays email and password fields
  - [ ] Password requirements shown (if any)
  - [ ] Submit button enabled when form is valid

- [ ] **Successful Registration**
  - Enter unique email (e.g., `qa_test_{timestamp}@example.com`)
  - Enter valid password
  - [ ] Submitting redirects to `/app`
  - [ ] User is logged in automatically
  - [ ] Success message displayed

- [ ] **Registration Validation**
  - [ ] Duplicate email shows error
  - [ ] Invalid email format shows error
  - [ ] Weak password shows requirements

#### 2.2 Log In
- [ ] **Login Form**
  - Navigate to `/auth/log-in`
  - [ ] Form displays email and password fields
  - [ ] "Forgot Password?" link present (if implemented)

- [ ] **Successful Login**
  - Enter registered email and password
  - [ ] Submitting redirects to `/app`
  - [ ] Welcome message displayed

- [ ] **Login Validation**
  - [ ] Invalid credentials show error
  - [ ] Empty fields show validation errors

#### 2.3 Logout
- [ ] **Logout Function**
  - While logged in, find logout option
  - [ ] Clicking logout ends session
  - [ ] Redirects to landing page
  - [ ] Cannot access `/app` without logging in again

### 3. Main Application (`/app`)

#### 3.1 Content Analysis Page
- [ ] **Page Access**
  - Navigate to `/app` when logged in
  - [ ] Analysis form is displayed
  - [ ] No console errors

- [ ] **Text Analysis**
  - [ ] Content textarea accepts text input
  - [ ] Character counter updates (*/10,000)
  - [ ] Platform dropdown works (X, LinkedIn, Instagram, etc.)
  - [ ] "Analyze Content" button becomes enabled with valid input

- [ ] **Submit Analysis (Text Only)**
  - Enter sample text: "This is a test post for QA validation"
  - Select platform: X (Twitter)
  - Click "Analyze Content"
  - [ ] Loading state shown
  - [ ] Results displayed with:
    - [ ] Verdict (recommendation)
    - [ ] Confidence score
    - [ ] Viral potential percentage
    - [ ] Recommendations (if any)

- [ ] **Image Upload (Optional)**
  - [ ] Drag & drop zone visible
  - [ ] "Choose Image" button works
  - [ ] Accepted formats: PNG, JPEG, WebP
  - [ ] File size limit shown and enforced
  - [ ] Uploaded image can be removed
  - [ ] Error shown for invalid formats

- [ ] **Analysis with Image**
  - Upload valid image
  - Add text content
  - Submit analysis
  - [ ] Both text and image processed
  - [ ] Results include image analysis (if vision service available)

- [ ] **Clear Results**
  - After analysis, click clear/X button
  - [ ] Form resets
  - [ ] Can run new analysis

#### 3.2 Usage Page
- [ ] **Navigate to `/app/usage`**
  - [ ] Page loads without errors
  - [ ] Shows usage statistics or metrics
  - [ ] Displays analysis history (if any)
  - [ ] Shows quota/limits information

#### 3.3 Subscription Page
- [ ] **Navigate to `/app/subscription`**
  - [ ] Page loads without errors
  - [ ] Shows current plan (likely Free/Trial)
  - [ ] Displays available plans
  - [ ] Upgrade options visible (may not be functional in local)

#### 3.4 Settings Page
- [ ] **Navigate to `/app/settings`**
  - [ ] Page loads without errors
  - [ ] Shows user profile information
  - [ ] Email displayed correctly
  - [ ] Password change option available
  - [ ] Account deletion option present (use with caution)

### 4. API Endpoints (Optional Advanced Testing)

If you want to test the API directly:

#### 4.1 Get API Token
```bash
curl -X POST http://localhost:4002/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"your_test_email@example.com","password":"your_password"}'
```
Save the `access_token` from response.

#### 4.2 Test Analysis API
```bash
curl -X POST http://localhost:4002/api/sparkline/v1/analyze \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Test content for API validation",
    "platform": "x"
  }'
```

### 5. Error Handling & Edge Cases

- [ ] **Session Timeout**
  - [ ] After logout, trying to access `/app` redirects to login
  - [ ] Error message displayed appropriately

- [ ] **Invalid Routes**
  - [ ] `/app/nonexistent` shows 404 or redirects appropriately
  - [ ] API calls without auth return 401

- [ ] **Form Validation**
  - [ ] Cannot submit empty analysis
  - [ ] Character limits enforced (10,000 chars for content)
  - [ ] Image size limits enforced

### 6. Performance & Responsiveness

- [ ] **Page Load Times**
  - [ ] Landing page loads < 2 seconds
  - [ ] App pages load < 2 seconds
  - [ ] Analysis completes < 5 seconds (text only)

- [ ] **Responsive Design**
  - [ ] Test on different viewport sizes
  - [ ] Mobile layout works (if implemented)
  - [ ] Forms remain usable on smaller screens

## Known Limitations (Local Environment)

1. **Email Functionality**: Email confirmation/password reset may not work without SMTP configuration
2. **Payment Processing**: Billing/subscription upgrades won't process real payments locally
3. **Vision Analysis**: May fail if Anthropic API key not configured
4. **Rate Limiting**: May be disabled in development mode
5. **External Services**: Third-party integrations may be mocked or unavailable

## Test Data Cleanup

After testing, you may want to clean up test data:

```bash
# Connect to your local database
mix ecto.reset  # WARNING: This drops and recreates the database
```

## Reporting Issues

When reporting issues, include:
1. Steps to reproduce
2. Expected behavior
3. Actual behavior
4. Browser console errors (if any)
5. Server logs from terminal
6. Screenshots (if UI issue)

## Success Criteria

The MVP is considered working if:
- ✅ All authentication flows work (sign up, log in, log out)
- ✅ Content analysis works for text
- ✅ All main pages load without errors (`/app`, `/app/usage`, `/app/subscription`, `/app/settings`)
- ✅ No critical errors in browser console
- ✅ Automated smoke test passes

## Next Steps

After local QA:
1. Run automated test suite: `mix test`
2. Check code quality: `mix credo --strict`
3. Verify no compilation warnings: `mix compile --warnings-as-errors`
4. Deploy to staging for further testing

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
