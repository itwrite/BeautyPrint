<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Controllers\Api\Concerns\ApiResponses;
use App\Models\Customer;
use App\Models\CustomerPhoto;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\StreamedResponse;

class PhotoController extends Controller
{
    use ApiResponses;

    /**
     * Upload a photo without requiring a customer record.
     * Optional customer_id keeps backward compatibility when a caller still has one.
     */
    public function store(Request $request)
    {
        $data = $request->validate([
            'photo' => ['required', 'file', 'image', 'max:20480'],
            'customer_id' => ['nullable', 'integer'],
        ]);

        $customerId = null;
        if (! empty($data['customer_id'])) {
            $customer = Customer::query()
                ->where('user_id', $request->user()->id)
                ->whereKey($data['customer_id'])
                ->firstOrFail();
            $customerId = $customer->id;
        }

        $file = $data['photo'];
        $folder = $customerId !== null
            ? 'customer-photos/'.$customerId
            : 'user-photos/'.$request->user()->id;
        $path = $file->store($folder, 'local');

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
            'customer_id' => $customerId,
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
            'original_filename' => $photo->original_filename,
        ], 201);
    }

    /**
     * Authenticated download of a photo owned by the current user (for in-app preview).
     */
    public function show(Request $request, CustomerPhoto $photo): StreamedResponse
    {
        abort_unless($photo->user_id === $request->user()->id, 404);

        $disk = Storage::disk($photo->storage_disk);
        abort_unless($disk->exists($photo->storage_path), 404);

        return $disk->response($photo->storage_path, $photo->original_filename, [
            'Content-Type' => $photo->mime_type ?? 'application/octet-stream',
        ]);
    }
}
