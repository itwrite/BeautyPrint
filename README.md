# BeautyPrint

BeautyPrint AI 是面向专业纹绣师的 AI 纹绣设计与专业打印系统。本仓库同时管理三个相互独立的端：

| 目录 | 端 | 技术 | 职责 |
|---|---|---|---|
| `ios/` | iPhone 原生客户端 | Swift + SwiftUI | 拍摄、交互编辑、预览、导出查看、发起打印。只调用 Laravel。 |
| `laravel/` | 业务后端 | Laravel | 账号、权限、客户、设计、模板、任务、文件元数据和打印记录的唯一管理中心。 |
| `ai-service/` | AI 算法服务 | Python | 图像分析、眉形候选生成、效果处理和矢量辅助。不管理业务账户，不连接 Laravel 的 MySQL。 |

跨端约定放在 `contracts/`，部署编排放在 `deploy/`，任务书放在 `docs/spec/`。

## 目录

```text
BeautyPrint/
├── README.md
├── docs/
│   ├── spec/                 开发任务书
│   ├── architecture/         架构说明
│   ├── api/                  对外 API 文档
│   └── decisions/            启动前待确认事项
├── ios/                      iOS 原生 App（独立 Xcode 工程）
│   └── BeautyPrintAI/
│       ├── App/
│       ├── Core/
│       │   ├── Networking/
│       │   ├── Authentication/
│       │   ├── Storage/
│       │   ├── DesignGeometry/
│       │   ├── Export/
│       │   └── Printing/
│       ├── Features/
│       │   ├── Home/
│       │   ├── Customers/
│       │   ├── PhotoCapture/
│       │   ├── FaceAnalysis/
│       │   ├── BrowTemplates/
│       │   ├── BrowDesign/
│       │   ├── DesignEditor/
│       │   ├── Preview/
│       │   ├── Export/
│       │   └── Print/
│       ├── Domain/
│       │   ├── Models/
│       │   ├── UseCases/
│       │   └── Repositories/
│       ├── Resources/
│       └── Tests/
├── laravel/                  Laravel 业务后端（独立依赖、环境配置、启动方式）
├── ai-service/               Python AI 服务（独立依赖、环境配置、启动方式）
│   ├── app/
│   │   ├── api/
│   │   ├── schemas/
│   │   ├── services/
│   │   ├── workers/
│   │   ├── models/
│   │   ├── storage/
│   │   └── security/
│   ├── tests/
│   └── model_registry/
├── contracts/
│   ├── design-schema/        统一设计数据模型
│   ├── api/                  iOS 与 Laravel 的 /api/v1 约定
│   └── ai-callback/          Laravel 与 Python 的任务提交、回调、验签约定
├── deploy/
│   ├── compose/              本地联调编排
│   └── nginx/                公网入口
└── scripts/                  各端共用的辅助脚本
```

## 边界

- iOS 的业务 API 只调用 Laravel，不直接调用 Python 内部接口。
- Laravel 与 Python 是两个独立工程，各自拥有依赖、启动命令、环境配置、Dockerfile 和 README。
- Python 不直接连接或写入 Laravel 的 MySQL，也不创建用户、客户或业务权限。
- `contracts/` 只保存三端共同遵守的数据结构和接口约定，不放任一端的业务实现。
- AI 模型尚未接入时，使用明确标记的 Mock Provider，不把模拟结果写成真实 AI 结果。

## 当前状态

仓库目前只有目录骨架和任务书。各端工程尚未初始化。
