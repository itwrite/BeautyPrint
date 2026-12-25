# BeautyPrint Laravel

业务后端与数据权威。iOS 只调用本服务的 `/api/v1`。

## AI 眉形生成

Queue Worker 执行 `SubmitAiTaskJob`：读取本地已存照片，调用智谱 Coding 接口（默认 `glm-4.6v`），校验左右眉归一化路径后写入 `ai_tasks`。

环境变量（写在 gitignored 的 `.env`）：

| 变量 | 说明 |
|---|---|
| `ZHIPU_API_KEY` | 智谱 API Key（必填才能真实生成） |
| `ZHIPU_BASE_URL` | 默认 `https://open.bigmodel.cn/api/coding/paas/v4` |
| `ZHIPU_MODEL` | 默认 `glm-4.6v` |

未使用 `laravel/ai`：本仓库是 Laravel 12，官方 AI SDK 面向 Laravel 13；且需要 vision 多模态与 `thinking.type=disabled`，因此用 Laravel HTTP 客户端直连。

原 Python AI 服务与 HMAC 回调已删除。

## 本地

```bash
# 仓库根目录
../scripts/setup-local.sh
# 填写 ZHIPU_API_KEY
../scripts/run-local.sh
```

Demo：`demo@beautyprint.local` / `password`
