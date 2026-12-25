# 2026-12-25：用 Laravel AI SDK 创建眉形设计助手

## 决定

- 安装官方 Laravel AI SDK `laravel/ai`（v1.7.0，支持 Laravel 12）。
- 用 `php artisan make:agent BrowDesignAgent` 创建眉形设计助手：`laravel/app/Ai/Agents/BrowDesignAgent.php`。
- 助手通过 SDK 的 `openai-compatible` 驱动调用智谱。`config/ai.php` 新增提供方 `zhipu`：`url` 取 `ZHIPU_BASE_URL`，`key` 取 `ZHIPU_API_KEY`（仅本地 `.env`，不入库）。
- 顾客照片作为 SDK 图片附件随提示词发送。
- 助手实现 `HasProviderOptions`，返回 `thinking: {type: enabled}`。开启思考后眉毛定位更接近真实眉毛，JSON 仍在 `content` 中返回。
- 助手的系统提词 `instructions()` 按生产标准编写，包含坐标系、左右定义、轮廓要求、模板、输出格式、拒答规则和自检；每次请求只传模板和图片信息。
- `ZhipuBrowGenerator` 不再用 HTTP 客户端直接请求智谱，改为调用 `BrowDesignAgent`，然后解析并校验返回的左右眉路径。

## 不变的部分

- iOS 仍只调用 Laravel：`POST .../ai-generate` 创建任务，轮询 `GET /api/v1/ai-tasks/{id}`。
- 结果字段不变：`provider: ZhipuGLM`、`is_mock: false`、`left_brow_path`、`right_brow_path`。
- 不恢复 Python AI 服务。

## 说明

- SDK 发布的 `agent_conversations` / `agent_conversation_messages` 迁移用于多轮对话存储；当前眉形生成是单次调用，不依赖对话记录。
- 换成 SDK 助手只改变调用方式，不改变模型返回坐标的质量。眉形路径与照片中眉毛的贴合程度仍需单独改进。
