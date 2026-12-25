<?php

namespace Tests\Feature;

use App\Ai\Agents\BrowDesignAgent;
use App\Ai\Agents\BrowEyeLocateAgent;
use App\Ai\Agents\BrowFaceLocateAgent;
use App\Jobs\SubmitAiTaskJob;
use App\Models\AiTask;
use App\Models\User;
use App\Services\AiTaskDispatcher;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Queue;
use Laravel\Ai\Events\AgentPrompted;
use Tests\TestCase;

class MinimalAiLoopTest extends TestCase
{
    use RefreshDatabase;

    public function test_upload_create_task_and_process_zhipu_result(): void
    {
        Queue::fake();
        Event::fake([AgentPrompted::class]);

        config([
            'beautyprint.zhipu_api_key' => 'test-zhipu-key',
            'beautyprint.zhipu_base_url' => 'https://open.bigmodel.cn/api/coding/paas/v4',
            'beautyprint.zhipu_model' => 'glm-5.3-flash',
        ]);

        $eyesJson = <<<'JSON'
{"viewer_left_eye":{"iris":[0.3,0.42],"inner_canthus":[0.34,0.43],"outer_canthus":[0.24,0.41]},"viewer_right_eye":{"iris":[0.7,0.42],"inner_canthus":[0.66,0.43],"outer_canthus":[0.76,0.41]},"confidence":null}
JSON;
        $leftContour = <<<'JSON'
{"brow_path":[{"cmd":"M","x":0.1,"y":0.4},{"cmd":"C","x1":0.3,"y1":0.3,"x2":0.6,"y2":0.3,"x":0.9,"y":0.42},{"cmd":"C","x1":0.6,"y1":0.55,"x2":0.3,"y2":0.55,"x":0.1,"y":0.4}],"confidence":0.9}
JSON;
        $rightContour = <<<'JSON'
{"brow_path":[{"cmd":"M","x":0.12,"y":0.38},{"cmd":"C","x1":0.35,"y1":0.28,"x2":0.65,"y2":0.28,"x":0.92,"y":0.4},{"cmd":"C","x1":0.65,"y1":0.52,"x2":0.35,"y2":0.52,"x":0.12,"y":0.38}],"confidence":0.88}
JSON;

        $faceJson = '{"face_bbox":[0.2,0.15,0.8,0.75],"confidence":null}';

        Http::fake([
            'open.bigmodel.cn/*' => Http::sequence()
                ->push([
                    'choices' => [
                        ['message' => ['content' => $faceJson]],
                    ],
                ], 200)
                ->push([
                    'choices' => [
                        ['message' => ['content' => $eyesJson]],
                    ],
                ], 200)
                ->push([
                    'choices' => [
                        ['message' => ['content' => $leftContour]],
                    ],
                ], 200)
                ->push([
                    'choices' => [
                        ['message' => ['content' => $rightContour]],
                    ],
                ], 200),
        ]);

        $user = User::factory()->create([
            'email' => 'artist@example.com',
            'password' => 'password',
        ]);

        $token = $this->postJson('/api/v1/auth/login', [
            'email' => 'artist@example.com',
            'password' => 'password',
            'device_name' => 'phpunit',
        ])->assertOk()->json('data.token');

        $photo = $this->withToken($token)->post('/api/v1/photos', [
            'photo' => UploadedFile::fake()->image('face.jpg', 640, 480),
        ], ['Accept' => 'application/json'])->assertCreated()->json('data');

        $design = $this->withToken($token)->postJson('/api/v1/designs', [
            'customer_photo_id' => $photo['id'] ?? null,
            'title' => 'Brow draft',
        ])->assertCreated()->json('data');

        $taskResponse = $this->withToken($token)->postJson('/api/v1/designs/'.$design['id'].'/ai-generate', [
            'template_id' => 'natural_brow',
            'idempotency_key' => 'test-key-1',
        ])->assertStatus(202)->json('data');

        $this->assertSame('queued', $taskResponse['status']);
        Queue::assertPushed(SubmitAiTaskJob::class);

        $task = AiTask::query()->where('public_id', $taskResponse['id'])->firstOrFail();
        (new SubmitAiTaskJob($task->id))->handle(app(AiTaskDispatcher::class));

        $this->withToken($token)
            ->getJson('/api/v1/ai-tasks/'.$task->public_id)
            ->assertOk()
            ->assertJsonPath('data.status', 'succeeded')
            ->assertJsonPath('data.result.is_mock', false)
            ->assertJsonPath('data.result.provider', 'ZhipuGLM')
            ->assertJsonPath('data.result.model_version', 'glm-5.3-flash');

        $task->refresh();
        $this->assertIsArray($task->result_payload['left_brow_path'] ?? null);
        $this->assertSame('M', $task->result_payload['left_brow_path'][0]['cmd']);
        $this->assertLessThan(
            $task->result_payload['right_brow_path'][0]['x'],
            $task->result_payload['left_brow_path'][0]['x']
        );

        Event::assertDispatched(AgentPrompted::class, function (AgentPrompted $event) {
            return $event->prompt->agent instanceof BrowFaceLocateAgent
                && $event->prompt->provider->name() === 'zhipu'
                && $event->prompt->model === 'glm-5.3-flash'
                && count($event->prompt->attachments) === 1;
        });

        Event::assertDispatched(AgentPrompted::class, function (AgentPrompted $event) {
            return $event->prompt->agent instanceof BrowEyeLocateAgent
                && $event->prompt->provider->name() === 'zhipu'
                && $event->prompt->model === 'glm-5.3-flash'
                && count($event->prompt->attachments) === 1;
        });

        Event::assertDispatched(AgentPrompted::class, function (AgentPrompted $event) {
            return $event->prompt->agent instanceof BrowDesignAgent
                && $event->prompt->provider->name() === 'zhipu'
                && $event->prompt->model === 'glm-5.3-flash'
                && count($event->prompt->attachments) === 1;
        });

        Http::assertSentCount(4);
        Http::assertSent(function ($request) {
            $data = $request->data();

            return $request->url() === 'https://open.bigmodel.cn/api/coding/paas/v4/chat/completions'
                && ($data['model'] ?? null) === 'glm-5.3-flash'
                && ($data['thinking']['type'] ?? null) === 'enabled';
        });
    }

    public function test_invalid_model_paths_mark_task_failed(): void
    {
        Queue::fake();

        config([
            'beautyprint.zhipu_api_key' => 'test-zhipu-key',
            'beautyprint.zhipu_base_url' => 'https://open.bigmodel.cn/api/coding/paas/v4',
            'beautyprint.zhipu_model' => 'glm-5.3-flash',
        ]);

        $eyesJson = <<<'JSON'
{"viewer_left_eye":{"iris":[0.3,0.42],"inner_canthus":[0.34,0.43],"outer_canthus":[0.24,0.41]},"viewer_right_eye":{"iris":[0.7,0.42],"inner_canthus":[0.66,0.43],"outer_canthus":[0.76,0.41]},"confidence":null}
JSON;
        $badContour = <<<'JSON'
{"brow_path":[{"cmd":"M","x":0.5,"y":0.5}],"confidence":null}
JSON;

        $faceJson = '{"face_bbox":[0.2,0.15,0.8,0.75],"confidence":null}';

        Http::fake([
            'open.bigmodel.cn/*' => Http::sequence()
                ->push([
                    'choices' => [
                        ['message' => ['content' => $faceJson]],
                    ],
                ], 200)
                ->push([
                    'choices' => [
                        ['message' => ['content' => $eyesJson]],
                    ],
                ], 200)
                ->push([
                    'choices' => [
                        ['message' => ['content' => $badContour]],
                    ],
                ], 200),
        ]);

        $user = User::factory()->create([
            'email' => 'artist2@example.com',
            'password' => 'password',
        ]);

        $token = $this->postJson('/api/v1/auth/login', [
            'email' => 'artist2@example.com',
            'password' => 'password',
            'device_name' => 'phpunit',
        ])->assertOk()->json('data.token');

        $photo = $this->withToken($token)->post('/api/v1/photos', [
            'photo' => UploadedFile::fake()->image('face.jpg', 640, 480),
        ], ['Accept' => 'application/json'])->json('data');

        $design = $this->withToken($token)->postJson('/api/v1/designs', [
            'customer_photo_id' => $photo['id'] ?? null,
            'title' => 'Brow draft 2',
        ])->json('data');

        $taskResponse = $this->withToken($token)->postJson('/api/v1/designs/'.$design['id'].'/ai-generate', [
            'template_id' => 'natural_brow',
            'idempotency_key' => 'test-key-2',
        ])->assertStatus(202)->json('data');

        $task = AiTask::query()->where('public_id', $taskResponse['id'])->firstOrFail();
        (new SubmitAiTaskJob($task->id))->handle(app(AiTaskDispatcher::class));

        $task->refresh();
        $this->assertSame('failed', $task->status);
        $this->assertSame('invalid_brow_path', $task->error_code);
        $this->assertNull($task->result_payload);
    }

    public function test_missing_zhipu_key_marks_task_failed(): void
    {
        Queue::fake();

        config([
            'beautyprint.zhipu_api_key' => '',
            'beautyprint.zhipu_base_url' => 'https://open.bigmodel.cn/api/coding/paas/v4',
            'beautyprint.zhipu_model' => 'glm-5.3-flash',
        ]);

        $user = User::factory()->create([
            'email' => 'artist-nokey@example.com',
            'password' => 'password',
        ]);

        $token = $this->postJson('/api/v1/auth/login', [
            'email' => 'artist-nokey@example.com',
            'password' => 'password',
            'device_name' => 'phpunit',
        ])->assertOk()->json('data.token');

        $photo = $this->withToken($token)->post('/api/v1/photos', [
            'photo' => UploadedFile::fake()->image('face.jpg', 640, 480),
        ], ['Accept' => 'application/json'])->json('data');

        $design = $this->withToken($token)->postJson('/api/v1/designs', [
            'customer_photo_id' => $photo['id'] ?? null,
            'title' => 'Brow draft nokey',
        ])->json('data');

        $taskResponse = $this->withToken($token)->postJson('/api/v1/designs/'.$design['id'].'/ai-generate', [
            'template_id' => 'natural_brow',
            'idempotency_key' => 'test-key-nokey',
        ])->assertStatus(202)->json('data');

        $task = AiTask::query()->where('public_id', $taskResponse['id'])->firstOrFail();
        (new SubmitAiTaskJob($task->id))->handle(app(AiTaskDispatcher::class));

        $task->refresh();
        $this->assertSame('failed', $task->status);
        $this->assertSame('zhipu_not_configured', $task->error_code);
        $this->assertNull($task->result_payload);
    }

    public function test_model_declaring_photo_unusable_marks_task_failed(): void
    {
        Queue::fake();

        config([
            'beautyprint.zhipu_api_key' => 'test-zhipu-key',
            'beautyprint.zhipu_base_url' => 'https://open.bigmodel.cn/api/coding/paas/v4',
            'beautyprint.zhipu_model' => 'glm-5.3-flash',
        ]);

        Http::fake([
            'open.bigmodel.cn/*' => Http::response([
                'choices' => [
                    [
                        'message' => [
                            'content' => '{"usable":false,"reason":"侧脸","confidence":null}',
                        ],
                    ],
                ],
            ], 200),
        ]);

        $user = User::factory()->create([
            'email' => 'artist3@example.com',
            'password' => 'password',
        ]);

        $token = $this->postJson('/api/v1/auth/login', [
            'email' => 'artist3@example.com',
            'password' => 'password',
            'device_name' => 'phpunit',
        ])->assertOk()->json('data.token');

        $photo = $this->withToken($token)->post('/api/v1/photos', [
            'photo' => UploadedFile::fake()->image('face.jpg', 640, 480),
        ], ['Accept' => 'application/json'])->json('data');

        $design = $this->withToken($token)->postJson('/api/v1/designs', [
            'customer_photo_id' => $photo['id'] ?? null,
            'title' => 'Brow draft 3',
        ])->json('data');

        $taskResponse = $this->withToken($token)->postJson('/api/v1/designs/'.$design['id'].'/ai-generate', [
            'template_id' => 'natural_brow',
            'idempotency_key' => 'test-key-3',
        ])->assertStatus(202)->json('data');

        $task = AiTask::query()->where('public_id', $taskResponse['id'])->firstOrFail();
        (new SubmitAiTaskJob($task->id))->handle(app(AiTaskDispatcher::class));

        $task->refresh();
        $this->assertSame('failed', $task->status);
        $this->assertSame('photo_not_usable', $task->error_code);
        $this->assertNull($task->result_payload);
    }
}
