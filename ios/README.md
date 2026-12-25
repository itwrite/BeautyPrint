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

默认 API：`http://127.0.0.1:8000/api/v1`。登录页和设置里的「接口地址」可以修改并保存。模拟器使用 `127.0.0.1`，真机使用 Mac 的局域网 IP。本机若 8000 已被占用，Laravel 可用 8010，真机示例：`http://172.20.10.2:8010/api/v1`。

## 正式主流程

登录后进入产品首页（不是开发验证页）：

1. **首页**：主按钮「开始设计」；最近方案列表；右上角设置
2. **添加照片**：授权确认 → 拍摄或相册 → 裁切/旋转 → 确认
3. **预览**：在照片上查看眉形示意；可点「生成眉形预览」
4. **打印**：预览页「打印」打开系统打印面板（AirPrint）

客户建档**不是**必经步骤。上传照片与创建设计可以不选客户。客户相关页面代码仍保留，但不挂在主流程入口。

Demo 账号：`demo@beautyprint.local` / `password`

## 未完成 / 不可假装已完成

- 真实智能眉形模型（当前预览若来自占位结果，界面会用中文标明「示意眉形」）
- 人脸关键点与自动质量评分（任务书第 18 条第 3 项待定）
- 眉形编辑器、SVG/PDF 导出、打印校准与专用纸张规格
- Keychain 正式令牌存储（当前 UserDefaults 占位）

## 照片采集

- 入口：首页「开始设计」
- 确认后写入本地草稿，再上传到 Laravel `POST /photos`（可不绑客户）
- 检查页只做人工确认
