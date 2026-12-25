<?php

namespace App\Http\Controllers\Internal;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Api\Concerns\ApiResponses;
use App\Models\AiCallbackReceipt;
use App\Models\AiTask;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class AiCallbackController extends Controller
{
    use ApiResponses;

    public function __invoke(Request $request)
    {
        $data = $request->validate([
            'task_id' => ['required', 'string'],
            'ai_job_id' => ['required', 'string'],
            'status' => ['required', 'in:succeeded,failed'],
            'result' => ['nullable', 'array'],
            'error' => ['nullable', 'array'],
        ]);

        $task = AiTask::query()->where('public_id', $data['task_id'])->first();
        if ($task === null) {
            return $this->fail('task_not_found', 'Unknown task_id.', 404);
        }

        $existing = AiCallbackReceipt::query()
            ->where('task_public_id', $data['task_id'])
            ->where('ai_job_id', $data['ai_job_id'])
            ->where('status', $data['status'])
            ->first();

        if ($existing !== null) {
            return $this->ok(['idempotent' => true, 'task_id' => $task->public_id, 'status' => $task->status]);
        }

        if (! $task->canTransitionTo($data['status'])) {
            if ($task->status === $data['status']) {
                return $this->ok(['idempotent' => true, 'task_id' => $task->public_id, 'status' => $task->status]);
            }

            return $this->fail(
                'illegal_transition',
                "Cannot transition from {$task->status} to {$data['status']}.",
                409
            );
        }

        DB::transaction(function () use ($task, $data, $request) {
            $task->ai_job_id = $data['ai_job_id'];
            $task->status = $data['status'];
            $task->completed_at = now();

            if ($data['status'] === AiTask::STATUS_SUCCEEDED) {
                $result = $data['result'] ?? [];
                $task->result_payload = $result;
                $task->error_code = null;
                $task->error_message = null;
            } else {
                $error = $data['error'] ?? [];
                $task->error_code = $error['code'] ?? 'ai_failed';
                $task->error_message = $error['message'] ?? 'AI task failed.';
            }

            $task->save();

            AiCallbackReceipt::query()->create([
                'ai_task_id' => $task->id,
                'task_public_id' => $data['task_id'],
                'ai_job_id' => $data['ai_job_id'],
                'status' => $data['status'],
                'request_id' => $request->header('X-Request-Id'),
                'payload' => $request->all(),
            ]);
        });

        $task->refresh();

        return $this->ok([
            'task_id' => $task->public_id,
            'status' => $task->status,
        ]);
    }
}
