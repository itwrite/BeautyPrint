# Python AI 服务

独立算法服务。不连接 Laravel MySQL，不管理用户/客户业务数据。

**当前眉形生成使用 `MockProvider`，不是真实 AI 模型结果。**

## 本机要求

- Python 3.11+（当前验证环境为 3.13）
- 虚拟环境（`python3 -m venv`）

## 安装

```bash
cd ai-service
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
```

## 启动

```bash
uvicorn app.main:app --host 127.0.0.1 --port 8090
```

健康检查：

- `GET /healthz`
- `GET /readyz`（明确返回 `is_mock: true`）

## 内部接口

`POST /internal/v1/brow-design-tasks`

请求需带：

- `X-Service-Timestamp`
- `X-Service-Signature` = HMAC-SHA256(secret, `{timestamp}.{raw_body}`)

接收后立即返回 `accepted`，后台用 MockProvider 生成占位路径并签名回调 Laravel。

## 测试

```bash
cd ai-service
source .venv/bin/activate
pytest -q
```

## 未完成

- 真实眉形模型与模型注册
- 图像读取 / 预览合成 / 矢量精修
- 生产队列（当前用 FastAPI BackgroundTasks）
- GPU / 模型热加载
