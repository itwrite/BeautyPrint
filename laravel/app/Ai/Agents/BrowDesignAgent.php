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
 * 眉形设计助手：接收顾客正面照片，调用智谱 GLM 视觉模型，返回左右眉轮廓路径 JSON。
 *
 * 通过 Laravel AI SDK 的 openai-compatible 驱动访问智谱（config/ai.php 中的 zhipu）。
 */
#[Provider('zhipu')]
#[Temperature(0.1)]
#[MaxTokens(4096)]
#[Timeout(90)]
class BrowDesignAgent implements Agent, HasProviderOptions
{
    use Promptable;

    /**
     * Get the instructions that the agent should follow.
     */
    public function instructions(): Stringable|string
    {
        return '你是纹绣眉形设计师。根据顾客正面照片，按指定模板设计左右眉轮廓。'
            .'只输出一个 JSON 对象，禁止解释、禁止 Markdown。';
    }

    /**
     * Provider-specific request options merged into the chat completions body.
     *
     * glm-4.6v 默认会先输出思考内容，关闭思考后 content 才稳定返回 JSON。
     *
     * @return array<string, mixed>
     */
    public function providerOptions(Lab|string $provider): array
    {
        return [
            'thinking' => ['type' => 'disabled'],
            'max_tokens' => (int) config('beautyprint.zhipu_max_tokens', 4096),
        ];
    }
}
