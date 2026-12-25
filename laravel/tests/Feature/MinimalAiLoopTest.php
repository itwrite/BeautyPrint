<?php

namespace Tests\Feature;

use App\Jobs\SubmitAiTaskJob;
use App\Models\AiTask;
use App\Models\User;
use App\Services\ServiceSignature;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class MinimalAiLoopTest extends TestCase
{
    use RefreshDatabase;

    public function test_upload_create_task_and_accept_signed_callback(): void
    {
        Storage::fake('local');
        Queue::fake();
        Http::fake();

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

        $task = AiTask::query()->where('public_id', $taskResponse['id'])->firstOrFail();
        $task->status = AiTask::STATUS_PROCESSING;
        $task->ai_job_id = 'ai_job_test_1';
        $task->save();

        $payload = [
            'task_id' => $task->public_id,
            'ai_job_id' => 'ai_job_test_1',
            'status' => 'succeeded',
            'result' => [
                'preview_asset_key' => null,
                'left_brow_path' => [['cmd' => 'M', 'x' => 0.2, 'y' => 0.3]],
                'right_brow_path' => [['cmd' => 'M', 'x' => 0.8, 'y' => 0.3]],
                'confidence' => null,
                'model_version' => 'mock-brow-0.1',
                'provider' => 'MockProvider',
                'is_mock' => true,
            ],
            'error' => null,
        ];
        $raw = json_encode($payload, JSON_UNESCAPED_SLASHES);
        $signed = app(ServiceSignature::class)->sign($raw);

        $this->call(
            'POST',
            '/internal/v1/ai-callbacks',
            [],
            [],
            [],
            [
                'CONTENT_TYPE' => 'application/json',
                'HTTP_ACCEPT' => 'application/json',
                'HTTP_X_SERVICE_TIMESTAMP' => $signed['timestamp'],
                'HTTP_X_SERVICE_SIGNATURE' => $signed['signature'],
                'HTTP_X_REQUEST_ID' => 'cb-1',
            ],
            $raw
        )->assertOk();

        $this->withToken($token)
            ->getJson('/api/v1/ai-tasks/'.$task->public_id)
            ->assertOk()
            ->assertJsonPath('data.status', 'succeeded')
            ->assertJsonPath('data.result.is_mock', true);

        $this->call(
            'POST',
            '/internal/v1/ai-callbacks',
            [],
            [],
            [],
            [
                'CONTENT_TYPE' => 'application/json',
                'HTTP_ACCEPT' => 'application/json',
                'HTTP_X_SERVICE_TIMESTAMP' => $signed['timestamp'],
                'HTTP_X_SERVICE_SIGNATURE' => $signed['signature'],
                'HTTP_X_REQUEST_ID' => 'cb-1-retry',
            ],
            $raw
        )->assertOk()->assertJsonPath('data.idempotent', true);
    }

    public function test_callback_rejects_bad_signature(): void
    {
        $payload = json_encode([
            'task_id' => 'x',
            'ai_job_id' => 'y',
            'status' => 'succeeded',
        ]);

        $this->call(
            'POST',
            '/internal/v1/ai-callbacks',
            [],
            [],
            [],
            [
                'CONTENT_TYPE' => 'application/json',
                'HTTP_ACCEPT' => 'application/json',
                'HTTP_X_SERVICE_TIMESTAMP' => (string) time(),
                'HTTP_X_SERVICE_SIGNATURE' => 'deadbeef',
            ],
            $payload
        )->assertForbidden();
    }
}
