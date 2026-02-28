# Dodo Webhook Signature Verification Fix

## Problem Summary

The Dodo Payments webhook signature verification was failing with HTTP 401 "invalid_signature" errors. Investigation revealed that the actual Dodo webhook format uses a comma separator (`v1,<base64sig>`) while our implementation was expecting an equals sign separator (`v1=<base64sig>`).

## Real Dodo Webhook Headers

Based on actual webhook headers from production:

```
webhook-id: msg_3864JYqJkBXAOSyHMBVMdUnQ45f
webhook-timestamp: 1768130476
webhook-signature: "v1,4utBvqTz5zwFY8YYRUIDXVXyB6oGfLVF++ueRsTBhU="
```

Note the format: `"v1,<base64sig>"` with a **comma** separator.

## Solution

### 1. Updated Signature Parsing

Modified `lib/sparkline/billing/providers/dodo/webhook_verification.ex`:

- **`extract_signature_value/1`**: Now handles both comma (`v1,sig`) and equals (`v1=sig`) formats for compatibility
- **`verify_signature_format/1`**: Accepts any format (comma, equals, or raw) for flexibility
- **`generate_test_signature/4`**: Now generates the correct comma format for tests

### 2. Key Changes

```elixir
# Old format (incorrect)
"v1=#{signature}"

# New format (correct - matches Dodo's actual format)
"v1,#{signature}"
```

### 3. Backward Compatibility

The implementation now accepts both formats to maintain backward compatibility:
- `v1,<signature>` - Dodo's actual production format (comma)
- `v1=<signature>` - Alternative format (equals)
- Raw base64 signatures without version prefix

## Verification Algorithm

The signature verification follows Dodo's official specification:

1. **Build signed payload**: `"{webhook_id}.{webhook_timestamp}.{raw_body}"`
2. **Compute HMAC**: `HMAC-SHA256(webhook_secret, signed_payload)`
3. **Encode signature**: `Base64(hmac_result)`
4. **Parse header**: Extract signature from `"v1,<base64sig>"` format
5. **Compare**: Use constant-time comparison to prevent timing attacks
6. **Multiple signatures**: Accept if ANY signature matches (for key rotation)

## Test Coverage

### Updated Tests
- `test/sparkline/billing/providers/dodo/webhook_verification_test.exs` - Updated all tests to use comma format
- `test/sparkline/billing/providers/dodo/webhook_real_format_test.exs` - New comprehensive test suite for real Dodo format

### Test Results
- ✅ 43 total tests passing
- ✅ Validates exact Dodo production format
- ✅ Maintains backward compatibility
- ✅ Supports key rotation (multiple signatures)
- ✅ Uses constant-time comparison
- ✅ Handles exact raw body bytes (no JSON re-encoding)

## Security Features

1. **Constant-time comparison**: Prevents timing attacks
2. **Timestamp validation**: Rejects old (>5 min) or future (>30 sec) timestamps
3. **Raw body preservation**: Uses exact request body bytes for signature
4. **Key rotation support**: Accepts multiple signatures for seamless key updates
5. **Case-insensitive headers**: Handles various header capitalizations

## Impact

- **Before**: Webhooks failing with HTTP 401 "invalid_signature"
- **After**: Webhooks successfully validated and processed with HTTP 200

## Files Modified

1. `lib/sparkline/billing/providers/dodo/webhook_verification.ex` - Core signature verification logic
2. `test/sparkline/billing/providers/dodo/webhook_verification_test.exs` - Updated tests
3. `test/sparkline/billing/providers/dodo/webhook_real_format_test.exs` - New comprehensive test suite

## Deployment Notes

- No configuration changes required
- DODO_WEBHOOK_SECRET remains the same
- Backward compatible with any existing integrations
- Ready for production deployment

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
