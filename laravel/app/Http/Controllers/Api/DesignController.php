<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Api\Concerns\ApiResponses;
use App\Jobs\SubmitAiTaskJob;
use App\Models\AiTask;
use App\Models\Customer;
use App\Models\CustomerPhoto;
use App\Models\Design;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

class DesignController extends Controller
{
    use ApiResponses;

    public function index(Request $request)
    {
        $data = $request->validate([
            'customer_id' => ['nullable', 'integer'],
            'limit' => ['nullable', 'integer', 'min:1', 'max:100'],
        ]);

        $limit = $data['limit'] ?? 20;

        $query = Design::query()
            ->where('user_id', $request->user()->id)
            ->with('customer:id,name')
            ->orderByDesc('id');

        if (! empty($data['customer_id'])) {
            $query->where('customer_id', $data['customer_id']);
        }

        $designs = $query->limit($limit)->get()->map(
            fn (Design $design) => $this->designResource($design, includeLatestAi: false)
        );

        return $this->ok($designs);
    }

    public function store(Request $request)
    {
        $data = $request->validate([
            'customer_id' => ['nullable', 'integer'],
            'customer_photo_id' => ['required', 'integer'],
            'title' => ['nullable', 'string', 'max:120'],
        ]);

        $photo = CustomerPhoto::query()
            ->where('user_id', $request->user()->id)
            ->whereKey($data['customer_photo_id'])
            ->firstOrFail();

        $customerId = null;
        if (! empty($data['customer_id'])) {
            $customer = Customer::query()
                ->where('user_id', $request->user()->id)
                ->whereKey($data['customer_id'])
                ->firstOrFail();
            $customerId = $customer->id;

            if ($photo->customer_id !== null && (int) $photo->customer_id !== (int) $customerId) {
                return $this->fail('photo_customer_mismatch', 'Photo does not belong to the given customer.', 422);
            }
        } elseif ($photo->customer_id !== null) {
            $customerId = $photo->customer_id;
        }

        $design = Design::query()->create([
            'user_id' => $request->user()->id,
            'customer_id' => $customerId,
            'customer_photo_id' => $photo->id,
            'title' => $data['title'] ?? '未命名方案',
            'status' => 'draft',
            'current_revision' => 1,
            'design_document' => [
                'schema_version' => '1.0',
                'design_id' => null,
                'customer_id' => $customerId !== null ? (string) $customerId : null,
                'source_image' => [
                    'asset_id' => (string) $photo->id,
                    'width_px' => $photo->width_px,
                    'height_px' => $photo->height_px,
                    'orientation' => 'portrait',
                ],
                'brows' => [
                    'left' => ['path' => [], 'control_points' => [], 'parameters' => new \stdClass()],
                    'right' => ['path' => [], 'control_points' => [], 'parameters' => new \stdClass()],
                ],
                'revision' => 1,
            ],
        ]);

        $doc = $design->design_document;
        $doc['design_id'] = (string) $design->id;
        $design->design_document = $doc;
        $design->save();

        $design->load('customer:id,name');

        return $this->ok($this->designResource($design, includeLatestAi: false), 201);
    }

    public function show(Request $request, Design $design)
    {
        abort_unless($design->user_id === $request->user()->id, 404);

        $design->load('customer:id,name');

        return $this->ok($this->designResource($design, includeLatestAi: true));
    }

    public function aiGenerate(Request $request, Design $design)
    {
        abort_unless($design->user_id === $request->user()->id, 404);

        $data = $request->validate([
            'template_id' => ['nullable', 'string', 'max:80'],
            'template_version' => ['nullable', 'string', 'max:40'],
            'idempotency_key' => ['nullable', 'string', 'max:120'],
        ]);

        if (empty($design->customer_photo_id)) {
            return $this->fail('photo_required', 'Design has no source photo.', 422);
        }

        if (! empty($data['idempotency_key'])) {
            $existing = AiTask::query()
                ->where('user_id', $request->user()->id)
                ->where('idempotency_key', $data['idempotency_key'])
                ->first();
            if ($existing !== null) {
                return $this->ok($this->taskResource($existing));
            }
        }

        $task = AiTask::query()->create([
            'public_id' => (string) Str::uuid(),
            'user_id' => $request->user()->id,
            'design_id' => $design->id,
            'customer_photo_id' => $design->customer_photo_id,
            'type' => 'brow_design',
            'status' => AiTask::STATUS_QUEUED,
            'idempotency_key' => $data['idempotency_key'] ?? null,
            'template_id' => $data['template_id'] ?? 'natural_brow',
            'template_version' => $data['template_version'] ?? '1.0',
        ]);

        SubmitAiTaskJob::dispatch($task->id);

        return $this->ok($this->taskResource($task), 202);
    }

    private function designResource(Design $design, bool $includeLatestAi = false): array
    {
        $payload = [
            'id' => $design->id,
            'customer_id' => $design->customer_id,
            'customer_photo_id' => $design->customer_photo_id,
            'customer_name' => $design->customer?->name,
            'title' => $design->title,
            'status' => $design->status,
            'current_revision' => $design->current_revision,
            'created_at' => optional($design->created_at)?->toIso8601String(),
            'updated_at' => optional($design->updated_at)?->toIso8601String(),
        ];

        if ($includeLatestAi) {
            $latest = AiTask::query()
                ->where('design_id', $design->id)
                ->where('status', AiTask::STATUS_SUCCEEDED)
                ->orderByDesc('id')
                ->first();
            $payload['latest_ai_result'] = $latest?->result_payload;
        }

        return $payload;
    }

    private function taskResource(AiTask $task): array
    {
        return [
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
        ];
    }
}
