# BeautyPrint

纹绣 AI 设计与专业打印系统。仓库按三端独立工程组织。

| 目录 | 职责 |
|---|---|
| `ios/` | Swift + SwiftUI 原生客户端（只调 Laravel） |
| `laravel/` | 业务后端与数据权威（`/api/v1`） |
| `ai-service/` | Python AI 推理服务（MockProvider 占位） |
| `contracts/` | 三端共用 schema / 签名约定 |
| `docs/` | 任务书与待确认事项 |
| `scripts/` | 本地安装与联调 |

## 架构边界

- iOS → 只调用 Laravel
- Laravel → 调度 Python，并接收签名回调
- Python → 不连接 Laravel MySQL，不做业务落库

## 本机快速开始（Linux 开发机）

```bash
./scripts/setup-local.sh
# 终端 1
./scripts/run-local.sh
# 终端 2
./scripts/e2e-minimal-loop.sh
```

端口被占用时可以改：

```bash
LARAVEL_PORT=8010 AI_PORT=8091 ./scripts/run-local.sh
LARAVEL_PORT=8010 AI_PORT=8091 ./scripts/e2e-minimal-loop.sh
```

iOS App 的登录页，以及登录后右上角的「接口地址」，可以改 Laravel 地址并保存。模拟器填 `http://127.0.0.1:<端口>`，真机填 Mac 的局域网 IP 和端口。

本地默认使用 **SQLite**，不依赖本机 MySQL / Docker / Redis。

Demo 账号：`demo@beautyprint.local` / `password`

## 测试

```bash
cd laravel && php artisan test --filter=MinimalAiLoopTest
cd ai-service && .venv/bin/pytest -q
```

## 当前完成情况

已打通最小闭环（Laravel + Python，MockProvider）：

上传照片 → 创建 AI 任务 → Python 接收处理 → 签名回调 → 查询结果。

iOS 源码与 Xcode 工程已创建，**未在本机编译**（无 Swift/Xcode）。

AI 结果目前来自 **MockProvider**，不是真实模型输出。

## 待确认（任务书第 18 节）

见 `docs/decisions/open-questions.md`。确认前不写成已定结论。
