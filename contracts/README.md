# 跨端约定

这里只放 iOS、Laravel、Python 共同遵守的约定，不放业务实现。

- `design-schema/`：统一设计数据模型，作为编辑、预览、SVG 和 PDF 的数据源。
- `api/`：iOS 调用 Laravel `/api/v1` 的接口约定。
- `ai-callback/`：Laravel 向 Python 提交任务、Python 回调 Laravel 的协议，包括验签和幂等。
