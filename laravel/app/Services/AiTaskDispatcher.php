<?php

namespace App\Services;

use App\Exceptions\BrowGenerationException;
use App\Models\AiTask;
use App\Models\CustomerPhoto;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;

class AiTaskDispatcher
{
    public function __construct(private readonly ZhipuBrowGenerator $generator)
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
        $task->ai_job_id = 'zhipu_'.Str::uuid()->toString();
        $task->save();

        if (! $task->canTransitionTo(AiTask::STATUS_PROCESSING)) {
            return;
        }

        $task->status = AiTask::STATUS_PROCESSING;
        $task->request_payload = [
            'provider' => ZhipuBrowGenerator::PROVIDER_NAME,
            'model' => (string) config('beautyprint.zhipu_model', 'glm-5.3-flash'),
            'template_id' => $task->template_id ?? 'natural_brow',
            'template_version' => $task->template_version ?? '1.0',
            'customer_photo_id' => $task->customer_photo_id,
        ];
        $task->save();

        try {
            $photo = CustomerPhoto::query()->findOrFail($task->customer_photo_id);
            $result = $this->generator->generate($photo, (string) ($task->template_id ?? 'natural_brow'));

            if (! $task->canTransitionTo(AiTask::STATUS_SUCCEEDED)) {
                return;
            }

            $task->status = AiTask::STATUS_SUCCEEDED;
            $task->result_payload = $result;
            $task->error_code = null;
            $task->error_message = null;
            $task->completed_at = now();
            $task->save();
        } catch (BrowGenerationException $e) {
            $this->failTask($task, $e->errorCode, $e->getMessage());
        } catch (\Throwable $e) {
            Log::error('AI brow generation failed unexpectedly', [
                'task' => $task->public_id,
                'error' => $e->getMessage(),
            ]);
            $this->failTask($task, 'ai_internal_error', '眉形生成失败，请稍后重试。');
        }
    }

    private function failTask(AiTask $task, string $code, string $message): void
    {
        $task->refresh();
        if (! $task->canTransitionTo(AiTask::STATUS_FAILED)) {
            return;
        }

        $task->status = AiTask::STATUS_FAILED;
        $task->error_code = $code;
        $task->error_message = $message;
        $task->completed_at = now();
        $task->save();
    }
}
