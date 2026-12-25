# BeautyPrint AI iOS App V1.0 原生应用开发任务书

> **架构修订（2026-12-25）：** 用户确认由 **Laravel 直接调用智谱 GLM 视觉大模型** 生成眉形；独立 **Python AI 服务已删除**。下文凡写 Laravel 提交给 Python / Python 回调 / Python Worker 推理之处，以本修订与 docs/decisions/2026-12-25-laravel-zhipu-direct.md、docs/architecture/minimal-loop.md 为准：Queue Worker 在 Laravel 内读本地照片、调用智谱、校验路径并落库。iOS 仍只调 Laravel。

> **文档版本：** V1.1  
> **产品名称：** BeautyPrint AI  
> **产品形态：** iPhone 原生 iOS App  
> **客户端技术：** Swift + SwiftUI  
> **业务后端：** Laravel  
> **AI 模型调用：** Laravel AI SDK 眉形设计助手调用智谱 GLM（原 Python AI 服务已移除）  
> **文档用途：** 供产品、iOS、后端、AI、测试及部署团队直接执行  
> **重要约束：** 本项目不是 Web App，不得以 WebView 套壳替代原生 iOS 客户端。

---

# 1. 项目目标与产品定位

BeautyPrint AI 是面向专业纹绣师的 AI 纹绣设计与专业打印 iOS 应用。V1.0 首先打通纹眉设计的完整工作流程：

**客户建档 → 拍摄/导入照片 → 人脸关键点识别 → 选择眉形模板 → AI 生成候选眉形 → 纹绣师手动编辑 → 真人效果预览 → 保存设计 → SVG/PDF 输出 → 打印校准与打印。**

产品目标不是单纯生成一张眉形图片，而是建立一套可编辑、可保存、可追溯、可按真实物理尺寸输出的专业设计系统。

## 1.1 V1.0 范围

| 模块 | V1.0 要求 |
|---|---|
| iOS 原生客户端 | 必须使用 Swift + SwiftUI |
| 用户账户 | 登录、退出、令牌续期 |
| 客户档案 | 新增、编辑、搜索、历史设计 |
| 照片采集 | iPhone 相机拍摄、系统照片导入、裁切、旋转 |
| 人脸识别 | 人脸检测、面部关键点、质量提示、人工校准 |
| 眉形模板 | 模板列表、分类、预览、参数 |
| AI 眉形设计 | 提交任务、异步生成候选方案、失败重试 |
| 手动编辑 | 左右眉独立编辑、控制点、曲线、对称控制、撤销重做 |
| 真人预览 | 原图叠加、前后对比、缩放 |
| 设计管理 | 保存、版本管理、复制、删除 |
| 矢量输出 | SVG |
| 打印文件 | 毫米物理尺寸 PDF |
| 打印 | AirPrint、打印校准、目标打印机适配验证 |

## 1.2 不纳入 V1.0 核心范围

- 纹唇完整设计流程。
- 眼线完整设计流程。
- 3～6 秒 AI 真人视频生成。
- 社区、社交、电商、在线预约。
- 未经验证的自动化皮肤转印承诺。
- 复杂 3D 人脸重建。

后续功能不得挤占 V1.0 纹眉设计和打印闭环的开发资源。

---

# 2. 产品核心业务流程

```mermaid
flowchart TD
    A["打开 BeautyPrint AI iOS App"] --> B["登录 / 创建工作空间"]
    B --> C["首页"]
    C --> D["新建设计"]
    D --> E["选择或创建客户档案"]
    E --> F["拍摄 / 导入客户正面照片"]
    F --> G["照片质量检查与裁切"]
    G --> H["人脸检测与关键点识别"]
    H --> I{"识别是否合格？"}
    I -- "否" --> J["提示重拍或人工校准"]
    J --> H
    I -- "是" --> K["选择眉形模板"]
    K --> L["提交 AI 眉形设计任务"]
    L --> M["显示任务进度"]
    M --> N["展示 AI 候选方案"]
    N --> O["纹绣师手动编辑"]
    O --> P["真人效果预览"]
    P --> Q{"确认设计？"}
    Q -- "继续调整" --> O
    Q -- "确认" --> R["保存设计版本"]
    R --> S["生成 SVG / PDF"]
    S --> T["打印设置与校准"]
    T --> U["系统打印面板 / 适配打印机"]
    U --> V["完成并保存打印记录"]
```

---

# 3. 总体技术架构与职责边界

系统由三个核心产品/服务组成：

1. **iOS 原生 App：** 面向纹绣师，负责所有用户操作、拍摄、交互编辑、预览、文件查看和打印发起。
2. **Laravel 业务后端：** 全系统业务数据的唯一管理中心，负责账号、权限、客户、设计、模板、任务记录、文件元数据和打印记录。
3. **智谱大模型（经 Laravel）：** Laravel Queue Worker 调用智谱 GLM 视觉模型生成眉形路径；不再部署独立 Python AI 服务。若将来需要本地人脸关键点或矢量算法，可再引入独立计算服务。

## 3.1 服务职责矩阵

| 能力 | iOS App | Laravel | 智谱（经 Laravel） |
|---|---|---|---|
| 登录、身份认证 | 发起与保存令牌 | **唯一负责** | 不负责 |
| 用户与权限 | 展示 | **唯一负责** | 不负责 |
| 客户档案 | 展示、编辑交互 | **唯一负责** | 不负责 |
| 拍照、照片导入 | **负责** | 接收资源信息 | 处理授权输入 |
| 原始照片存储 | 本地临时缓存 | 管理资源元数据与访问授权 | 按任务临时读取 |
| 人脸识别 | 可执行设备端预处理/检测 | 创建任务、保存结果 | 执行服务端算法（如采用云端识别） |
| 眉形模板管理 | 展示与选择 | **唯一负责模板业务数据** | 按模板参数计算 |
| AI 眉形生成 | 发起、展示结果 | 创建任务、鉴权、调度、保存结果 | **负责算法推理** |
| 手动编辑 | **负责实时交互** | 保存设计版本 | 不负责 |
| 设计数据 | 编辑本地状态 | **唯一负责业务持久化** | 只接收必要计算输入 |
| SVG/PDF | 可在端侧或服务端生成，须统一规范 | 管理文件记录与下载权限 | 可输出算法所需矢量结果 |
| 打印 | **负责系统打印与用户交互** | 保存打印记录/配置 | 不负责 |
| AI 模型管理 | 不负责 | 维护模型服务配置/版本元数据（可选） | **负责模型加载、推理与升级** |

### 3.2 必须遵守的架构边界

- iOS App 的业务 API 统一调用 Laravel；**iOS 不直接调用大模型或任何独立 AI 服务**。
- Laravel 是用户、客户、设计、模板、任务和文件元数据的业务数据唯一责任方。
- 大模型提供商不连接 Laravel 业务数据库；所有落库由 Laravel 完成。
- 大模型不得自行创建用户、客户或业务权限。
- Laravel 负责校验用户权限后，才允许创建 AI 任务并在队列中调用智谱。
- Laravel 只把完成生成所需的最少图像数据发给智谱；不暴露长期公开照片地址。
- AI 服务独立部署、独立扩容、独立升级；替换模型不得要求重写 Laravel 业务系统。
- 所有 AI 结果必须回到 Laravel，由 Laravel 校验任务归属、保存结果元数据并向 iOS 提供结果。
- 设计编辑的最终数据以统一设计数据模型为准，不以预览截图作为设计源文件。

---

# 4. 整体部署架构图

## 4.1 逻辑部署架构

```mermaid
flowchart TB
    subgraph USER["用户设备"]
        IOS["iPhone<br/>BeautyPrint AI 原生 App<br/>Swift + SwiftUI"]
        LOCAL["本地能力<br/>相机 / PhotosUI / Vision<br/>Core Graphics / PDFKit"]
        IOS --- LOCAL
    end

    subgraph EDGE["公网入口与安全层"]
        DNS["DNS / HTTPS"]
        WAF["可选：WAF / API 限流"]
        NGINX["Nginx / API Gateway"]
        DNS --> WAF --> NGINX
    end

    subgraph BUSINESS["业务服务部署区"]
        LARAVEL["Laravel API<br/>业务接口与鉴权"]
        LQUEUE["Laravel Queue Worker<br/>AI 任务调度与回调处理"]
        REDIS["Redis<br/>Laravel 队列 / 缓存"]
        MYSQL[("MySQL<br/>业务主数据库")]
        LARAVEL --> MYSQL
        LARAVEL --> REDIS
        REDIS --> LQUEUE
        LQUEUE --> LARAVEL
    end

    subgraph AI_ZONE["独立 AI 算法部署区"]
        PYAPI["Python AI API<br/>内部任务接收接口"]
        AIQUEUE["AI 内部任务队列"]
        AIWORKER["Python AI Worker"]
        MODELS["模型与算法组件<br/>人脸分析 / 眉形生成 / 图像处理"]
        GPU["GPU / CPU 推理资源"]
        PYAPI --> AIQUEUE --> AIWORKER
        AIWORKER --> MODELS --> GPU
    end

    subgraph STORAGE["文件与对象存储区"]
        OSS[("对象存储<br/>客户照片 / 预览图 / SVG / PDF")]
    end

    IOS -->|"HTTPS / JSON"| DNS
    NGINX --> LARAVEL
    LQUEUE -->|"内网 HTTPS / 服务身份认证"| PYAPI
    PYAPI -->|"读取短时签名 URL"| OSS
    AIWORKER -->|"写入结果文件"| OSS
    PYAPI -->|"任务结果回调"| NGINX
    LARAVEL -->|"生成短时签名 URL"| OSS
    IOS -->|"通过 Laravel 获取授权下载地址"| LARAVEL

    classDef client fill:#e9f2ff,stroke:#4d7eb8,color:#1e3550;
    classDef biz fill:#eaf6ed,stroke:#57936a,color:#24452d;
    classDef ai fill:#fff0e5,stroke:#c47d43,color:#603b1e;
    classDef store fill:#f1ecff,stroke:#8068b5,color:#35275a;
    class IOS,LOCAL client;
    class LARAVEL,LQUEUE,REDIS,MYSQL biz;
    class PYAPI,AIQUEUE,AIWORKER,MODELS,GPU ai;
    class OSS store;
```

## 4.2 部署组件说明

| 部署组件 | 推荐部署位置 | 说明 |
|---|---|---|
| iOS App | 用户 iPhone | App Store / TestFlight 分发 |
| Nginx/API Gateway | 公网业务入口 | HTTPS、路由、限流 |
| Laravel API | 业务服务器 | 用户请求与业务逻辑 |
| MySQL | 托管数据库或独立数据库服务器 | 业务数据唯一主库 |
| Redis | 业务服务器或托管 Redis | Laravel 队列、缓存 |
| Laravel Queue Worker | 业务服务器 | 投递 AI 任务、处理 AI 回调 |
| Python AI API | 独立 AI 服务器 | 接收内部 AI 任务 |
| Python AI Worker | AI 服务器 | 执行实际推理 |
| AI 模型 | AI 服务器/模型存储 | 模型版本管理 |
| GPU | AI 服务器（按模型需要） | GPU 推理；模型允许时可先 CPU 验证 |
| 对象存储 | 云对象存储 | 原图、工作图、预览、SVG、PDF |

### 4.3 部署与网络安全要求

- 所有公网接口必须使用 HTTPS。
- Python AI API 默认不对公网开放，只允许业务服务器内网访问或通过受控服务网关访问。
- Laravel 到 Python 使用独立服务身份认证，例如短期服务令牌、HMAC 签名或 mTLS；不得使用普通用户登录令牌替代。
- Python 到 Laravel 的任务回调必须验签，并校验 `task_id`、任务状态和回调幂等性。
- 对象存储使用私有 Bucket；通过短时签名 URL 授权读取/写入。
- 不允许把原始客户照片放在永久公开 URL。
- MySQL 仅向 Laravel 业务服务开放；Python 不得直接连接。
- Redis 应设置密码、网络访问控制和独立队列前缀；AI 内部队列与 Laravel 业务队列逻辑隔离。
- 开发、测试、生产环境必须隔离，禁止测试任务写入生产客户数据。

---

# 5. 实际业务调用流程

## 5.1 AI 眉形设计端到端时序图

```mermaid
sequenceDiagram
    autonumber
    actor User as 纹绣师
    participant IOS as iOS App
    participant API as Laravel API
    participant DB as MySQL
    participant OSS as 对象存储
    participant LQ as Laravel Queue Worker
    participant PY as Python AI API
    participant AQ as AI 内部队列
    participant AW as Python AI Worker

    User->>IOS: 选择客户照片并确认授权
    IOS->>API: 请求照片上传凭证
    API->>DB: 校验用户与客户权限
    API-->>IOS: 返回短时上传 URL
    IOS->>OSS: 上传照片
    OSS-->>IOS: 上传成功
    IOS->>API: 提交照片资源完成确认
    API->>DB: 保存照片资源记录

    User->>IOS: 选择模板并点击生成眉形
    IOS->>API: POST 创建 AI 设计任务
    API->>DB: 创建任务记录 queued
    API->>LQ: 投递 Laravel 队列任务
    API-->>IOS: 返回 task_id

    LQ->>PY: 内网提交 AI 任务
    PY->>AQ: 创建 AI 内部任务
    PY-->>LQ: 返回 accepted / ai_job_id
    LQ->>DB: 更新任务 processing
    IOS->>API: 查询 task_id 状态
    API->>DB: 读取任务状态
    API-->>IOS: processing

    AQ->>AW: 分发推理任务
    AW->>OSS: 通过短时签名 URL 读取照片
    AW->>AW: 人脸关键点分析
    AW->>AW: 生成眉形候选方案
    AW->>AW: 生成预览与矢量路径
    AW->>OSS: 上传结果文件
    AW->>PY: 返回推理结果
    PY->>API: 签名回调任务结果
    API->>DB: 校验并保存结果与状态 succeeded

    IOS->>API: 再次查询任务状态
    API->>DB: 读取结果
    API-->>IOS: 返回候选方案与授权文件地址
    IOS-->>User: 展示候选眉形供人工编辑
    User->>IOS: 调整并确认设计
    IOS->>API: 保存设计版本
    API->>DB: 保存统一设计数据与版本
    API-->>IOS: 保存成功
```

## 5.2 关键流程规则

1. iOS 上传照片前先向 Laravel 获取上传凭证；不能自行拼接对象存储公开地址。
2. Laravel 校验用户是否拥有该客户档案的访问权限。
3. Laravel 创建 AI 任务并先持久化任务记录，再投递队列。
4. Laravel Queue Worker 负责读取本地照片并调用智谱；不在普通用户 HTTP 请求中同步等待模型返回。
5. 队列任务在 Worker 内同步等待智谱返回（超时见配置），成功或失败后直接更新 ai_tasks。
6. Worker 从 Laravel 本地磁盘读取已上传照片，将图像发给智谱；当前不落独立预览资源。
7. Laravel 在同一任务流程内写入最终状态；不再使用 Python 签名回调。
8. iOS 只向 Laravel 查询任务状态和结果，不直接调用大模型。
9. 用户人工调整后，iOS 将统一设计数据提交给 Laravel 保存版本。
10. SVG/PDF 可由 iOS 或专用导出服务生成，但必须使用同一份规范化设计数据；V1.0 应指定唯一权威导出实现，避免不同端尺寸不一致。

## 5.3 AI 任务状态机

```mermaid
stateDiagram-v2
    [*] --> queued
    queued --> submitting
    submitting --> processing
    submitting --> failed
    processing --> succeeded
    processing --> failed
    queued --> cancelled
    submitting --> cancelled
    processing --> cancelled
    failed --> queued: 用户重试
    succeeded --> [*]
    cancelled --> [*]
```

状态定义：
- `queued`：Laravel 已创建任务，等待调度。
- `submitting`：Laravel 正在准备调用智谱。
- `processing`：Laravel 正在调用智谱并校验返回路径。
- `succeeded`：结果已回调并由 Laravel 校验保存。
- `failed`：任务失败，保存错误码和可读提示。
- `cancelled`：任务被用户或系统取消。

必须实现：
- 任务超时检测。
- 重试次数上限。
- 回调幂等。
- 重复任务防护（幂等键）。
- 任务失败不丢失用户原始照片和已有设计。
- 任务状态以 Laravel 数据库记录为准。

---

# 6. iOS 原生 App 技术规范

## 6.1 工程要求

- 使用 Swift、SwiftUI。
- 目标为 iPhone；最低 iOS 版本由团队结合 Vision、PhotosPicker、打印 API 和设备覆盖率确定，并在项目启动时冻结。
- 不允许以 WebView 作为主要业务页面。
- 使用 MVVM 或清晰的分层架构，页面、业务逻辑、网络、数据模型分离。
- 网络层统一封装鉴权、错误处理、超时、重试和日志脱敏。
- 使用 Keychain 保存认证令牌。
- 本地草稿可使用 SwiftData/Core Data 或轻量文件存储；需定义同步策略。
- 使用 PhotosPicker 导入照片，使用 AVFoundation 实现需要自定义引导的拍摄体验。
- 权限按需申请，拒绝权限时提供可用的降级方案。

## 6.2 建议工程目录

```text
BeautyPrintAI/
├── App/
│   ├── BeautyPrintAIApp.swift
│   └── AppEnvironment.swift
├── Core/
│   ├── Networking/
│   ├── Authentication/
│   ├── Storage/
│   ├── DesignGeometry/
│   ├── Export/
│   └── Printing/
├── Features/
│   ├── Home/
│   ├── Customers/
│   ├── PhotoCapture/
│   ├── FaceAnalysis/
│   ├── BrowTemplates/
│   ├── BrowDesign/
│   ├── DesignEditor/
│   ├── Preview/
│   ├── Export/
│   └── Print/
├── Domain/
│   ├── Models/
│   ├── UseCases/
│   └── Repositories/
├── Resources/
└── Tests/
```

## 6.3 页面清单

| 页面 | 主要内容 | 主要操作 |
|---|---|---|
| 首页 | 新建设计、最近设计、客户入口 | 新建设计 |
| 登录页 | 账号登录 | 登录、退出 |
| 客户列表 | 客户搜索与列表 | 新增、查看 |
| 客户详情 | 基本信息、照片、历史设计 | 编辑、创建方案 |
| 照片采集 | 相机预览、拍照引导 | 拍摄、导入、裁切 |
| 照片检查 | 人脸位置与照片质量 | 重拍、确认 |
| 人脸识别 | 关键点与置信度 | 重新识别、人工校准 |
| 模板选择 | 眉形分类与模板预览 | 选择模板 |
| AI 生成 | 生成参数、任务进度 | 开始、取消、重试 |
| 方案比较 | 候选方案 | 选择方案 |
| 眉形编辑 | 左右眉路径、控制点、参数 | 拖动、撤销、重做 |
| 真人预览 | 原图叠加、前后对比 | 确认 |
| 设计详情 | 设计版本与历史 | 复制、重命名、删除 |
| 导出 | SVG/PDF 配置 | 导出 |
| 打印设置 | 纸张、尺寸、方向、镜像 | 生成打印文件 |
| 打印校准 | 标尺与校准结果 | 测量、保存校准 |
| 打印执行 | 系统打印面板 | 选择打印机、打印 |

---

# 7. 人脸识别与眉形设计

## 7.1 人脸识别输入

- 照片资源 ID。
- 原始图像宽高。
- EXIF/方向校正信息。
- 可选的人脸检测区域。
- 识别算法版本。

## 7.2 人脸识别输出

- 人脸框。
- 面部姿态估计。
- 双眼、眉部、鼻部等所需关键点。
- 每个关键点的归一化坐标和置信度。
- 整体照片质量状态。
- 模型/算法版本。

坐标必须明确使用归一化坐标系，范围为 0～1，并统一处理 EXIF 旋转、镜像和裁切偏移。

## 7.3 AI 眉形生成输入

- 照片资源 ID 或短时签名读取地址。
- 人脸关键点。
- 眉形模板 ID 与版本。
- 纹绣师选择的设计偏好。
- 可选的历史设计参考（必须有明确授权和访问权限）。

## 7.4 AI 眉形生成输出

- 左眉矢量路径。
- 右眉矢量路径。
- 语义控制点（眉头、眉峰、眉尾等）。
- 参数化描述。
- 候选方案预览图。
- 质量/置信度信息。
- 模型版本、任务版本和处理时间。

AI 结果必须由纹绣师确认。低置信度、关键点异常或照片不合格时，应要求重新拍摄或人工校准。

---

# 8. 统一设计数据模型

设计数据必须独立于 SwiftUI 页面状态，作为编辑、预览、SVG、PDF 的统一数据源。

```json
{
  "schema_version": "1.0",
  "design_id": "design_xxx",
  "customer_id": "customer_xxx",
  "source_image": {
    "asset_id": "asset_xxx",
    "width_px": 3024,
    "height_px": 4032,
    "orientation": "portrait"
  },
  "face_analysis": {
    "coordinate_space": "normalized_0_1",
    "landmarks": [],
    "face_box": {},
    "confidence": 0.0,
    "algorithm_version": "vision_xxx"
  },
  "template": {
    "template_id": "natural_brow",
    "version": "1.0"
  },
  "brows": {
    "left": {
      "path": [],
      "control_points": [],
      "parameters": {}
    },
    "right": {
      "path": [],
      "control_points": [],
      "parameters": {}
    }
  },
  "design_options": {
    "symmetry_enabled": true
  },
  "print": {
    "width_mm": 60,
    "height_mm": 25,
    "mirror": false
  },
  "ai": {
    "task_id": "task_xxx",
    "model_version": "model_xxx"
  },
  "revision": 1,
  "created_at": "ISO-8601",
  "updated_at": "ISO-8601"
}
```

约束：
- 路径格式必须明确定义，建议使用标准化的 MoveTo、LineTo、CubicBezier 等命令。
- 图像归一化坐标、编辑画布坐标、物理毫米坐标必须分开定义。
- 每个设计版本不可被静默覆盖。
- 保存时记录模板版本、算法版本和编辑版本。
- SVG/PDF 导出必须由同一版本设计数据生成。

---

# 9. SVG、PDF 与打印规范

## 9.1 SVG
- 输出标准 SVG 文件。
- 眉形必须是实际矢量路径，不得将预览截图放大后冒充矢量。
- 左右眉分组，允许分别选择。
- 输出文件包含正确的 viewBox 和设计比例。
- 支持仅眉形、眉形加定位辅助线等导出模式。

## 9.2 PDF
- 页面尺寸以毫米定义。
- 换算公式：`pt = mm × 72 / 25.4`。
- 按真实物理尺寸绘制路径。
- PDF 元数据或旁注记录设计尺寸、纸张、方向、镜像和生成版本。
- 提供 50 mm 或 100 mm 校准标尺。
- 打印时提示选择“实际大小 / 100%”，避免“适合页面”缩放。

## 9.3 打印
- AirPrint 通过 iOS 系统打印交互能力实现。
- 专用打印机必须按具体品牌、型号和 SDK/协议单独适配。
- 定义统一打印适配协议，避免业务逻辑绑定单一打印机。
- 记录打印机型号、纸张、介质、缩放、镜像、校准值和打印结果。
- AirPrint 不保证所有设备都支持自定义纸张、无边距和精细缩放，必须实机验证。
- 纹绣转印纸、打印耗材和皮肤接触安全必须通过真实材料测试；未验证前不得宣传“打印即可直接转印”。

---

# 10. Laravel 业务后端

Laravel 是业务系统的唯一数据管理中心。

负责：
- 用户认证与权限。
- 客户档案和照片资源元数据。
- 模板业务管理。
- 设计主记录与版本管理。
- AI 任务创建、调度、状态和回调。
- 文件资源元数据与授权下载。
- 打印配置、校准记录和打印历史。
- 业务日志、审计与数据删除。

Laravel 负责调用智谱完成眉形生成，并校验、落库结果（不再经 Python 中转）。

## 10.1 建议数据库实体

| 表 | 用途 |
|---|---|
| users | 用户账号 |
| customers | 客户档案 |
| customer_photos | 客户照片资源 |
| face_analyses | 人脸识别结果 |
| brow_templates | 眉形模板 |
| designs | 设计主记录 |
| design_revisions | 设计版本 |
| ai_tasks | AI 任务记录 |
| assets | 文件资源元数据 |
| export_files | SVG/PDF 导出记录 |
| printer_profiles | 打印机配置 |
| print_calibrations | 打印校准记录 |
| print_jobs | 打印任务记录 |

所有客户数据必须按所属用户隔离。照片与文件默认私有存储。

## 10.2 API 规范

统一前缀：`/api/v1`

| 方法 | 路径 | 说明 |
|---|---|---|
| POST | `/auth/login` | 登录 |
| POST | `/auth/logout` | 退出 |
| GET | `/me` | 当前用户 |
| GET/POST | `/customers` | 客户列表/创建 |
| GET/PATCH/DELETE | `/customers/{id}` | 客户详情/更新/删除 |
| POST | `/customers/{id}/photos/upload-ticket` | 获取照片上传凭证 |
| POST | `/customers/{id}/photos/complete` | 确认照片上传完成 |
| POST | `/face-analyses` | 创建人脸分析任务 |
| GET | `/face-analyses/{id}` | 查询人脸分析结果 |
| GET | `/brow-templates` | 眉形模板列表 |
| GET | `/brow-templates/{id}` | 模板详情 |
| POST | `/designs` | 创建设计 |
| GET | `/designs/{id}` | 设计详情 |
| PUT | `/designs/{id}` | 保存设计新版本 |
| GET | `/designs/{id}/revisions` | 历史版本 |
| POST | `/designs/{id}/ai-generate` | 创建 AI 眉形任务 |
| GET | `/ai-tasks/{id}` | 查询 AI 任务 |
| POST | `/designs/{id}/exports/svg` | 创建 SVG 导出 |
| POST | `/designs/{id}/exports/pdf` | 创建 PDF 导出 |
| GET | `/exports/{id}` | 获取导出状态和授权下载地址 |
| POST | `/printer-profiles` | 保存打印机配置 |
| POST | `/print-calibrations` | 保存校准记录 |
| POST | `/print-jobs` | 保存打印记录 |
| DELETE | `/assets/{id}` | 删除文件资源 |

所有接口要求：
- HTTPS。
- 用户访问令牌。
- 用户与客户资源归属校验。
- 统一错误结构：`code`、`message`、`request_id`。
- 上传资源校验文件大小、类型和解码安全。
- AI 任务异步执行，不能在普通 HTTP 请求内同步等待长时间推理。

---

# 11. Laravel 与智谱大模型通信规范（原 Python 专章已修订）

## 11.1 通信方式

- Laravel → Python：内网 HTTPS API，由 Laravel Queue Worker 调用。
- Python API → Python Worker：AI 服务内部队列。
- Python → Laravel：签名回调，通知任务成功或失败。
- iOS → Laravel：查询任务状态和获取结果。
- iOS 不直接访问 Python AI API。
- Python 不直接读写 Laravel MySQL。

## 11.2 Laravel 提交给 Python 的请求示例

```http
POST /internal/v1/brow-design-tasks
Content-Type: application/json
X-Service-Signature: <signature>
X-Request-Id: <request_id>
```

```json
{
  "task_id": "task_10001",
  "callback_url": "https://api.example.com/internal/v1/ai-callbacks",
  "input": {
    "image_read_url": "SHORT_LIVED_SIGNED_URL",
    "image_width": 3024,
    "image_height": 4032,
    "face_landmarks": {},
    "template_id": "natural_brow",
    "template_version": "1.0",
    "design_options": {
      "style": "natural",
      "symmetry": true
    }
  }
}
```

Python API 应快速返回：

```json
{
  "task_id": "task_10001",
  "ai_job_id": "ai_job_90001",
  "status": "accepted"
}
```

## 11.3 Python 回调 Laravel 示例

```http
POST /internal/v1/ai-callbacks
X-Service-Signature: <signature>
```

```json
{
  "task_id": "task_10001",
  "ai_job_id": "ai_job_90001",
  "status": "succeeded",
  "result": {
    "preview_asset_key": "private/preview/xxx.png",
    "left_brow_path": [],
    "right_brow_path": [],
    "confidence": null,
    "model_version": "brow-model-1.0"
  },
  "error": null
}
```

`confidence` 示例中为 null；真实值必须由模型实际输出，不得伪造或固定填入演示数值。

## 11.4 回调安全与幂等
- Laravel 验证服务签名和时间戳，拒绝过期请求。
- 回调以 `task_id + ai_job_id + status` 做幂等处理。
- 只允许合法状态转换。
- 回调结果中的文件 key 必须属于受控私有存储空间。
- Python 不得通过回调修改用户、客户或其他业务数据。
- 回调失败应由 Python 重试；Laravel 提供任务状态对账机制，避免回调丢失造成任务永久卡住。

---

# 12. 原 Python AI 服务工程（已删除）

自 2026-12-25 起，仓库中的 Python AI 服务已删除。眉形生成由 Laravel 直连智谱完成。本节保留作历史说明；实现以 docs/decisions/2026-12-25-laravel-zhipu-direct.md 为准。

## 12.1 Python 负责范围
- 人脸/眉部关键点分析（如选择云端执行）。
- 输入照片质量检查。
- 眉形候选生成。
- 眉形几何参数计算。
- 设计预览图合成。
- 矢量路径辅助计算。
- 模型版本、推理日志和算法性能指标。

## 12.2 Python 不负责范围
- 用户注册、登录和权限。
- 客户档案业务管理。
- 眉形模板后台 CRUD。
- 设计版本的业务权威存储。
- 打印机连接与打印记录业务。
- 直接连接 Laravel MySQL。

## 12.3 建议工程结构

```text
beautyprint-ai-service/
├── app/
│   ├── main.py
│   ├── api/
│   │   └── brow_design.py
│   ├── schemas/
│   │   ├── request.py
│   │   └── response.py
│   ├── services/
│   │   ├── face_analysis.py
│   │   ├── brow_generation.py
│   │   ├── image_composition.py
│   │   └── vector_geometry.py
│   ├── workers/
│   │   └── task_worker.py
│   ├── models/
│   ├── storage/
│   └── security/
├── tests/
├── model_registry/
├── requirements.txt
├── Dockerfile
└── README.md
```

## 12.4 Python 服务运行要求
- API 接收任务后快速响应，不直接占用连接等待 GPU 推理完成。
- Worker 执行耗时推理。
- 任务输入、输出均有 schema 校验。
- 模型版本和算法版本必须记录。
- 支持超时、失败重试、任务取消（若模型执行阶段可取消）。
- 提供健康检查、就绪检查和模型加载状态。
- 生产环境不得把调试接口暴露到公网。

---

# 13. 文件存储与数据流规范

文件类型：
- 原始客户照片。
- 照片工作副本。
- 人脸识别可视化结果。
- AI 眉形预览图。
- SVG 矢量设计文件。
- PDF 打印文件。

要求：
- 文件实体存储在私有对象存储。
- Laravel 管理文件元数据、所属用户、所属客户、文件类型、大小、哈希、存储 key 和删除状态。
- Python 只通过短时签名 URL 或内部受控存储凭证访问任务所需文件。
- 不将永久公开 URL 写入业务数据库。
- 文件下载前由 Laravel 校验权限，再生成短时下载 URL。
- 删除客户时按策略处理关联照片、预览图和导出文件，并记录删除结果。

---

# 14. 隐私、安全与合规要求

- 相机和照片权限按需申请，并解释用途。
- 客户照片采集前必须由纹绣师确认已取得客户授权。
- 默认不将客户照片用于模型训练。
- 明确哪些图像会上传云端 AI 服务。
- 支持删除客户照片和关联文件。
- 网络传输使用 HTTPS。
- 访问令牌存储于 iOS Keychain。
- 对象存储私有化，使用短时签名 URL。
- 日志不得记录原始照片、长期访问 URL、令牌或不必要的敏感信息。
- 生产环境按用户隔离客户数据。
- 提供隐私政策和数据保留说明。

---

# 15. 异常处理要求

| 异常 | 处理方式 |
|---|---|
| 相机权限被拒绝 | 引导系统设置，允许相册导入 |
| 照片无法读取 | 提示格式或文件损坏原因 |
| 未检测到人脸 | 提示重拍或重新裁切 |
| 人脸姿态不合格 | 显示具体拍摄建议 |
| 关键点置信度低 | 不自动确认，允许人工校准 |
| AI 服务不可用 | 任务标记失败/等待重试，保留草稿 |
| AI 任务超时 | 超时标记、可重试、可查询 |
| AI 回调重复 | 幂等处理，不重复创建结果 |
| 网络中断 | 保留本地草稿，恢复后重试同步 |
| SVG 导出失败 | 保留设计数据，允许重新导出 |
| PDF 尺寸不合法 | 阻止打印并提示修正 |
| 打印机不可用 | 保留 PDF，允许稍后打印 |
| 打印比例异常 | 引导校准，不自动篡改设计数据 |

---

# 16. 测试与验收标准

## 16.1 iOS 客户端
- 可在目标 iPhone 真机安装和运行。
- 所有核心页面使用原生 SwiftUI。
- 客户档案创建、编辑、搜索流程通过。
- 相机、相册权限正常，拒绝权限时可降级。
- 编辑器支持缩放、平移、拖动控制点、撤销和重做。
- App 进入后台或意外退出后，已保存设计可恢复。

## 16.2 AI 识别与设计
- 人脸检测失败时不进入自动设计确认流程。
- 关键点包含坐标系、置信度和算法版本。
- AI 任务可查询、失败可重试。
- 候选方案可供纹绣师选择和人工编辑。
- 模型升级后能够追溯历史结果对应的模型版本。

## 16.3 数据一致性
- 设计数据保存后重新打开结果一致。
- 左右眉路径、关键点和物理尺寸具有明确坐标转换。
- SVG、PDF 与 App 预览使用同一设计版本。
- AI 任务结果不能覆盖用户后续人工编辑。

## 16.4 文件与打印
- SVG 是真实矢量路径。
- PDF 页面物理尺寸与设置一致。
- 打印 50 mm/100 mm 校准标尺后实测并记录偏差。
- 镜像方向在预览、PDF 和打印链路中一致。
- 至少完成目标打印机和目标介质的实机验证。
- 记录打印机型号、驱动、纸张、介质、设置和测试结果。

## 16.5 服务端
- Laravel 用户鉴权、客户数据隔离、任务创建和状态查询通过。
- 大模型不连接 Laravel MySQL；结果由 Laravel 落库。
- Laravel 到智谱的 API Key 仅存在于本地 .env，不入库。
- 模型返回路径经校验后才标记 succeeded；失败写入可读错误。
- AI 任务异常、超时、重试和回调丢失对账通过。
- 对象存储资源为私有访问。

---

# 17. 开发阶段与交付计划

## 阶段一：iOS 原生基础工程
- 创建 Xcode 工程和 SwiftUI 页面架构。
- 登录、首页、客户档案。
- 相机、照片导入、照片裁切。
- 本地草稿与 Laravel API 对接。

**交付：** 可安装 iOS 测试包、基础 API、客户管理功能。

## 阶段二：人脸识别与眉形编辑
- Vision 人脸检测和关键点。
- 关键点可视化及人工校准。
- 眉形模板数据。
- 矢量编辑器、左右眉编辑、撤销重做。
- 真人照片叠加预览。

**交付：** 可人工完成一套眉形设计的 iOS App。

## 阶段三：智谱大模型接入（Laravel 直连）
- Laravel Queue Worker 调用智谱 Coding 接口。
- Laravel 队列调度和回调。
- AI 候选方案生成。
- 任务状态、失败重试、模型版本追溯。

**交付：** 从 iOS 发起 AI 任务并取得候选眉形的完整链路。

## 阶段四：SVG/PDF 与打印
- SVG 矢量导出。
- 毫米尺寸 PDF。
- AirPrint 系统打印面板。
- 打印校准页。
- 目标打印机、耗材和介质实测。

**交付：** 设计到实际打印的可验证闭环。

## 阶段五：测试与发布
- iPhone 真机兼容性测试。
- 网络、权限、崩溃、性能测试。
- 隐私政策与数据删除验证。
- TestFlight 测试与 App Store 发布准备。

**交付：** V1.0 发布候选版本、测试报告和部署文档。

---

# 18. 项目启动前必须确认的技术事项

以下事项需在开发启动阶段形成明确决策，不能由开发人员自行假设：

1. 最低支持 iOS 版本和首批适配 iPhone 型号。
2. AI 眉形生成模型的来源、授权、部署方式和推理资源。
3. 人脸关键点采用 Apple Vision、本地模型还是云端模型，或混合方案。
4. 首批支持的打印机品牌、型号、连接方式。
5. 首批使用的打印纸、转印介质和耗材。
6. 真实物理尺寸的校准方法和可接受误差。
7. 客户照片保留期限、删除规则和云端 AI 处理授权方式。

不得把尚未确定或未验证的能力写成已经实现的功能。

---

# 19. 最终交付物清单

1. iOS 原生 Xcode 工程。
2. 可安装的 TestFlight 测试版本。
3. Laravel 后端工程与数据库迁移。
4. Python AI 服务工程与部署配置。
5. API 接口文档。
6. AI 任务状态和回调协议。
7. 眉形模板初始数据。
8. 统一设计数据 Schema。
9. SVG/PDF 输出样例。
10. 打印校准测试页。
11. 目标打印机实机测试报告。
12. 隐私授权、照片删除和数据保留说明。
13. 测试用例、缺陷清单和发布说明。

---

# 20. 给 AI 开发工具的执行指令

如果使用 AI 编程工具执行本项目，必须遵守以下要求：

1. **先检查现有工程和依赖，再开始修改。** 不得假设项目为空，也不得覆盖已有可用模块。
2. **正式客户端必须是 Swift + SwiftUI 原生 iOS App。** 不得用 HTML 页面、React 网页或 WebView 替代核心功能。
3. **Laravel 与 Python 必须是两个独立工程。** 各自拥有独立依赖、启动命令、环境配置、Dockerfile（如采用容器化）和 README。
4. Laravel 是业务数据唯一管理中心；Python 只负责 AI 算法推理。
5. Python 不得直接连接 Laravel MySQL；iOS 不得直接调用 Python 内部接口。
6. 严格按照本文定义的任务状态、回调验签、幂等和文件访问规则实现。
7. 先打通一个端到端最小闭环：iOS 上传照片 → Laravel 创建任务 → Python 接收并处理 → Python 回调 Laravel → iOS 查询结果。
8. AI 模型尚未接入时，必须使用明确标记的 Mock Provider；不得把模拟结果描述为真实 AI 结果。
9. 先完成可运行的基础闭环，再扩展功能；每个阶段提供运行方式、测试方式和完成情况。
10. 不得擅自删减本任务书中的核心业务流程、数据安全要求和打印验收要求。
11. 对尚未明确的设备型号、模型能力、打印介质等事项，列为待确认项，不得自行编造结论。
12. 每个阶段结束时提供代码变更清单、运行命令、测试结果和未完成事项。

**项目最终验收以真实 iPhone 原生 App、真实 AI 服务链路、真实 SVG/PDF 文件和目标打印机实测结果为准。**