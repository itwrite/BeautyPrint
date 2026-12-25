<?php

namespace App\Services;

use App\Exceptions\BrowGenerationException;
use App\Models\CustomerPhoto;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Storage;

class ZhipuBrowGenerator
{
    public const PROVIDER_NAME = 'ZhipuGLM';

    private const TEMPLATE_DESCRIPTIONS = [
        'natural_brow' => '自然眉：顺着顾客自身眉毛的自然走向和毛流，保留原生形态，略带自然弧度。',
        'standard_brow' => '标准眉：眉头略低于眉峰，眉峰位于眉长约三分之二处，眉尾自然收细，比例协调。',
        'soft_powder_brow' => '柔雾眉：整体柔和、边缘朦胧的雾状眉形，弧度平缓，眉峰不明显。',
        'crescent_brow' => '弯月眉：弧度明显、形似弯月，眉峰圆润，眉尾向下弯。',
        'straight_brow' => '平直眉：整体平直，眉峰不明显，眉尾与眉头高度接近。',
        'custom_brow' => '定制眉：结合顾客脸型、五官比例和原有眉毛，给出最适合的个性化眉形。',
    ];

    /**
     * @return array{
     *   preview_asset_key: null,
     *   left_brow_path: list<array<string, mixed>>,
     *   right_brow_path: list<array<string, mixed>>,
     *   confidence: float|null,
     *   model_version: string,
     *   provider: string,
     *   is_mock: false
     * }
     */
    public function generate(CustomerPhoto $photo, string $templateId): array
    {
        $apiKey = (string) config('beautyprint.zhipu_api_key');
        if ($apiKey === '') {
            throw new BrowGenerationException(
                'zhipu_not_configured',
                '未配置智谱 API Key（ZHIPU_API_KEY），无法调用大模型。'
            );
        }

        [$bytes, $mime] = $this->loadPhotoBytes($photo);
        $prompt = $this->buildPrompt($templateId, $photo->width_px, $photo->height_px);
        $content = $this->callZhipu($apiKey, $bytes, $mime, $prompt);
        [$left, $right, $confidence] = $this->parseModelOutput($content);

        return [
            'preview_asset_key' => null,
            'left_brow_path' => $left,
            'right_brow_path' => $right,
            'confidence' => $confidence,
            'model_version' => (string) config('beautyprint.zhipu_model', 'glm-4.6v'),
            'provider' => self::PROVIDER_NAME,
            'is_mock' => false,
        ];
    }

    /** @return array{0: string, 1: string} */
    private function loadPhotoBytes(CustomerPhoto $photo): array
    {
        $disk = Storage::disk($photo->storage_disk);
        if (! $disk->exists($photo->storage_path)) {
            throw new BrowGenerationException('image_missing', '找不到任务对应的照片文件。');
        }

        $bytes = $disk->get($photo->storage_path);
        if ($bytes === null || $bytes === '') {
            throw new BrowGenerationException('image_download_failed', '读取到的照片为空。');
        }

        $maxBytes = (int) config('beautyprint.zhipu_image_max_bytes', 8_000_000);
        if (strlen($bytes) > $maxBytes) {
            throw new BrowGenerationException('image_too_large', '照片文件过大，无法发送给模型。');
        }

        return [$bytes, $this->sniffMime($bytes, $photo->mime_type)];
    }

    private function sniffMime(string $data, ?string $fallback): string
    {
        if (str_starts_with($data, "\xff\xd8\xff")) {
            return 'image/jpeg';
        }
        if (str_starts_with($data, "\x89PNG\r\n\x1a\n")) {
            return 'image/png';
        }
        if (str_starts_with($data, 'RIFF') && substr($data, 8, 4) === 'WEBP') {
            return 'image/webp';
        }

        $header = is_string($fallback) ? strtolower(trim(explode(';', $fallback)[0])) : '';
        if (in_array($header, ['image/jpeg', 'image/png', 'image/webp'], true)) {
            return $header;
        }

        throw new BrowGenerationException('unsupported_image', '照片格式不支持，请使用 JPEG、PNG 或 WebP 照片。');
    }

    private function buildPrompt(string $templateId, ?int $width, ?int $height): string
    {
        $description = self::TEMPLATE_DESCRIPTIONS[$templateId]
            ?? "按模板 {$templateId} 的风格设计。";
        $sizeNote = ($width && $height) ? "图片尺寸为 {$width}x{$height} 像素。" : '';

        return
            '你是一名专业纹绣眉形设计师。请观察这张顾客正面照片，为顾客设计眉形，'
            .'并给出左右眉毛的轮廓路径。'."\n"
            ."用户选择的眉形模板 template_id = {$templateId}。{$description}\n"
            .'设计风格 style = natural。左右眉形应尽量对称。'."\n"
            ."{$sizeNote}\n"
            .'坐标要求：使用归一化坐标，x 和 y 都在 0 到 1 之间，保留 3 到 4 位小数；'
            .'x 是相对图片宽度的比例，从左到右增大；y 是相对图片高度的比例，从上到下增大。'
            .'left_brow_path 指图片左侧的那条眉毛，right_brow_path 指图片右侧的那条眉毛。'."\n"
            .'路径格式：每条路径是一个命令数组，第一个命令必须是 '
            .'{"cmd":"M","x":...,"y":...}（眉头起点），之后用若干 '
            .'{"cmd":"C","x1":...,"y1":...,"x2":...,"y2":...,"x":...,"y":...} 三次贝塞尔曲线'
            .'沿眉毛上缘描到眉尾，再沿下缘回到眉头，形成闭合的眉毛轮廓；必要时可以用 '
            .'{"cmd":"L","x":...,"y":...} 直线。每条路径建议 3 到 8 段曲线。'
            .'轮廓必须贴合照片中顾客眉毛的实际位置。'."\n"
            .'只输出一个 JSON 对象，不要输出任何解释文字，不要使用 Markdown 代码块。格式如下：'."\n"
            .'{"left_brow_path":[{"cmd":"M","x":0.0,"y":0.0},{"cmd":"C","x1":0.0,"y1":0.0,"x2":0.0,"y2":0.0,"x":0.0,"y":0.0}],'
            .'"right_brow_path":[{"cmd":"M","x":0.0,"y":0.0},{"cmd":"C","x1":0.0,"y1":0.0,"x2":0.0,"y2":0.0,"x":0.0,"y":0.0}],'
            .'"confidence":null}';
    }

    private function callZhipu(string $apiKey, string $bytes, string $mime, string $prompt): string
    {
        $dataUrl = 'data:'.$mime.';base64,'.base64_encode($bytes);
        $model = (string) config('beautyprint.zhipu_model', 'glm-4.6v');
        $base = rtrim((string) config('beautyprint.zhipu_base_url'), '/');
        $url = $base.'/chat/completions';
        $timeout = (int) config('beautyprint.zhipu_timeout_seconds', 90);

        $payload = [
            'model' => $model,
            'messages' => [
                [
                    'role' => 'user',
                    'content' => [
                        ['type' => 'image_url', 'image_url' => ['url' => $dataUrl]],
                        ['type' => 'text', 'text' => $prompt],
                    ],
                ],
            ],
            'thinking' => ['type' => 'disabled'],
            'temperature' => 0.2,
            'max_tokens' => (int) config('beautyprint.zhipu_max_tokens', 4096),
        ];

        try {
            $response = Http::timeout($timeout)
                ->withToken($apiKey)
                ->acceptJson()
                ->asJson()
                ->post($url, $payload);
        } catch (\Illuminate\Http\Client\ConnectionException $e) {
            throw new BrowGenerationException('zhipu_timeout', '调用智谱大模型超时，请稍后重试。', $e);
        }

        if (! $response->successful()) {
            $detail = $this->errorDetail($response->json(), $response->body(), $apiKey);
            throw new BrowGenerationException(
                'zhipu_api_error',
                '智谱大模型返回错误 HTTP '.$response->status().'：'.$detail
            );
        }

        $body = $response->json();
        $content = data_get($body, 'choices.0.message.content');

        if (is_array($content)) {
            $parts = [];
            foreach ($content as $part) {
                if (is_array($part)) {
                    $parts[] = (string) ($part['text'] ?? '');
                }
            }
            $content = implode('', $parts);
        }

        if (! is_string($content) || trim($content) === '') {
            throw new BrowGenerationException('zhipu_empty_response', '智谱大模型没有返回内容。');
        }

        return $content;
    }

    private function errorDetail(mixed $json, string $rawBody, string $apiKey): string
    {
        $err = is_array($json) ? ($json['error'] ?? $json) : $rawBody;
        if (is_array($err)) {
            $text = trim(($err['code'] ?? '').' '.($err['message'] ?? ''));
        } else {
            $text = is_string($err) ? $err : '无详细信息';
        }
        $text = str_replace($apiKey, '***', $text);

        return mb_substr($text !== '' ? $text : '无详细信息', 0, 300);
    }

    /** @return array{0: list<array<string, mixed>>, 1: list<array<string, mixed>>, 2: float|null} */
    private function parseModelOutput(string $content): array
    {
        $data = $this->extractJson($content);
        $left = $this->validatePath($data['left_brow_path'] ?? null, '左');
        $right = $this->validatePath($data['right_brow_path'] ?? null, '右');

        if ($this->centerX($left) > $this->centerX($right)) {
            [$left, $right] = [$right, $left];
        }

        return [$left, $right, $this->confidence($data['confidence'] ?? null)];
    }

    /** @return array<string, mixed> */
    private function extractJson(string $content): array
    {
        $text = trim($content);
        $fence = chr(96).chr(96).chr(96);
        if (preg_match('/'.preg_quote($fence, '/').'(?:json)?\s*(.*?)'.preg_quote($fence, '/').'/is', $text, $m)) {
            $text = trim($m[1]);
        }

        $candidates = [$text];
        $start = strpos($text, '{');
        $end = strrpos($text, '}');
        if ($start !== false && $end !== false && $end > $start) {
            $candidates[] = substr($text, $start, $end - $start + 1);
        }

        foreach ($candidates as $candidate) {
            $parsed = json_decode($candidate, true);
            if (is_array($parsed)) {
                return $parsed;
            }
        }

        throw new BrowGenerationException('model_output_not_json', '大模型返回的内容不是有效的 JSON，无法得到眉形路径。');
    }

    /** @return list<array<string, mixed>> */
    private function validatePath(mixed $raw, string $side): array
    {
        if (! is_array($raw) || $raw === []) {
            throw new BrowGenerationException('invalid_brow_path', "大模型没有返回{$side}眉路径。");
        }
        if (count($raw) > 60) {
            throw new BrowGenerationException('invalid_brow_path', "{$side}眉路径命令过多。");
        }

        $commands = [];
        foreach (array_values($raw) as $index => $item) {
            if (! is_array($item)) {
                throw new BrowGenerationException('invalid_brow_path', "{$side}眉路径第 ".($index + 1).' 个命令格式错误。');
            }
            $cmd = strtoupper(trim((string) ($item['cmd'] ?? '')));
            if ($index === 0 && $cmd !== 'M') {
                throw new BrowGenerationException('invalid_brow_path', "{$side}眉路径必须以 M 命令开始。");
            }
            if ($cmd === 'M' && $index !== 0) {
                throw new BrowGenerationException('invalid_brow_path', "{$side}眉路径中出现了多个 M 命令。");
            }
            if (in_array($cmd, ['M', 'L'], true)) {
                $commands[] = [
                    'cmd' => $cmd,
                    'x' => $this->coord($item['x'] ?? null, 'x', $side),
                    'y' => $this->coord($item['y'] ?? null, 'y', $side),
                ];
            } elseif ($cmd === 'C') {
                $commands[] = [
                    'cmd' => 'C',
                    'x1' => $this->coord($item['x1'] ?? null, 'x1', $side),
                    'y1' => $this->coord($item['y1'] ?? null, 'y1', $side),
                    'x2' => $this->coord($item['x2'] ?? null, 'x2', $side),
                    'y2' => $this->coord($item['y2'] ?? null, 'y2', $side),
                    'x' => $this->coord($item['x'] ?? null, 'x', $side),
                    'y' => $this->coord($item['y'] ?? null, 'y', $side),
                ];
            } else {
                throw new BrowGenerationException('invalid_brow_path', "{$side}眉路径包含不支持的命令 ".($cmd !== '' ? $cmd : '(空)').'。');
            }
        }

        if (count($commands) < 2) {
            throw new BrowGenerationException('invalid_brow_path', "{$side}眉路径只有起点，没有描绘出眉形。");
        }

        $xs = [];
        foreach ($commands as $c) {
            foreach (['x', 'x1', 'x2'] as $key) {
                if (isset($c[$key])) {
                    $xs[] = $c[$key];
                }
            }
        }
        if (max($xs) - min($xs) < 0.01) {
            throw new BrowGenerationException('invalid_brow_path', "{$side}眉路径没有横向展开，无法构成眉形。");
        }

        return $commands;
    }

    private function coord(mixed $value, string $name, string $side): float
    {
        if (is_bool($value) || (! is_int($value) && ! is_float($value) && ! is_string($value))) {
            throw new BrowGenerationException('invalid_brow_path', "{$side}眉路径缺少有效坐标 {$name}。");
        }
        if (! is_numeric($value)) {
            throw new BrowGenerationException('invalid_brow_path', "{$side}眉路径坐标 {$name} 不是数字。");
        }
        $number = (float) $value;
        if (! is_finite($number)) {
            throw new BrowGenerationException('invalid_brow_path', "{$side}眉路径坐标 {$name} 不是有限数字。");
        }
        if ($number < -0.01 || $number > 1.01) {
            throw new BrowGenerationException('invalid_brow_path', "{$side}眉路径坐标 {$name}={$number} 超出 0 到 1 的范围。");
        }

        return round(min(1.0, max(0.0, $number)), 4);
    }

    /** @param list<array<string, mixed>> $path */
    private function centerX(array $path): float
    {
        $xs = array_map(fn ($c) => (float) $c['x'], $path);

        return array_sum($xs) / count($xs);
    }

    private function confidence(mixed $value): ?float
    {
        if (is_bool($value) || (! is_int($value) && ! is_float($value))) {
            return null;
        }
        $number = (float) $value;
        if (! is_finite($number) || $number < 0 || $number > 1) {
            return null;
        }

        return $number;
    }
}
