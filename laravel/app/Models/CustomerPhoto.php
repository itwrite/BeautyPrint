<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class CustomerPhoto extends Model
{
    protected $fillable = [
        'user_id',
        'customer_id',
        'storage_disk',
        'storage_path',
        'original_filename',
        'mime_type',
        'width_px',
        'height_px',
        'byte_size',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function customer(): BelongsTo
    {
        return $this->belongsTo(Customer::class);
    }
}
