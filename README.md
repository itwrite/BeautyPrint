# BeautyPrint

纹绣 AI 设计与专业打印系统。仓库按两端独立工程组织。

| 目录 | 职责 |
|---|---|
| `ios/` | Swift + SwiftUI 原生客户端（只调 Laravel） |
| `laravel/` | 业务后端、数据权威，并通过 Laravel AI SDK 眉形设计助手调用智谱大模型（`/api/v1`） |
| `contracts/` | 共用 schema / API 约定 |
| `docs/` | 任务书与架构决策 |
| `scripts/` | 本地安装与联调 |

## 架构边界

- iOS → 只调用 Laravel
- Laravel → Laravel AI SDK 眉形设计助手（`app/Ai/Agents/BrowDesignAgent`）调用智谱 GLM 视觉大模型，落库 AI 任务结果
- 已移除独立的 Python AI 服务（见 `docs/decisions/2026-12-25-laravel-zhipu-direct.md`）

## 本机快速开始（Linux 开发机）

```bash
./scripts/setup-local.sh
# 在 laravel/.env 填写 ZHIPU_API_KEY=...（不要提交）
# 终端 1
./scripts/run-local.sh
# 终端 2
./scripts/e2e-minimal-loop.sh
```

端口被占用时可以改：

```bash
LARAVEL_PORT=8010 ./scripts/run-local.sh
LARAVEL_PORT=8010 ./scripts/e2e-minimal-loop.sh
```

iOS App 的登录页，以及登录后右上角的「接口地址」，可以改 Laravel 地址并保存。模拟器填 `http://127.0.0.1:<端口>`，真机填 Mac 的局域网 IP 和端口。

本地默认使用 **SQLite**，不依赖本机 MySQL / Docker / Redis。

Demo 账号：`demo@beautyprint.local` / `password`

## 测试

```bash
cd laravel && php artisan test --filter=MinimalAiLoopTest
```

## 当前完成情况

已打通最小闭环（Laravel AI SDK 助手调用智谱）：

上传照片 → 创建 AI 任务 → Queue Worker 读本地照片 → 眉形设计助手经 Laravel AI SDK 调用智谱 `glm-4.6v` → 校验眉形路径 → 查询结果。

成功结果：`provider: ZhipuGLM`、`is_mock: false`、`model_version` 为模型名。模型失败或路径不可用时任务标记为 `failed`，不会静默写成示意几何。

iOS 源码与 Xcode 工程已创建。真机需要在 Xcode 中 Run。

## 待确认（任务书第 18 节）

见 `docs/decisions/open-questions.md`。确认前不写成已定结论。
