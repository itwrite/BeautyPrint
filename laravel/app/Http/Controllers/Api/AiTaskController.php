<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Api\Concerns\ApiResponses;
use App\Models\AiTask;
use Illuminate\Http\Request;

class AiTaskController extends Controller
{
    use ApiResponses;

    public function show(Request $request, string $id)
    {
        $task = AiTask::query()
            ->where('user_id', $request->user()->id)
            ->where('public_id', $id)
            ->firstOrFail();

        return $this->ok([
            'id' => $task->public_id,
            'design_id' => $task->design_id,
            'type' => $task->type,
            'status' => $task->status,
            'ai_job_id' => $task->ai_job_id,
            'template_id' => $task->template_id,
            'template_version' => $task->template_version,
            'result' => $task->result_payload,
            'error_code' => $task->error_code,
            'error_message' => $task->error_message,
            'created_at' => optional($task->created_at)?->toIso8601String(),
            'completed_at' => optional($task->completed_at)?->toIso8601String(),
        ]);
    }
}
