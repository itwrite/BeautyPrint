<?php

namespace Tests\Feature;

use App\Models\Customer;
use App\Models\Design;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class CustomerApiTest extends TestCase
{
    use RefreshDatabase;

    private function tokenFor(User $user): string
    {
        $login = $this->postJson('/api/v1/auth/login', [
            'email' => $user->email,
            'password' => 'password',
            'device_name' => 'phpunit',
        ])->assertOk();

        return $login->json('data.token');
    }

    public function test_list_search_update_and_show_with_relations(): void
    {
        Storage::fake('local');

        $user = User::factory()->create([
            'email' => 'artist@example.com',
            'password' => 'password',
        ]);
        $other = User::factory()->create([
            'email' => 'other@example.com',
            'password' => 'password',
        ]);

        $token = $this->tokenFor($user);

        $created = $this->withToken($token)->postJson('/api/v1/customers', [
            'name' => 'Alice Chen',
            'phone' => '13800001111',
            'notes' => 'prefers soft brow',
        ])->assertCreated()->json('data');

        $this->withToken($token)->postJson('/api/v1/customers', [
            'name' => 'Bob Lin',
            'phone' => '13900002222',
        ])->assertCreated();

        Customer::query()->create([
            'user_id' => $other->id,
            'name' => 'Alice Hidden',
            'phone' => '13800001111',
        ]);

        $this->withToken($token)
            ->getJson('/api/v1/customers?q=Alice')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Alice Chen');

        $this->withToken($token)
            ->patchJson('/api/v1/customers/'.$created['id'], [
                'phone' => '13800009999',
                'notes' => 'updated notes',
            ])
            ->assertOk()
            ->assertJsonPath('data.phone', '13800009999')
            ->assertJsonPath('data.notes', 'updated notes');

        $photo = $this->withToken($token)->post('/api/v1/customers/'.$created['id'].'/photos', [
            'photo' => UploadedFile::fake()->image('face.jpg', 320, 240),
        ], ['Accept' => 'application/json'])->assertCreated()->json('data');

        $design = $this->withToken($token)->postJson('/api/v1/designs', [
            'customer_id' => $created['id'],
            'customer_photo_id' => $photo['id'],
            'title' => 'Soft brow',
        ])->assertCreated()->json('data');

        $detail = $this->withToken($token)
            ->getJson('/api/v1/customers/'.$created['id'])
            ->assertOk()
            ->json('data');

        $this->assertSame('Alice Chen', $detail['name']);
        $this->assertCount(1, $detail['photos']);
        $this->assertCount(1, $detail['designs']);
        $this->assertSame($design['id'], $detail['designs'][0]['id']);

        $this->withToken($token)
            ->getJson('/api/v1/designs?limit=10')
            ->assertOk()
            ->assertJsonPath('data.0.id', $design['id'])
            ->assertJsonPath('data.0.customer_name', 'Alice Chen');
    }
}
