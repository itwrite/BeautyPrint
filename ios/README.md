# iOS 原生客户端

Swift + SwiftUI。核心业务不得用 WebView 替代。

工程：`BeautyPrintAI.xcodeproj`  
源码：`BeautyPrintAI/`（按任务书 6.2 目录）

## 边界

- 只调用 Laravel `/api/v1`
- 不调用 Python 内部接口

## 本机说明

本仓库开发机是 Linux，**没有 Swift / Xcode，无法在此编译或运行 iOS App**。  
源码与 Xcode 工程已手写生成，**未在真机或模拟器验证**。

最低支持版本已确认为 **iOS 16.0**（`IPHONEOS_DEPLOYMENT_TARGET = 16.0`）。首批适配 iPhone 型号仍待确认。

## 打开工程

在 Mac 上：

```bash
open ios/BeautyPrintAI.xcodeproj
```

默认 API：`http://127.0.0.1:8000/api/v1`。登录页和登录后右上角的「接口地址」可以修改并保存。模拟器使用 `127.0.0.1`，真机使用 Mac 的局域网 IP。端口变化时改这里即可。

## 最小闭环 UI

1. 登录 Laravel demo 账号
2. 选择照片
3. 运行 Minimal Loop：建客户 → 上传 → 创建设计 → 创建 AI 任务 → 轮询结果
4. 若结果来自 MockProvider，界面会标明 **不是真实 AI 结果**

## 未完成

- Keychain 正式令牌存储（当前 UserDefaults 占位）
- 人脸识别、编辑器、预览、SVG/PDF、打印页
- 真机 / TestFlight 验证
