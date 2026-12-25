# iOS 原生客户端

Swift + SwiftUI。核心业务不得用 WebView 替代。

工程：`BeautyPrintAI.xcodeproj`  
源码：`BeautyPrintAI/`

## 边界

- 只调用 Laravel `/api/v1`
- 不直接调用大模型或任何独立 AI 服务
- 最低系统版本 **iOS 16.0**

## 正式主流程（对齐原型）

底部四个 Tab：

1. **首页**：工作台文案、开始新设计、快捷功能、最近设计
2. **客户**：客户档案搜索与列表（可选管理，不是设计前置门槛）
3. **设计**：眉形模板、AI 预览、手动调整（演示）、进入打印
4. **打印**：预览、纸张/尺寸/镜像、系统打印；SVG 导出尚未开通

**新建设计**：客户姓名/备注为选填 → 拍摄或相册导入 → 下一步进入眉形设计。

右上角圆形「BP」进入设置（改接口地址、退出登录）。

Demo 账号：`demo@beautyprint.local` / `password`

AI 结果：若 `is_mock=true` 才显示「示意/演示」；智谱真实结果（`provider: ZhipuGLM`、`is_mock: false`）不标演示。

## 未完成 / 不可假装已完成

- 人脸关键点与自动质量评分（任务书第 18 条第 3 项待定）
- 手动滑杆写入真实设计文件、打印毫米校准、独立 PDF/SVG 文件导出
- Keychain 正式令牌存储（当前 UserDefaults 占位）
