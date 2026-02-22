# Sparkline Fly.io Deployment Validation Checklist

## Deployment Status: ✅ DEPLOYED

Sparkline backend has been successfully deployed to Fly.io at `https://sparkline.fly.dev`

## Manual Validation Steps

### 1. Health Endpoints ✅

Test all health check endpoints in your browser or with curl:

```bash
# Basic health check
curl https://sparkline.fly.dev/health

# Ready check (app + database)
curl https://sparkline.fly.dev/health/ready

# Liveness check
curl https://sparkline.fly.dev/health/live

# Version information
curl https://sparkline.fly.dev/health/version

# Metrics
curl https://sparkline.fly.dev/health/metrics
```

**Expected Response**: All should return `200 OK` with JSON response

### 2. OpenAPI Specification ✅

Verify the OpenAPI spec is accessible:

```bash
# Get OpenAPI JSON spec
curl https://sparkline.fly.dev/api/openapi | jq .

# Or open in browser:
open https://sparkline.fly.dev/api/openapi
```

**Expected Response**: Complete OpenAPI 3.0 specification with all endpoints documented

### 3. Swagger UI ✅

Access the interactive API documentation:

```bash
open https://sparkline.fly.dev/api/swaggerui
```

**Expected Result**:
- Swagger UI interface loads
- All API endpoints are documented
- "Authorize" button is visible for testing authenticated endpoints
- Can test endpoints directly from the UI

### 4. CORS Configuration ✅

Test CORS preflight from Lovable domain:

```bash
curl -X OPTIONS \
  -H "Origin: https://app.lovable.dev" \
  -H "Access-Control-Request-Method: POST" \
  -H "Access-Control-Request-Headers: content-type,authorization" \
  -I \
  https://sparkline.fly.dev/api/sparkline/v1/analyze
```

**Expected Headers in Response**:
```
access-control-allow-origin: https://app.lovable.dev
access-control-allow-methods: GET, POST, PUT, PATCH, DELETE, OPTIONS
access-control-allow-headers: authorization, content-type, accept, origin, user-agent, cache-control, x-requested-with
access-control-max-age: 3600
```

### 5. Authentication Flow ✅

Test the complete auth workflow:

#### 5.1 Register New User

```bash
curl -X POST https://sparkline.fly.dev/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -d '{
    "user": {
      "email": "test@example.com",
      "password": "SecurePassword123!"
    }
  }'
```

**Expected Response**: User created with access token

#### 5.2 Login

```bash
curl -X POST https://sparkline.fly.dev/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test@example.com",
    "password": "SecurePassword123!"
  }'
```

**Expected Response**:
```json
{
  "access_token": "eyJhbGci...",
  "refresh_token": "eyJhbGci...",
  "expires_in": 3600
}
```

#### 5.3 Access Protected Endpoint

```bash
# Use the access_token from login response
TOKEN="your_access_token_here"

curl -X GET https://sparkline.fly.dev/api/v1/me \
  -H "Authorization: Bearer $TOKEN"
```

**Expected Response**: User profile information

### 6. Analysis Endpoint (Text Only) ✅

Test the main analysis endpoint with text:

```bash
curl -X POST https://sparkline.fly.dev/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Exciting new product launch! Our revolutionary AI platform helps teams collaborate better.",
    "platform": "x"
  }'
```

**Expected Response**: Complete analysis with viral potential, traits, recommendations

### 7. Multipart Upload (Text + Image) ✅

Test analysis with image upload:

```bash
# Create test form data with image
curl -X POST https://sparkline.fly.dev/api/sparkline/v1/analyze \
  -H "Content-Type: multipart/form-data" \
  -F "content=Check out this amazing visualization!" \
  -F "platform=linkedin" \
  -F "image=@/path/to/test-image.png"
```

**Expected Response**:
- Analysis includes vision analysis section
- Vision metadata with OCR confidence, visual quality scores
- Combined text + image analysis results

### 8. Lovable Integration Test 🎯

Test from Lovable frontend (JavaScript):

```javascript
// Test CORS and OpenAPI access
const openApiResponse = await fetch('https://sparkline.fly.dev/api/openapi');
const spec = await openApiResponse.json();
console.log('OpenAPI spec loaded:', spec.info);

// Register user
const registerResponse = await fetch('https://sparkline.fly.dev/api/v1/auth/register', {
  method: 'POST',
  headers: {
    'Content-Type': 'application/json',
  },
  body: JSON.stringify({
    user: {
      email: 'lovable-test@example.com',
      password: 'SecurePassword123!'
    }
  })
});

const { access_token } = await registerResponse.json();

// Analyze content
const analysisResponse = await fetch('https://sparkline.fly.dev/api/sparkline/v1/analyze', {
  method: 'POST',
  headers: {
    'Content-Type': 'application/json',
    'Authorization': `Bearer ${access_token}`
  },
  body: JSON.stringify({
    content: 'Your content to analyze',
    platform: 'x'
  })
});

const analysis = await analysisResponse.json();
console.log('Analysis result:', analysis);
```

**Expected Result**: No CORS errors, successful API calls

## Deployment Configuration Summary

### Infrastructure
- **Platform**: Fly.io
- **URL**: https://sparkline.fly.dev
- **Region**: San Jose (sjc)
- **Port**: 8080
- **SSL/TLS**: Automatic (Fly.io managed)

### Features Enabled
- ✅ CORS for Lovable domains
- ✅ OpenAPI specification at `/api/openapi`
- ✅ Swagger UI at `/api/swaggerui`
- ✅ JWT authentication with Guardian
- ✅ Multipart/form-data support for image uploads
- ✅ Health check endpoints
- ✅ Automatic database migrations on deploy
- ✅ Vision analysis (Anthropic Claude)
- ✅ Production error handling

### Environment Variables Set
- `PHX_SERVER=true`
- `PHX_HOST=sparkline.fly.dev`
- `PORT=8080`
- `SECRET_KEY_BASE` (from secrets)
- `DATABASE_URL` (from Postgres attachment)
- `ANTHROPIC_API_KEY` (from secrets)
- `GUARDIAN_SECRET_KEY` (from secrets)

## Troubleshooting

### Issue: CORS errors from Lovable

**Solution**: Verify origin is in allowed list
```bash
# Check CORS headers
curl -I -X OPTIONS \
  -H "Origin: https://your-lovable-domain.lovable.dev" \
  https://sparkline.fly.dev/api/sparkline/v1/analyze
```

### Issue: 500 errors on analysis

**Check logs**:
```bash
flyctl logs --app sparkline
```

**Common causes**:
- Missing `ANTHROPIC_API_KEY` secret
- Database connection issues
- Invalid image URL/format

### Issue: Authentication fails

**Check**:
1. JWT secret is set: `flyctl secrets list --app sparkline`
2. Database is accessible: `flyctl postgres connect -a sparkline-db`
3. User table exists: Run migrations manually if needed

### Issue: Health check fails

**Solution**: Check app status
```bash
flyctl status --app sparkline
flyctl logs --app sparkline
```

## Success Criteria ✅

All of the following should be true:

- [ ] Health endpoint returns 200 OK
- [ ] OpenAPI spec loads without errors
- [ ] Swagger UI displays all endpoints
- [ ] CORS headers present for Lovable origins
- [ ] User registration works
- [ ] User login returns valid JWT token
- [ ] Analysis endpoint accepts text-only requests
- [ ] Analysis endpoint accepts multipart image uploads
- [ ] No CORS errors when calling from Lovable frontend
- [ ] Database migrations ran successfully
- [ ] Application logs show no critical errors

## Next Steps

Once all validation steps pass:

1. **Share API URL with Lovable**: `https://sparkline.fly.dev`
2. **Share OpenAPI Spec URL**: `https://sparkline.fly.dev/api/openapi`
3. **Configure Lovable Integration**: Use the Swagger UI for testing and reference
4. **Monitor Deployment**: `flyctl dashboard --app sparkline`

## Support Commands

```bash
# View real-time logs
flyctl logs -a sparkline -f

# Check app status
flyctl status -a sparkline

# Scale if needed
flyctl scale count 2 -a sparkline

# SSH into instance
flyctl ssh console -a sparkline

# Restart application
flyctl apps restart sparkline
```

---

**Deployment completed successfully!** 🚀

The Sparkline backend is now ready for integration with Lovable frontend.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
