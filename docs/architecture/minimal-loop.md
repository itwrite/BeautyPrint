# 最小闭环（本阶段）

```text
iOS / curl
  → POST /api/v1/auth/login
  → POST /api/v1/customers
  → POST /api/v1/customers/{id}/photos
  → POST /api/v1/designs
  → POST /api/v1/designs/{id}/ai-generate
       Laravel 落库 status=queued
       Queue Worker → 读取本地照片 → 调用智谱 glm-4.6v
       校验 left/right_brow_path（归一化 0..1 路径命令）
       写入 ai_tasks.result_payload（succeeded）或 error_*（failed）
  → GET /api/v1/ai-tasks/{id}
```

成功结果：`is_mock: false`、`provider: ZhipuGLM`、`model_version` 为所用模型名。不会把示意几何当成成功结果。

2026-12-25 起不再经过 Python AI 服务，也不再使用 `/internal/v1/ai-callbacks`。
