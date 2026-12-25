# 2026-12-25：Laravel 直连智谱，移除 Python AI 服务

## 决定

- 眉形生成由 **Laravel 直接调用智谱 GLM 视觉大模型**（Coding 接口，默认 `glm-4.6v`）。
- **删除** 仓库中的 `ai-service/`（Python FastAPI）以及 Laravel ↔ Python 的 HMAC 回调链路。
- iOS 仍只调用 Laravel：`POST .../ai-generate` + 轮询 `GET /api/v1/ai-tasks/{id}`。

## 原因

- Python 服务此前并未做本地人脸/矢量算法，只返回 Mock 示意眉形；若再让它去调智谱，只是多一跳，仍消耗 token。
- 用户确认采用 Laravel 直连；本地跑算法才值得保留独立 Python 服务。
- 当时未引入 `laravel/ai`，由 `ZhipuBrowGenerator` 用 Laravel HTTP 客户端直连智谱。此后已改为 Laravel AI SDK 助手，见 `docs/decisions/2026-12-25-laravel-ai-sdk-agent.md`。

## 影响

- `scripts/run-local.sh` / `setup-local.sh` / `e2e-minimal-loop.sh` 不再启动或探测 8090。
- 配置改为 `ZHIPU_API_KEY` 等（仅本地 `.env`，不入库）。
- 文档与 `contracts/ai-callback/` 标注为已退役。
