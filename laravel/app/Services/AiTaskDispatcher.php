<?php

namespace App\Services;

use App\Models\AiTask;
use App\Models\CustomerPhoto;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\URL;
use RuntimeException;

class AiTaskDispatcher
{
    public function __construct(private readonly ServiceSignature $signatures)
    {
    }

    public function submit(AiTask $task): void
    {
        if (! $task->canTransitionTo(AiTask::STATUS_SUBMITTING)) {
            return;
        }

        $task->status = AiTask::STATUS_SUBMITTING;
        $task->attempt_count = (int) $task->attempt_count + 1;
        $task->submitted_at = now();
        $task->save();

        $photo = CustomerPhoto::query()->findOrFail($task->customer_photo_id);
        $imageUrl = $this->temporaryPhotoUrl($photo);

        $payload = [
            'task_id' => $task->public_id,
            'callback_url' => rtrim((string) config('beautyprint.ai_callback_public_base_url'), '/').'/internal/v1/ai-callbacks',
            'input' => [
                'image_read_url' => $imageUrl,
                'image_width' => $photo->width_px,
                'image_height' => $photo->height_px,
                'face_landmarks' => new \stdClass(),
                'template_id' => $task->template_id ?? 'natural_brow',
                'template_version' => $task->template_version ?? '1.0',
                'design_options' => [
                    'style' => 'natural',
                    'symmetry' => true,
                ],
            ],
        ];

        $raw = json_encode($payload, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
        if ($raw === false) {
            throw new RuntimeException('Failed to encode AI task payload.');
        }

        $signed = $this->signatures->sign($raw);
        $base = rtrim((string) config('beautyprint.ai_service_base_url'), '/');
        $url = $base.'/internal/v1/brow-design-tasks';

        $response = Http::timeout(15)
            ->withHeaders([
                'Content-Type' => 'application/json',
                'X-Service-Timestamp' => $signed['timestamp'],
                'X-Service-Signature' => $signed['signature'],
                'X-Request-Id' => $task->public_id,
            ])
            ->withBody($raw, 'application/json')
            ->post($url);

        if (! $response->successful()) {
            $task->status = AiTask::STATUS_FAILED;
            $task->error_code = 'ai_submit_failed';
            $task->error_message = 'Python AI service rejected the task: HTTP '.$response->status();
            $task->completed_at = now();
            $task->save();
            Log::warning('AI submit failed', ['task' => $task->public_id, 'body' => $response->body()]);

            return;
        }

        $body = $response->json();
        $task->ai_job_id = is_array($body) ? ($body['ai_job_id'] ?? null) : null;
        $task->request_payload = $payload;
        $task->status = AiTask::STATUS_PROCESSING;
        $task->save();
    }

    private function temporaryPhotoUrl(CustomerPhoto $photo): string
    {
        return URL::temporarySignedRoute(
            'internal.photos.read',
            now()->addMinutes(15),
            ['photo' => $photo->id]
        );
    }
}
