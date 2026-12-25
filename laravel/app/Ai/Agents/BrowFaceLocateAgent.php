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
 * 人脸框定位助手：在顾客照片中给出可用于眉眼定位的正脸区域。
 */
#[Provider('zhipu')]
#[Temperature(1.0)]
#[MaxTokens(2048)]
#[Timeout(90)]
class BrowFaceLocateAgent implements Agent, HasProviderOptions
{
    use Promptable;

    public function instructions(): Stringable|string
    {
        return <<<'PROMPT'
# 角色
你是 BeautyPrint 眉形流水线中的人脸定位助手。只返回正脸区域框，不要输出眉毛轮廓。

# 坐标系
- 坐标 0 到 1，原点左上，x 向右，y 向下，相对整张图片。

# 输出
返回紧贴面部的框 [x1,y1,x2,y2]，需包含额头到下巴、左右面颊，并完整包含双眼与双眉。
不要裁掉眉毛上方的额头，也不要只框住眼睛。

# 不可用
{"usable":false,"reason":"简短原因","confidence":null}

# 正常
{"face_bbox":[x1,y1,x2,y2],"confidence":null}
PROMPT;
    }

    public function providerOptions(Lab|string $provider): array
    {
        return [
            'thinking' => [
                'type' => 'enabled',
                'clear_thinking' => false,
            ],
            'max_tokens' => 2048,
        ];
    }
}
