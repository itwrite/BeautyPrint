<?php

namespace App\Http\Controllers\Internal;

use App\Http\Controllers\Controller;
use App\Models\CustomerPhoto;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\StreamedResponse;

class PhotoReadController extends Controller
{
    public function __invoke(CustomerPhoto $photo): StreamedResponse
    {
        $disk = Storage::disk($photo->storage_disk);
        abort_unless($disk->exists($photo->storage_path), 404);

        return $disk->response($photo->storage_path, $photo->original_filename, [
            'Content-Type' => $photo->mime_type ?? 'application/octet-stream',
        ]);
    }
}
