<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class AiTask extends Model
{
    public const STATUS_QUEUED = 'queued';
    public const STATUS_SUBMITTING = 'submitting';
    public const STATUS_PROCESSING = 'processing';
    public const STATUS_SUCCEEDED = 'succeeded';
    public const STATUS_FAILED = 'failed';
    public const STATUS_CANCELLED = 'cancelled';

    protected $fillable = [
        'public_id',
        'user_id',
        'design_id',
        'customer_photo_id',
        'type',
        'status',
        'idempotency_key',
        'ai_job_id',
        'template_id',
        'template_version',
        'request_payload',
        'result_payload',
        'error_code',
        'error_message',
        'attempt_count',
        'submitted_at',
        'completed_at',
    ];

    protected function casts(): array
    {
        return [
            'request_payload' => 'array',
            'result_payload' => 'array',
            'submitted_at' => 'datetime',
            'completed_at' => 'datetime',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function design(): BelongsTo
    {
        return $this->belongsTo(Design::class);
    }

    public function photo(): BelongsTo
    {
        return $this->belongsTo(CustomerPhoto::class, 'customer_photo_id');
    }

    public function callbackReceipts(): HasMany
    {
        return $this->hasMany(AiCallbackReceipt::class);
    }

    public function canTransitionTo(string $next): bool
    {
        $allowed = [
            self::STATUS_QUEUED => [self::STATUS_SUBMITTING, self::STATUS_CANCELLED],
            self::STATUS_SUBMITTING => [self::STATUS_PROCESSING, self::STATUS_FAILED, self::STATUS_CANCELLED],
            self::STATUS_PROCESSING => [self::STATUS_SUCCEEDED, self::STATUS_FAILED, self::STATUS_CANCELLED],
            self::STATUS_FAILED => [self::STATUS_QUEUED],
            self::STATUS_SUCCEEDED => [],
            self::STATUS_CANCELLED => [],
        ];

        return in_array($next, $allowed[$this->status] ?? [], true);
    }
}
