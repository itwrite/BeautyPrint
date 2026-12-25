<?php

namespace Tests\Feature;

use App\Ai\Agents\BrowDesignAgent;
use App\Jobs\SubmitAiTaskJob;
use App\Models\AiTask;
use App\Models\User;
use App\Services\AiTaskDispatcher;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Facades\Storage;
use Laravel\Ai\Events\AgentPrompted;
use Tests\TestCase;

class MinimalAiLoopTest extends TestCase
{
    use RefreshDatabase;

    public function test_upload_create_task_and_process_zhipu_result(): void
    {
        Storage::fake('local');
        Queue::fake();

        config([
            'beautyprint.zhipu_api_key' => 'test-zhipu-key',
            'beautyprint.zhipu_base_url' => 'https://open.bigmodel.cn/api/coding/paas/v4',
            'beautyprint.zhipu_model' => 'glm-5.3-flash',
        ]);

        $modelJson = json_encode([
            'left_brow_path' => [
                ['cmd' => 'M', 'x' => 0.22, 'y' => 0.34],
                ['cmd' => 'C', 'x1' => 0.25, 'y1' => 0.30, 'x2' => 0.30, 'y2' => 0.28, 'x' => 0.36, 'y' => 0.30],
                ['cmd' => 'C', 'x1' => 0.33, 'y1' => 0.33, 'x2' => 0.28, 'y2' => 0.36, 'x' => 0.22, 'y' => 0.34],
            ],
            'right_brow_path' => [
                ['cmd' => 'M', 'x' => 0.62, 'y' => 0.34],
                ['cmd' => 'C', 'x1' => 0.68, 'y1' => 0.30, 'x2' => 0.74, 'y2' => 0.28, 'x' => 0.78, 'y' => 0.30],
                ['cmd' => 'C', 'x1' => 0.74, 'y1' => 0.33, 'x2' => 0.68, 'y2' => 0.36, 'x' => 0.62, 'y' => 0.34],
            ],
            'confidence' => null,
        ], JSON_UNESCAPED_SLASHES);

        Event::fake([AgentPrompted::class]);

        Http::fake([
            'open.bigmodel.cn/*' => Http::response([
                'choices' => [
                    [
                        'message' => [
                            'content' => $modelJson,
                        ],
                    ],
                ],
            ], 200),
        ]);

        $user = User::factory()->create([
            'email' => 'artist@example.com',
            'password' => 'password',
        ]);

        $login = $this->postJson('/api/v1/auth/login', [
            'email' => 'artist@example.com',
            'password' => 'password',
            'device_name' => 'phpunit',
        ])->assertOk();

        $token = $login->json('data.token');

        $customer = $this->withToken($token)->postJson('/api/v1/customers', [
            'name' => 'Client A',
        ])->assertCreated()->json('data');

        $photo = $this->withToken($token)->post('/api/v1/customers/'.$customer['id'].'/photos', [
            'photo' => UploadedFile::fake()->image('face.jpg', 640, 480),
        ], ['Accept' => 'application/json'])->assertCreated()->json('data');

        $design = $this->withToken($token)->postJson('/api/v1/designs', [
            'customer_id' => $customer['id'],
            'customer_photo_id' => $photo['id'],
            'title' => 'Brow draft',
        ])->assertCreated()->json('data');

        $taskResponse = $this->withToken($token)->postJson('/api/v1/designs/'.$design['id'].'/ai-generate', [
            'template_id' => 'natural_brow',
            'idempotency_key' => 'test-key-1',
        ])->assertStatus(202)->json('data');

        $this->assertSame('queued', $taskResponse['status']);
        Queue::assertPushed(SubmitAiTaskJob::class);

        // Run the job synchronously against the faked Zhipu HTTP.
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

        // The request must be issued by the Laravel AI SDK brow design agent.
        Event::assertDispatched(AgentPrompted::class, function (AgentPrompted $event) {
            return $event->prompt->agent instanceof BrowDesignAgent
                && $event->prompt->provider->name() === 'zhipu'
                && $event->prompt->model === 'glm-5.3-flash'
                && count($event->prompt->attachments) === 1;
        });

        Http::assertSent(function ($request) {
            $data = $request->data();

            return $request->url() === 'https://open.bigmodel.cn/api/coding/paas/v4/chat/completions'
                && ($data['model'] ?? null) === 'glm-5.3-flash'
                && ($data['thinking']['type'] ?? null) === 'enabled'
                && collect($data['messages'] ?? [])->contains(function ($message) {
                    return is_array($message['content'] ?? null)
                        && collect($message['content'])->contains(function ($part) {
                            return ($part['type'] ?? null) === 'image_url'
                                && str_starts_with((string) data_get($part, 'image_url.url'), 'data:image/');
                        });
                });
        });
    }

    public function test_invalid_model_paths_mark_task_failed(): void
    {
        Storage::fake('local');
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
                            'content' => '{"left_brow_path":[],"right_brow_path":[]}',
                        ],
                    ],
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

        $customer = $this->withToken($token)->postJson('/api/v1/customers', [
            'name' => 'Client B',
        ])->assertCreated()->json('data');

        $photo = $this->withToken($token)->post('/api/v1/customers/'.$customer['id'].'/photos', [
            'photo' => UploadedFile::fake()->image('face.jpg', 640, 480),
        ], ['Accept' => 'application/json'])->assertCreated()->json('data');

        $design = $this->withToken($token)->postJson('/api/v1/designs', [
            'customer_id' => $customer['id'],
            'customer_photo_id' => $photo['id'],
            'title' => 'Brow draft 2',
        ])->assertCreated()->json('data');

        $taskResponse = $this->withToken($token)->postJson('/api/v1/designs/'.$design['id'].'/ai-generate', [
            'template_id' => 'natural_brow',
            'idempotency_key' => 'test-key-2',
        ])->assertStatus(202)->json('data');

        $task = AiTask::query()->where('public_id', $taskResponse['id'])->firstOrFail();
        (new SubmitAiTaskJob($task->id))->handle(app(AiTaskDispatcher::class));

        $this->withToken($token)
            ->getJson('/api/v1/ai-tasks/'.$task->public_id)
            ->assertOk()
            ->assertJsonPath('data.status', 'failed')
            ->assertJsonPath('data.error_code', 'invalid_brow_path');
    }

    public function test_missing_zhipu_key_marks_task_failed(): void
    {
        Storage::fake('local');
        Queue::fake();
        Http::fake();

        config(['beautyprint.zhipu_api_key' => '']);

        $user = User::factory()->create([
            'email' => 'artist3@example.com',
            'password' => 'password',
        ]);

        $token = $this->postJson('/api/v1/auth/login', [
            'email' => 'artist3@example.com',
            'password' => 'password',
            'device_name' => 'phpunit',
        ])->assertOk()->json('data.token');

        $customer = $this->withToken($token)->postJson('/api/v1/customers', [
            'name' => 'Client C',
        ])->assertCreated()->json('data');

        $photo = $this->withToken($token)->post('/api/v1/customers/'.$customer['id'].'/photos', [
            'photo' => UploadedFile::fake()->image('face.jpg', 320, 240),
        ], ['Accept' => 'application/json'])->assertCreated()->json('data');

        $design = $this->withToken($token)->postJson('/api/v1/designs', [
            'customer_id' => $customer['id'],
            'customer_photo_id' => $photo['id'],
        ])->assertCreated()->json('data');

        $taskResponse = $this->withToken($token)->postJson('/api/v1/designs/'.$design['id'].'/ai-generate', [
            'template_id' => 'natural_brow',
        ])->assertStatus(202)->json('data');

        $task = AiTask::query()->where('public_id', $taskResponse['id'])->firstOrFail();
        (new SubmitAiTaskJob($task->id))->handle(app(AiTaskDispatcher::class));

        $task->refresh();
        $this->assertSame('failed', $task->status);
        $this->assertSame('zhipu_not_configured', $task->error_code);
        Http::assertNothingSent();
    }

    public function test_model_declaring_photo_unusable_marks_task_failed(): void
    {
        Storage::fake('local');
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
