<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Api\Concerns\ApiResponses;
use App\Models\Customer;
use Illuminate\Http\Request;

class CustomerController extends Controller
{
    use ApiResponses;

    public function index(Request $request)
    {
        $data = $request->validate([
            'q' => ['nullable', 'string', 'max:120'],
        ]);

        $query = Customer::query()
            ->where('user_id', $request->user()->id)
            ->orderByDesc('id');

        if (! empty($data['q'])) {
            $term = trim($data['q']);
            $query->where(function ($builder) use ($term) {
                $builder->where('name', 'like', '%'.$term.'%')
                    ->orWhere('phone', 'like', '%'.$term.'%');
            });
        }

        $customers = $query->get(['id', 'name', 'phone', 'notes', 'created_at', 'updated_at']);

        return $this->ok($customers);
    }

    public function store(Request $request)
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:120'],
            'phone' => ['nullable', 'string', 'max:40'],
            'notes' => ['nullable', 'string', 'max:2000'],
        ]);

        $customer = Customer::query()->create([
            'user_id' => $request->user()->id,
            ...$data,
        ]);

        return $this->ok($customer, 201);
    }

    public function show(Request $request, Customer $customer)
    {
        abort_unless($customer->user_id === $request->user()->id, 404);

        $customer->load([
            'photos' => fn ($q) => $q->orderByDesc('id'),
            'designs' => fn ($q) => $q->orderByDesc('id'),
        ]);

        return $this->ok([
            'id' => $customer->id,
            'name' => $customer->name,
            'phone' => $customer->phone,
            'notes' => $customer->notes,
            'created_at' => optional($customer->created_at)?->toIso8601String(),
            'updated_at' => optional($customer->updated_at)?->toIso8601String(),
            'photos' => $customer->photos->map(fn ($photo) => [
                'id' => $photo->id,
                'customer_id' => $photo->customer_id,
                'mime_type' => $photo->mime_type,
                'width_px' => $photo->width_px,
                'height_px' => $photo->height_px,
                'byte_size' => $photo->byte_size,
                'original_filename' => $photo->original_filename,
                'created_at' => optional($photo->created_at)?->toIso8601String(),
            ])->values(),
            'designs' => $customer->designs->map(fn ($design) => [
                'id' => $design->id,
                'customer_id' => $design->customer_id,
                'customer_photo_id' => $design->customer_photo_id,
                'title' => $design->title,
                'status' => $design->status,
                'current_revision' => $design->current_revision,
                'created_at' => optional($design->created_at)?->toIso8601String(),
                'updated_at' => optional($design->updated_at)?->toIso8601String(),
            ])->values(),
        ]);
    }

    public function update(Request $request, Customer $customer)
    {
        abort_unless($customer->user_id === $request->user()->id, 404);

        $data = $request->validate([
            'name' => ['sometimes', 'required', 'string', 'max:120'],
            'phone' => ['nullable', 'string', 'max:40'],
            'notes' => ['nullable', 'string', 'max:2000'],
        ]);

        $customer->fill($data);
        $customer->save();

        return $this->ok($customer->fresh());
    }
}
