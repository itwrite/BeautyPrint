# Contracts

共用约定，不含任一端业务实现。

| 目录 | 内容 |
|---|---|
| `design-schema/` | 统一设计数据模型 JSON Schema |
| `api/` | iOS → Laravel `/api/v1` 最小闭环 OpenAPI 草稿 |
| `ai-callback/` | **已退役**：原 Laravel ↔ Python 签名回调约定（2026-12-25 起 Laravel 直连智谱，不再使用回调） |

AI 任务结果由 Laravel 写入 `ai_tasks`，iOS 通过 `GET /api/v1/ai-tasks/{id}` 读取。
