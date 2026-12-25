# BeautyPrint Laravel

业务后端与数据权威。iOS 只调用本服务的 `/api/v1`。

## AI 眉形生成

Queue Worker 执行 `SubmitAiTaskJob`：读取本地已存照片，先由 **人脸定位助手** `BrowFaceLocateAgent` 取正脸区域，再由 **眼睛定位助手** `BrowEyeLocateAgent` 定位双眼，按眼位裁切左右眉区，最后由 **单眉轮廓助手** `BrowDesignAgent` 对每个裁切图调用智谱 Coding 接口（默认 `glm-5.3-flash`）返回毛发闭合轮廓；服务端把裁切坐标映射回整图 0–1 路径后写入 `ai_tasks`。最终轮廓一律来自模型，本地只做裁切与坐标映射。

环境变量（写在 gitignored 的 `.env`）：

| 变量 | 说明 |
|---|---|
| `ZHIPU_API_KEY` | 智谱 API Key（必填才能真实生成） |
| `ZHIPU_BASE_URL` | 默认 `https://open.bigmodel.cn/api/coding/paas/v4` |
| `ZHIPU_MODEL` | 默认 `glm-5.3-flash` |

调用方式：使用官方 Laravel AI SDK（`laravel/ai` ^1.7，支持 Laravel 12）。

- 助手类：`app/Ai/Agents/BrowDesignAgent.php`（`php artisan make:agent BrowDesignAgent` 创建）。
- 提供方：`config/ai.php` 中的 `zhipu`，驱动为 `openai-compatible`，`url` 取 `ZHIPU_BASE_URL`，`key` 取 `ZHIPU_API_KEY`。
- 照片通过 SDK 的图片附件（`Laravel\Ai\Files\Image::fromBase64`）随提示词发送。
- 助手实现 `HasProviderOptions`，在请求体中加入 `thinking: {type: enabled}`。开启思考后眉毛定位更接近真实眉毛，JSON 仍在 `content` 中返回。
- 生产级提词写在 `BrowDesignAgent::instructions()`：角色、归一化坐标系（左上角原点、y 向下）、以观看者为准的左右定义、眉毛解剖约束、六个模板、输出格式、不可用照片的拒答格式和输出前自检。`ZhipuBrowGenerator::buildPrompt()` 只补充本次模板和图片尺寸。模型返回 `usable: false` 时任务以 `photo_not_usable` 失败，不会用示意眉形代替。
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
