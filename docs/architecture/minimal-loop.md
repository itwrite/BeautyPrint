# 最小闭环（本阶段）

```text
iOS / curl
  → POST /api/v1/auth/login
  → POST /api/v1/customers
  → POST /api/v1/customers/{id}/photos
  → POST /api/v1/designs
  → POST /api/v1/designs/{id}/ai-generate
       Laravel 落库 status=queued
       Queue Worker → 读取本地照片 → Laravel AI SDK 眉形设计助手 BrowDesignAgent → 智谱 glm-4.6v
       校验 left/right_brow_path（归一化 0..1 路径命令）
       写入 ai_tasks.result_payload（succeeded）或 error_*（failed）
  → GET /api/v1/ai-tasks/{id}
```

成功结果：`is_mock: false`、`provider: ZhipuGLM`、`model_version` 为所用模型名。不会把示意几何当成成功结果。

2026-12-25 起不再经过 Python AI 服务，也不再使用 `/internal/v1/ai-callbacks`。

同日改为通过官方 Laravel AI SDK（`laravel/ai`）调用智谱：`SubmitAiTaskJob` → `AiTaskDispatcher` → `ZhipuBrowGenerator` → `App\Ai\Agents\BrowDesignAgent`。助手使用 `config/ai.php` 中的 `zhipu` 提供方（`openai-compatible` 驱动，地址为 `ZHIPU_BASE_URL`），以图片附件发送照片，并通过 `providerOptions()` 设置 `thinking: disabled`。见 `docs/decisions/2026-12-25-laravel-ai-sdk-agent.md`。
