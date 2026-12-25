# BeautyPrint Laravel

业务后端与数据权威。iOS 只调用本服务的 `/api/v1`。

## AI 眉形生成

Queue Worker 执行 `SubmitAiTaskJob`：读取本地已存照片，交给 **Laravel AI SDK 眉形设计助手** `App\Ai\Agents\BrowDesignAgent`（`laravel/ai`），由助手把照片作为图片附件发给智谱 Coding 接口（默认 `glm-4.6v`），再校验左右眉归一化路径后写入 `ai_tasks`。

环境变量（写在 gitignored 的 `.env`）：

| 变量 | 说明 |
|---|---|
| `ZHIPU_API_KEY` | 智谱 API Key（必填才能真实生成） |
| `ZHIPU_BASE_URL` | 默认 `https://open.bigmodel.cn/api/coding/paas/v4` |
| `ZHIPU_MODEL` | 默认 `glm-4.6v` |

调用方式：使用官方 Laravel AI SDK（`laravel/ai` ^1.7，支持 Laravel 12）。

- 助手类：`app/Ai/Agents/BrowDesignAgent.php`（`php artisan make:agent BrowDesignAgent` 创建）。
- 提供方：`config/ai.php` 中的 `zhipu`，驱动为 `openai-compatible`，`url` 取 `ZHIPU_BASE_URL`，`key` 取 `ZHIPU_API_KEY`。
- 照片通过 SDK 的图片附件（`Laravel\Ai\Files\Image::fromBase64`）随提示词发送。
- 助手实现 `HasProviderOptions`，在请求体中加入 `thinking: {type: disabled}`，避免 `glm-4.6v` 只返回思考内容。
- `app/Services/ZhipuBrowGenerator.php` 负责读取照片、组织提示词、调用助手并校验返回的 JSON 路径；它不再自己用 HTTP 客户端请求智谱。
- SDK 发布的 `agent_conversations` 迁移只用于多轮对话存储，当前眉形生成不使用对话记录。

原 Python AI 服务与 HMAC 回调已删除。

## 本地

```bash
# 仓库根目录
../scripts/setup-local.sh
# 填写 ZHIPU_API_KEY
../scripts/run-local.sh
```

Demo：`demo@beautyprint.local` / `password`
