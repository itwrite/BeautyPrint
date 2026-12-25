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
        $customers = Customer::query()
            ->where('user_id', $request->user()->id)
            ->orderByDesc('id')
            ->get(['id', 'name', 'phone', 'notes', 'created_at', 'updated_at']);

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

        return $this->ok($customer);
    }
}
