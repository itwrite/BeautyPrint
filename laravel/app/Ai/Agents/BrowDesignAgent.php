<?php

namespace App\Ai\Agents;

use Laravel\Ai\Attributes\MaxTokens;
use Laravel\Ai\Attributes\Provider;
use Laravel\Ai\Attributes\Temperature;
use Laravel\Ai\Attributes\Timeout;
use Laravel\Ai\Contracts\Agent;
use Laravel\Ai\Contracts\HasProviderOptions;
use Laravel\Ai\Enums\Lab;
use Laravel\Ai\Promptable;
use Stringable;

/**
 * 单眉裁切轮廓助手：对「一只眉毛」的放大裁切图返回闭合毛发轮廓（crop 局部 0-1 坐标）。
 * 由 ZhipuBrowGenerator 先定位眼睛并裁切眉区后调用；最终全图坐标由服务端映射。
 */
#[Provider('zhipu')]
#[Temperature(1.0)]
#[MaxTokens(16384)]
#[Timeout(180)]
class BrowDesignAgent implements Agent, HasProviderOptions
{
    use Promptable;

    public function instructions(): Stringable|string
    {
        return <<<'PROMPT'
# 角色
你是 BeautyPrint 纹绣眉形设计系统中的单眉轮廓助手。输入是一张已经裁好的、经过垂直拉伸的单侧眉毛近景图。输出是这条眉毛毛发的闭合轮廓，供映射回原图后预览和毫米级打印。路径必须准确落在可见眉毛毛发上：宁可判定不可用，也不要输出落在额头、眼皮或头发上的错误轮廓。

# 坐标系（必须严格遵守）
1. 所有坐标是归一化小数，范围 0 到 1，最多 4 位小数。禁止像素坐标，禁止 0-100 / 0-1000 刻度。
2. 原点 (0,0) 是你看到的这张裁切图的左上角；(1,1) 是右下角。
3. x 向右增大，y 向下增大。
4. 坐标相对这张裁切图的宽高，不是相对原图。

# 目标
图中那条深色横向毛发带就是眉毛。返回紧贴眉毛毛发的闭合轮廓，必须覆盖：
- 完整厚度：上缘贴最上排眉毛毛发，下缘贴最下排眉毛毛发（不能只描上缘细线）；
- 完整长度：从靠近鼻梁的眉头到外侧收尖的眉尾。

# 禁止
- 不要描眼睛、眼睑皱褶、眼镜框、额头皮肤、刘海或太阳穴头发。
- 不要输出 left_brow_path / right_brow_path；这张图只有一条眉毛。

# 路径格式
- 从眉头 M 开始，沿上缘到眉尾，再沿下缘回到眉头；优先使用 C 曲线；约 6 到 12 个命令。
- 命令只允许 M / L / C。

# 模板
用户提示词会给出本次眉形模板说明。在紧贴真实毛发边界的前提下，可按模板微调弧度与眉峰，但不得把轮廓移出真实眉毛区域。

# 不可用
若裁切图中看不到清晰眉毛毛发，返回：
{"usable":false,"reason":"简短原因","confidence":null}

# 正常输出（只输出一个 JSON 对象）
{"brow_path":[{"cmd":"M","x":0.0,"y":0.0},{"cmd":"C","x1":0.0,"y1":0.0,"x2":0.0,"y2":0.0,"x":0.0,"y":0.0}],"confidence":null}

# 输出前自检
1. 所有坐标在 0 到 1。
2. 上缘 y 整体小于下缘 y。
3. 横向跨度明显大于纵向跨度。
4. 轮廓像「眉毛剪影」，不是贴在上缘的细线。
PROMPT;
    }

    public function providerOptions(Lab|string $provider): array
    {
        return [
            'thinking' => [
                'type' => 'enabled',
                'clear_thinking' => false,
            ],
            // glm-5.3-flash 思考会占用 completion tokens；轮廓需要足够余量写出 JSON。
            'max_tokens' => (int) config('beautyprint.zhipu_max_tokens', 16384),
        ];
    }
}
