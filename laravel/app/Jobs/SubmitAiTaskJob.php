<?php

namespace App\Jobs;

use App\Models\AiTask;
use App\Services\AiTaskDispatcher;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;

class SubmitAiTaskJob implements ShouldQueue
{
    use Queueable;

    public function __construct(public readonly int $aiTaskId)
    {
    }

    public function handle(AiTaskDispatcher $dispatcher): void
    {
        $task = AiTask::query()->find($this->aiTaskId);
        if ($task === null) {
            return;
        }

        $dispatcher->submit($task);
    }
}
