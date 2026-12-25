<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Design extends Model
{
    protected $fillable = [
        'user_id',
        'customer_id',
        'customer_photo_id',
        'title',
        'status',
        'current_revision',
        'design_document',
    ];

    protected function casts(): array
    {
        return [
            'design_document' => 'array',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function customer(): BelongsTo
    {
        return $this->belongsTo(Customer::class);
    }

    public function photo(): BelongsTo
    {
        return $this->belongsTo(CustomerPhoto::class, 'customer_photo_id');
    }

    public function aiTasks(): HasMany
    {
        return $this->hasMany(AiTask::class);
    }
}
