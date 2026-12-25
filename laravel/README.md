# Laravel 业务后端

全系统业务数据的唯一管理中心。本工程独立于 `ai-service/`，不执行 AI 模型推理。

对外 API 前缀：`/api/v1`  
内部回调：`/internal/v1/ai-callbacks`（服务签名校验 + 幂等）

## 本机要求

- PHP 8.2+（当前验证环境为 PHP 8.4）
- Composer
- SQLite（默认本地开发；生产可用 MySQL，本机未依赖 MySQL 服务）

## 配置

```bash
cp .env.example .env
# 或运行仓库根目录 scripts/setup-local.sh
php artisan key:generate
touch database/database.sqlite
php artisan migrate
php artisan db:seed
```

关键环境变量：

| 变量 | 用途 |
|---|---|
| `AI_SERVICE_BASE_URL` | Python AI 服务地址，默认 `http://127.0.0.1:8090` |
| `AI_SERVICE_SHARED_SECRET` | 与 Python 共用的 HMAC 密钥 |
| `AI_CALLBACK_PUBLIC_BASE_URL` | Python 回调 Laravel 时使用的基址 |
| `QUEUE_CONNECTION=database` | 本地用数据库队列投递 AI 任务 |

Demo 账号（仅本地）：`demo@beautyprint.local` / `password`

## 启动

```bash
php artisan serve --host=127.0.0.1 --port=8000
php artisan queue:work
```

或使用仓库 `scripts/run-local.sh` 同时启动 Laravel、队列与 Python。

## 测试

```bash
php artisan test --filter=MinimalAiLoopTest
```

## 最小闭环已实现

1. `POST /api/v1/auth/login`
2. `POST /api/v1/customers`
3. `POST /api/v1/customers/{id}/photos`（本地磁盘存储，对象存储签名 URL 的本地替代）
4. `POST /api/v1/designs`
5. `POST /api/v1/designs/{id}/ai-generate` → 队列投递 Python
6. `POST /internal/v1/ai-callbacks`（验签、状态机、幂等）
7. `GET /api/v1/ai-tasks/{public_id}`

## 未完成

- 完整任务书第 10 节实体（模板、打印、导出等）尚未建表
- 真实对象存储短时签名 URL
- 人脸分析 / 模板管理 / SVG·PDF / 打印记录
- 生产级鉴权与限流 hardening
