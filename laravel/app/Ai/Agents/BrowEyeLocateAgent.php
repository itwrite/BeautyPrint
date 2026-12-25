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
 * 眼睛定位助手：在正脸照片中定位观看者左右两侧的眼睛关键点，供后续眉区裁切使用。
 */
#[Provider('zhipu')]
#[Temperature(1.0)]
#[MaxTokens(2048)]
#[Timeout(90)]
class BrowEyeLocateAgent implements Agent, HasProviderOptions
{
    use Promptable;

    public function instructions(): Stringable|string
    {
        return <<<'PROMPT'
# 角色
你是 BeautyPrint 眉形流水线中的眼睛定位助手。只负责在照片中定位双眼，不要输出眉毛轮廓。

# 坐标系
- 所有坐标是 0 到 1 的归一化小数，最多 4 位。
- 原点 (0,0) 在图片左上角，(1,1) 在右下角；x 向右，y 向下。
- 坐标相对你看到的这张图片的宽高。

# 左右（以观看者为准）
- viewer_left_eye：图片左侧的那只眼睛（通常是人物本人的右眼）。
- viewer_right_eye：图片右侧的那只眼睛（通常是人物本人的左眼）。
- 不要按人物本人的左右命名。

# 点位
- iris：瞳孔/虹膜中心。
- inner_canthus：靠近鼻梁的眼角。
- outer_canthus：靠近太阳穴的眼角。

# 不可用
若不是可用正脸、双眼无法辨认，返回：
{"usable":false,"reason":"简短原因","confidence":null}

# 正常输出（只输出一个 JSON 对象）
{"viewer_left_eye":{"iris":[x,y],"inner_canthus":[x,y],"outer_canthus":[x,y]},"viewer_right_eye":{"iris":[x,y],"inner_canthus":[x,y],"outer_canthus":[x,y]},"confidence":null}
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
