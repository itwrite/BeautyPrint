> **已退役（2026-12-25）**：Laravel 已直连智谱，不再使用服务间 HMAC 回调。

# Laravel ↔ Python service signature

Shared secret env name: `AI_SERVICE_SHARED_SECRET` (both sides).

## Headers

- `X-Service-Timestamp`: Unix epoch seconds (string)
- `X-Service-Signature`: hex-encoded HMAC-SHA256
- `X-Request-Id`: correlation id (optional but recommended)

## Payload

```text
HMAC_SHA256(secret, "{timestamp}." + raw_request_body)
```

## Rules

- Reject if absolute clock skew exceeds 300 seconds.
- Callbacks are idempotent on `(task_id, ai_job_id, status)`.
- Only legal AI task state transitions are accepted by Laravel.
- iOS never calls Python; Python never opens Laravel MySQL.
