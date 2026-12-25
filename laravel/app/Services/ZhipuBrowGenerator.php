<?php

namespace App\Services;

use App\Ai\Agents\BrowDesignAgent;
use App\Ai\Agents\BrowEyeLocateAgent;
use App\Ai\Agents\BrowFaceLocateAgent;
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
        $width = $photo->width_px;
        $height = $photo->height_px;
        if ((! $width || ! $height) && function_exists('getimagesizefromstring')) {
            $info = @getimagesizefromstring($bytes);
            if (is_array($info)) {
                $width = (int) $info[0];
                $height = (int) $info[1];
            }
        }
        if (! $width || ! $height) {
            throw new BrowGenerationException('unsupported_image', '无法读取照片尺寸。');
        }

        // Stage 0: face bbox on full image, then work inside that ROI.
        $faceContent = $this->callAgent(
            new BrowFaceLocateAgent,
            $this->buildFacePrompt($width, $height),
            $bytes,
            $mime,
            $apiKey,
            90,
        );
        $faceBox = $this->parseFaceOutput($faceContent);
        [$roiBytes, $roiW, $roiH] = $this->renderRoiJpeg($bytes, $faceBox, $width, $height);

        // Stage 1: eyes on face ROI (viewer left/right), then map to full-image coords.
        $eyesContent = $this->callAgent(
            new BrowEyeLocateAgent,
            $this->buildEyesPrompt($roiW, $roiH),
            $roiBytes,
            'image/jpeg',
            $apiKey,
            90,
        );
        $eyesRoi = $this->parseEyesOutput($eyesContent);
        $eyes = [
            'viewer_left_eye' => $this->mapEyeRoiToFull($eyesRoi['viewer_left_eye'], $faceBox),
            'viewer_right_eye' => $this->mapEyeRoiToFull($eyesRoi['viewer_right_eye'], $faceBox),
        ];

        // Stage 2: geometry builds brow crops ABOVE each eye in FULL coords (no local pixel contour).
        $crops = [
            'left' => $this->browCropFromEye($eyes['viewer_left_eye'], 'left'),
            'right' => $this->browCropFromEye($eyes['viewer_right_eye'], 'right'),
        ];

        $templateNote = self::TEMPLATE_DESCRIPTIONS[$templateId]
            ?? "按模板 {$templateId} 的风格设计。";
        $paths = [];
        $confidences = [];
        foreach (['left', 'right'] as $side) {
            $cropBytes = $this->renderBrowCropJpeg($bytes, $mime, $crops[$side], $width, $height);
            $content = $this->callAgent(
                new BrowDesignAgent,
                $this->buildCropContourPrompt($templateId, $templateNote, $side),
                $cropBytes,
                'image/jpeg',
                $apiKey,
                180,
            );
            [$path, $confidence] = $this->parseCropContourOutput($content, $side === 'left' ? '左' : '右');
            $paths[$side] = $this->mapPathFromCrop($path, $crops[$side]);
            $confidences[] = $confidence;
        }

        $left = $paths['left'];
        $right = $paths['right'];
        if ($this->centerX($left) > $this->centerX($right)) {
            [$left, $right] = [$right, $left];
        }

        $confidenceValues = array_values(array_filter($confidences, fn ($c) => $c !== null));
        $confidence = $confidenceValues === []
            ? null
            : array_sum($confidenceValues) / count($confidenceValues);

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


    private function buildFacePrompt(int $width, int $height): string
    {
        return "这是一张顾客照片，像素尺寸 {$width}x{$height}（宽x高）。请按系统说明返回包含双眉双眼的正脸 face_bbox。只输出一个 JSON 对象。";
    }

    private function buildEyesPrompt(int $width, int $height): string
    {
        return "这是一张顾客照片，像素尺寸 {$width}x{$height}（宽x高）。请按系统说明定位观看者左侧眼睛和观看者右侧眼睛的 iris / inner_canthus / outer_canthus。只输出一个 JSON 对象。";
    }

    private function buildCropContourPrompt(string $templateId, string $templateNote, string $side): string
    {
        $sideLabel = $side === 'left' ? '图片左侧眉毛（观看者左侧）' : '图片右侧眉毛（观看者右侧）';

        return "本次眉形模板：template_id={$templateId}。{$templateNote}\n"
            ."这张图是 {$sideLabel} 的垂直拉伸近景裁切。请按系统说明描摹图中这条眉毛毛发的闭合轮廓。\n"
            .'只输出一个 JSON 对象。';
    }

    /**
     * @param  array{iris: array{0: float, 1: float}, inner_canthus: array{0: float, 1: float}, outer_canthus: array{0: float, 1: float}}  $eye
     * @return array{0: float, 1: float, 2: float, 3: float}
     */
    private function browCropFromEye(array $eye, string $side): array
    {
        $iris = $eye['iris'];
        $inner = $eye['inner_canthus'];
        $outer = $eye['outer_canthus'];
        $ew = max(0.04, abs($outer[0] - $inner[0]));
        $eyeY = ($iris[1] + $inner[1] + $outer[1]) / 3.0;

        if ($side === 'left') {
            $x0 = min($outer[0], $inner[0]) - 0.35 * $ew;
            $x1 = max($outer[0], $inner[0]) + 0.55 * $ew;
        } else {
            $x0 = min($outer[0], $inner[0]) - 0.55 * $ew;
            $x1 = max($outer[0], $inner[0]) + 0.35 * $ew;
        }

        $y0 = $eyeY - 1.05 * $ew;
        $y1 = $eyeY + 0.12 * $ew;
        $x0 = max(0.0, $x0);
        $y0 = max(0.0, $y0);
        $x1 = min(1.0, $x1);
        $y1 = min(1.0, $y1);
        if ($y1 <= $y0 + 0.01) {
            $y0 = max(0.0, $eyeY - 0.12);
            $y1 = max($y0 + 0.02, $eyeY - 0.01);
        }

        return [$x0, $y0, $x1, $y1];
    }

    /**
     * @param  array{0: float, 1: float, 2: float, 3: float}  $box
     */
    private function renderBrowCropJpeg(string $bytes, string $mime, array $box, int $width, int $height): string
    {
        if (! function_exists('imagecreatefromstring')) {
            throw new BrowGenerationException('image_processing_unavailable', '服务器缺少 GD，无法裁切眉区。');
        }

        $src = @imagecreatefromstring($bytes);
        if ($src === false) {
            throw new BrowGenerationException('unsupported_image', '无法解码照片以裁切眉区。');
        }

        $sx = (int) floor($box[0] * $width);
        $sy = (int) floor($box[1] * $height);
        $ex = (int) ceil($box[2] * $width);
        $ey = (int) ceil($box[3] * $height);
        $cw = max(1, $ex - $sx);
        $ch = max(1, $ey - $sy);
        $crop = imagecrop($src, ['x' => $sx, 'y' => $sy, 'width' => $cw, 'height' => $ch]);
        imagedestroy($src);
        if ($crop === false) {
            throw new BrowGenerationException('image_crop_failed', '眉区裁切失败。');
        }

        $stretch = 3;
        $outW = max(520, $cw);
        $outH = max(1, (int) round($ch * ($outW / $cw) * $stretch));
        $dst = imagecreatetruecolor($outW, $outH);
        imagecopyresampled($dst, $crop, 0, 0, 0, 0, $outW, $outH, $cw, $ch);
        imagedestroy($crop);

        ob_start();
        imagejpeg($dst, null, 92);
        imagedestroy($dst);
        $jpeg = ob_get_clean();
        if (! is_string($jpeg) || $jpeg === '') {
            throw new BrowGenerationException('image_crop_failed', '眉区裁切编码失败。');
        }

        return $jpeg;
    }

    /**
     * @param  list<array<string, mixed>>  $path
     * @param  array{0: float, 1: float, 2: float, 3: float}  $box
     * @return list<array<string, mixed>>
     */
    private function mapPathFromCrop(array $path, array $box): array
    {
        [$x0, $y0, $x1, $y1] = $box;
        $out = [];
        foreach ($path as $cmd) {
            $mapped = ['cmd' => $cmd['cmd']];
            foreach ($cmd as $key => $value) {
                if ($key === 'cmd' || ! is_numeric($value)) {
                    continue;
                }
                $mapped[$key] = str_starts_with((string) $key, 'x')
                    ? round($x0 + ((float) $value) * ($x1 - $x0), 4)
                    : round($y0 + ((float) $value) * ($y1 - $y0), 4);
            }
            $out[] = $mapped;
        }

        return $out;
    }

    private function callAgent(object $agent, string $prompt, string $bytes, string $mime, string $apiKey, int $timeout): string
    {
        $model = (string) config('beautyprint.zhipu_model', 'glm-5.3-flash');

        try {
            $response = $agent->prompt(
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
            throw new BrowGenerationException('empty_model_content', '大模型没有返回可用的文本结果。');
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

    /**
     * @return array{
     *   viewer_left_eye: array{iris: array{0: float, 1: float}, inner_canthus: array{0: float, 1: float}, outer_canthus: array{0: float, 1: float}},
     *   viewer_right_eye: array{iris: array{0: float, 1: float}, inner_canthus: array{0: float, 1: float}, outer_canthus: array{0: float, 1: float}}
     * }
     */

    /** @return array{0: float, 1: float, 2: float, 3: float} */
    private function parseFaceOutput(string $content): array
    {
        $data = $this->extractJson($content, ['face_bbox', 'usable']);
        $this->assertUsable($data);
        $box = $data['face_bbox'] ?? null;
        if (! is_array($box) || count($box) < 4) {
            throw new BrowGenerationException('invalid_face_bbox', '大模型没有返回有效的人脸框。');
        }
        $x1 = $this->coord($box[0] ?? null, 'x1', '人脸框');
        $y1 = $this->coord($box[1] ?? null, 'y1', '人脸框');
        $x2 = $this->coord($box[2] ?? null, 'x2', '人脸框');
        $y2 = $this->coord($box[3] ?? null, 'y2', '人脸框');
        if ($x2 <= $x1 + 0.05 || $y2 <= $y1 + 0.05) {
            throw new BrowGenerationException('invalid_face_bbox', '人脸框过小，无法用于眉形定位。');
        }
        // Expand slightly so brows near hairline stay inside.
        $padX = 0.04 * ($x2 - $x1);
        $padY = 0.08 * ($y2 - $y1);
        return [
            max(0.0, $x1 - $padX),
            max(0.0, $y1 - $padY),
            min(1.0, $x2 + $padX),
            min(1.0, $y2 + $padY),
        ];
    }

    /**
     * @param  array{0: float, 1: float, 2: float, 3: float}  $box
     * @return array{0: string, 1: int, 2: int}
     */
    private function renderRoiJpeg(string $bytes, array $box, int $width, int $height): array
    {
        if (! function_exists('imagecreatefromstring')) {
            throw new BrowGenerationException('image_processing_unavailable', '服务器缺少 GD，无法裁切人脸。');
        }
        $src = @imagecreatefromstring($bytes);
        if ($src === false) {
            throw new BrowGenerationException('unsupported_image', '无法解码照片以裁切人脸。');
        }
        $sx = (int) floor($box[0] * $width);
        $sy = (int) floor($box[1] * $height);
        $ex = (int) ceil($box[2] * $width);
        $ey = (int) ceil($box[3] * $height);
        $cw = max(1, $ex - $sx);
        $ch = max(1, $ey - $sy);
        $crop = imagecrop($src, ['x' => $sx, 'y' => $sy, 'width' => $cw, 'height' => $ch]);
        imagedestroy($src);
        if ($crop === false) {
            throw new BrowGenerationException('image_crop_failed', '人脸裁切失败。');
        }
        $outW = max(720, $cw);
        $outH = max(1, (int) round($ch * ($outW / $cw)));
        $dst = imagecreatetruecolor($outW, $outH);
        imagecopyresampled($dst, $crop, 0, 0, 0, 0, $outW, $outH, $cw, $ch);
        imagedestroy($crop);
        ob_start();
        imagejpeg($dst, null, 92);
        imagedestroy($dst);
        $jpeg = ob_get_clean();
        if (! is_string($jpeg) || $jpeg === '') {
            throw new BrowGenerationException('image_crop_failed', '人脸裁切编码失败。');
        }
        return [$jpeg, $outW, $outH];
    }

    /**
     * @param  array{iris: array{0: float, 1: float}, inner_canthus: array{0: float, 1: float}, outer_canthus: array{0: float, 1: float}}  $eye
     * @param  array{0: float, 1: float, 2: float, 3: float}  $faceBox
     * @return array{iris: array{0: float, 1: float}, inner_canthus: array{0: float, 1: float}, outer_canthus: array{0: float, 1: float}}
     */
    private function mapEyeRoiToFull(array $eye, array $faceBox): array
    {
        $map = function (array $pt) use ($faceBox): array {
            return [
                round($faceBox[0] + $pt[0] * ($faceBox[2] - $faceBox[0]), 4),
                round($faceBox[1] + $pt[1] * ($faceBox[3] - $faceBox[1]), 4),
            ];
        };
        return [
            'iris' => $map($eye['iris']),
            'inner_canthus' => $map($eye['inner_canthus']),
            'outer_canthus' => $map($eye['outer_canthus']),
        ];
    }

    private function parseEyesOutput(string $content): array
    {
        $data = $this->extractJson($content, ['viewer_left_eye', 'viewer_right_eye', 'usable']);
        $this->assertUsable($data);

        $left = $this->validateEye($data['viewer_left_eye'] ?? null, '左');
        $right = $this->validateEye($data['viewer_right_eye'] ?? null, '右');
        if ($left['iris'][0] > $right['iris'][0]) {
            [$left, $right] = [$right, $left];
        }

        return [
            'viewer_left_eye' => $left,
            'viewer_right_eye' => $right,
        ];
    }

    /**
     * @return array{0: list<array<string, mixed>>, 1: float|null}
     */
    private function parseCropContourOutput(string $content, string $side): array
    {
        $data = $this->extractJson($content, ['brow_path', 'usable']);
        $this->assertUsable($data);
        $path = $this->validatePath($data['brow_path'] ?? null, $side);

        return [$path, $this->confidence($data['confidence'] ?? null)];
    }

    /** @param array<string, mixed> $data */
    private function assertUsable(array $data): void
    {
        if (array_key_exists('usable', $data) && in_array($data['usable'], [false, 'false', 0, '0'], true)) {
            $reason = is_string($data['reason'] ?? null) ? trim($data['reason']) : '';
            throw new BrowGenerationException(
                'photo_not_usable',
                '大模型判断这张照片无法用于眉形设计'.($reason !== '' ? '：'.mb_substr($reason, 0, 120) : '').'。请换一张清晰的正面照片。'
            );
        }
    }

    /**
     * @param  list<string>  $requiredAny
     * @return array<string, mixed>
     */
    private function extractJson(string $content, array $requiredAny): array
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
            if (! is_array($parsed)) {
                continue;
            }
            if (array_is_list($parsed) && isset($parsed[0]) && is_array($parsed[0])) {
                $parsed = $parsed[0];
            }
            foreach ($requiredAny as $key) {
                if (array_key_exists($key, $parsed)) {
                    return $parsed;
                }
            }
        }

        $excerpt = mb_substr(preg_replace('/\s+/u', ' ', $text) ?? $text, 0, 160);
        throw new BrowGenerationException(
            'model_output_not_json',
            '大模型返回的内容不是有效的 JSON，无法得到眉形路径。片段：'.$excerpt
        );
    }

    /**
     * @return array{iris: array{0: float, 1: float}, inner_canthus: array{0: float, 1: float}, outer_canthus: array{0: float, 1: float}}
     */
    private function validateEye(mixed $raw, string $side): array
    {
        if (! is_array($raw)) {
            throw new BrowGenerationException('invalid_eye_landmarks', "大模型没有返回{$side}眼关键点。");
        }

        return [
            'iris' => $this->validatePoint($raw['iris'] ?? null, $side.'眼 iris'),
            'inner_canthus' => $this->validatePoint($raw['inner_canthus'] ?? $raw['iris'] ?? null, $side.'眼 inner_canthus'),
            'outer_canthus' => $this->validatePoint($raw['outer_canthus'] ?? $raw['iris'] ?? null, $side.'眼 outer_canthus'),
        ];
    }

    /** @return array{0: float, 1: float} */
    private function validatePoint(mixed $raw, string $label): array
    {
        if (! is_array($raw) || count($raw) < 2) {
            throw new BrowGenerationException('invalid_eye_landmarks', "{$label} 格式错误。");
        }
        $x = $this->coord($raw[0] ?? null, 'x', $label);
        $y = $this->coord($raw[1] ?? null, 'y', $label);

        return [$x, $y];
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
            throw new BrowGenerationException('invalid_brow_path', "{$side}路径缺少有效坐标 {$name}。");
        }
        if (! is_numeric($value)) {
            throw new BrowGenerationException('invalid_brow_path', "{$side}路径坐标 {$name} 不是数字。");
        }
        $number = (float) $value;
        if (! is_finite($number)) {
            throw new BrowGenerationException('invalid_brow_path', "{$side}路径坐标 {$name} 不是有限数字。");
        }
        if ($number < -0.01 || $number > 1.01) {
            throw new BrowGenerationException('invalid_brow_path', "{$side}路径坐标 {$name}={$number} 超出 0 到 1 的范围。");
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
