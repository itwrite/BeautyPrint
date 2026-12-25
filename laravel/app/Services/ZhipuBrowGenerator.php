<?php

namespace App\Services;

use App\Ai\Agents\BrowDesignAgent;
use App\Exceptions\BrowGenerationException;
use App\Models\CustomerPhoto;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\RequestException;
use Illuminate\Support\Facades\Storage;
use Laravel\Ai\Exceptions\ProviderConnectionException;
use Laravel\Ai\Files\Image;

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
            'model_version' => (string) config('beautyprint.zhipu_model', 'glm-5.3-flash'),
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
        $sizeNote = ($width && $height)
            ? "图片像素尺寸为 {$width}x{$height}（宽 x 高），仅用于理解宽高比例；输出坐标仍必须是相对整张图片宽高的 0 到 1 归一化小数，不要输出像素值。"
            : '';

        return
            "本次眉形模板：template_id={$templateId}。{$description}
"
            .($sizeNote !== '' ? $sizeNote."
" : '')
            ."请严格按照系统说明中的坐标系、左右定义、轮廓要求和输出格式，描摹照片中图片左侧眉毛和图片右侧眉毛的闭合轮廓。
"
            ."输出前完成系统说明中的自检；如果照片没有可用的正脸或眉毛无法辨认，按不可用照片的格式返回，不要编造眉形。
"
            .'只输出一个 JSON 对象。';
    }

    /**
     * Ask the Laravel AI SDK brow design agent (BrowDesignAgent) to design brows from the photo.
     * The agent talks to Zhipu through the SDK's openai-compatible provider configured as "zhipu".
     */
    private function callZhipu(string $apiKey, string $bytes, string $mime, string $prompt): string
    {
        $model = (string) config('beautyprint.zhipu_model', 'glm-5.3-flash');
        $timeout = (int) config('beautyprint.zhipu_timeout_seconds', 90);

        try {
            $response = (new BrowDesignAgent)->prompt(
                $prompt,
                attachments: [Image::fromBase64(base64_encode($bytes), $mime)],
                provider: 'zhipu',
                model: $model,
                timeout: $timeout,
            );
        } catch (ProviderConnectionException|ConnectionException $e) {
            throw new BrowGenerationException('zhipu_timeout', '调用智谱大模型超时，请稍后重试。', $e);
        } catch (RequestException $e) {
            $detail = $this->errorDetail($e->response->json(), $e->response->body(), $apiKey);
            throw new BrowGenerationException(
                'zhipu_api_error',
                '智谱大模型返回错误 HTTP '.$e->response->status().'：'.$detail,
                $e
            );
        }

        $content = $response->text;

        if (trim($content) === '') {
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

        // 模型判定照片没有可用的正脸或眉毛无法辨认时，不接受任何眉形，任务按失败处理。
        if (array_key_exists('usable', $data) && in_array($data['usable'], [false, 'false', 0, '0'], true)) {
            $reason = is_string($data['reason'] ?? null) ? trim($data['reason']) : '';
            throw new BrowGenerationException(
                'photo_not_usable',
                '大模型判断这张照片无法用于眉形设计'.($reason !== '' ? '：'.mb_substr($reason, 0, 120) : '').'。请换一张清晰的正面照片。'
            );
        }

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
        $text = preg_replace('/^\xEF\xBB\xBF/', '', $text) ?? $text;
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

        $length = strlen($text);
        for ($i = 0; $i < $length; $i++) {
            if ($text[$i] !== '{') {
                continue;
            }
            $depth = 0;
            for ($j = $i; $j < $length; $j++) {
                $ch = $text[$j];
                if ($ch === '{') {
                    $depth++;
                } elseif ($ch === '}') {
                    $depth--;
                    if ($depth === 0) {
                        $candidates[] = substr($text, $i, $j - $i + 1);
                        break;
                    }
                }
            }
        }

        foreach ($candidates as $candidate) {
            $parsed = json_decode($candidate, true);
            if (is_array($parsed) && (isset($parsed['left_brow_path']) || isset($parsed['right_brow_path']) || $this->declaresUnusable($parsed))) {
                return $parsed;
            }
            if (is_array($parsed) && array_is_list($parsed) && isset($parsed[0]) && is_array($parsed[0])) {
                $first = $parsed[0];
                if (isset($first['left_brow_path']) || isset($first['right_brow_path']) || $this->declaresUnusable($first)) {
                    return $first;
                }
            }
        }

        $excerpt = mb_substr(preg_replace('/\s+/u', ' ', $text) ?? $text, 0, 160);
        throw new BrowGenerationException(
            'model_output_not_json',
            '大模型返回的内容不是有效的 JSON，无法得到眉形路径。片段：'.$excerpt
        );
    }

    /** @param array<mixed> $parsed */
    private function declaresUnusable(array $parsed): bool
    {
        return array_key_exists('usable', $parsed)
            && in_array($parsed['usable'], [false, 'false', 0, '0'], true);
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
