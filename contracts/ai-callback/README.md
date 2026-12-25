# ai-callback（已退役）

本目录保留历史 schema / 签名说明，仅作档案。

自 2026-12-25 起，BeautyPrint 不再运行 Python AI 服务，也不再调用 `POST /internal/v1/ai-callbacks`。
Laravel Queue Worker 直接调用智谱并更新 `ai_tasks`。详见 `docs/decisions/2026-12-25-laravel-zhipu-direct.md`。
