<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Api\Concerns\ApiResponses;
use App\Models\Customer;
use App\Models\CustomerPhoto;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;

class CustomerPhotoController extends Controller
{
    use ApiResponses;

    public function store(Request $request, Customer $customer)
    {
        abort_unless($customer->user_id === $request->user()->id, 404);

        $data = $request->validate([
            'photo' => ['required', 'file', 'image', 'max:20480'],
        ]);

        $file = $data['photo'];
        $path = $file->store('customer-photos/'.$customer->id, 'local');

        $width = null;
        $height = null;
        $full = Storage::disk('local')->path($path);
        if (is_file($full)) {
            $size = @getimagesize($full);
            if (is_array($size)) {
                $width = $size[0] ?? null;
                $height = $size[1] ?? null;
            }
        }

        $photo = CustomerPhoto::query()->create([
            'user_id' => $request->user()->id,
            'customer_id' => $customer->id,
            'storage_disk' => 'local',
            'storage_path' => $path,
            'original_filename' => $file->getClientOriginalName(),
            'mime_type' => $file->getMimeType(),
            'width_px' => $width,
            'height_px' => $height,
            'byte_size' => $file->getSize(),
        ]);

        return $this->ok([
            'id' => $photo->id,
            'customer_id' => $photo->customer_id,
            'mime_type' => $photo->mime_type,
            'width_px' => $photo->width_px,
            'height_px' => $photo->height_px,
            'byte_size' => $photo->byte_size,
        ], 201);
    }
}
