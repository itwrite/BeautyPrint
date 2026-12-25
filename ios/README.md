# iOS 原生客户端

Swift + SwiftUI。核心业务不得用 WebView 替代。

工程：`BeautyPrintAI.xcodeproj`  
源码：`BeautyPrintAI/`（按任务书 6.2 目录）

## 边界

- 只调用 Laravel `/api/v1`
- 不调用 Python 内部接口

## 本机说明

本仓库开发机是 Linux，**没有 Swift / Xcode，无法在此编译或运行 iOS App**。  
源码与 Xcode 工程已手写生成，需要在 Mac 上用 Xcode 编译验证。

最低支持版本已确认为 **iOS 16.0**（`IPHONEOS_DEPLOYMENT_TARGET = 16.0`）。首批适配 iPhone 型号仍待确认。

## 打开工程

在 Mac 上：

```bash
open ios/BeautyPrintAI.xcodeproj
```

默认 API：`http://127.0.0.1:8000/api/v1`。登录页和设置里的「接口地址」可以修改并保存。模拟器使用 `127.0.0.1`，真机使用 Mac 的局域网 IP。端口变化时改这里即可。

本机若 8000 已被占用，Laravel 可用 8010，真机示例：`http://172.20.10.2:8010/api/v1`。

## 当前页面

登录后进入**首页**（不是 Loop）：

1. **首页**：新建设计、最近设计、客户入口
2. **客户列表**：搜索、新增、进入详情
3. **客户详情**：基本信息、照片元数据、历史设计；可编辑、创建方案
4. **设计详情**：设计记录；可发起 AI 任务。眉形编辑器尚未接入
5. **设置**：改接口地址、退出登录；开发用「最小闭环 Loop」仍可从这里进入

Demo 账号：`demo@beautyprint.local` / `password`

## 未完成

- Keychain 正式令牌存储（当前 UserDefaults 占位）
- 人脸识别、眉形编辑器、真人预览、SVG/PDF、打印页
- 照片缩略图（尚无对象存储签名 URL）

## 照片采集（阶段一）

- 入口：首页「新建设计」、客户详情「添加照片」。
- 流程：授权确认 → 拍摄或相册导入 → 裁切/旋转 → 人工检查 → 确认。
- 确认后写入本地草稿（Application Support/BeautyPrint/PhotoDrafts），再上传到 Laravel `POST /customers/{id}/photos`。
- 照片检查页只做人工确认；人脸关键点与自动质量评分未接入（任务书第 18 条第 3 项待定）。

