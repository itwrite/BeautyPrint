<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class GuestDesignFlowTest extends TestCase
{
    use RefreshDatabase;

    public function test_upload_photo_and_create_design_without_customer(): void
    {
        Storage::fake('local');
        Queue::fake();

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

        $this->assertNull($photo['customer_id']);
        $this->assertNotEmpty($photo['id']);

        $design = $this->withToken($token)->postJson('/api/v1/designs', [
            'customer_photo_id' => $photo['id'],
            'title' => '快速方案',
        ])->assertCreated()->json('data');

        $this->assertNull($design['customer_id']);
        $this->assertSame($photo['id'], $design['customer_photo_id']);
        $this->assertSame('快速方案', $design['title']);

        $this->withToken($token)
            ->get('/api/v1/photos/'.$photo['id'])
            ->assertOk();

        $shown = $this->withToken($token)
            ->getJson('/api/v1/designs/'.$design['id'])
            ->assertOk()
            ->json('data');

        $this->assertArrayHasKey('latest_ai_result', $shown);
        $this->assertNull($shown['latest_ai_result']);
    }
}
