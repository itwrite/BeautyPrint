# 最小闭环（本阶段）

```text
iOS / curl
  → POST /api/v1/auth/login
  → POST /api/v1/customers
  → POST /api/v1/customers/{id}/photos
  → POST /api/v1/designs
  → POST /api/v1/designs/{id}/ai-generate
       Laravel 落库 status=queued
       Queue Worker → POST Python /internal/v1/brow-design-tasks (HMAC)
       Python 立即 accepted，BackgroundTasks 跑 MockProvider
       Python → POST Laravel /internal/v1/ai-callbacks (HMAC, 幂等)
  → GET /api/v1/ai-tasks/{id}
```

MockProvider 输出带 `is_mock: true` 与 `provider: MockProvider`，不得当作真实 AI 结果。
