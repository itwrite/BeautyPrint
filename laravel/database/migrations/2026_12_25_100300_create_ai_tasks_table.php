<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('ai_tasks', function (Blueprint $table) {
            $table->id();
            $table->uuid('public_id')->unique();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->foreignId('design_id')->constrained()->cascadeOnDelete();
            $table->foreignId('customer_photo_id')->constrained('customer_photos')->cascadeOnDelete();
            $table->string('type')->default('brow_design');
            $table->string('status')->default('queued');
            $table->string('idempotency_key')->nullable();
            $table->string('ai_job_id')->nullable();
            $table->string('template_id')->nullable();
            $table->string('template_version')->nullable();
            $table->json('request_payload')->nullable();
            $table->json('result_payload')->nullable();
            $table->string('error_code')->nullable();
            $table->text('error_message')->nullable();
            $table->unsignedTinyInteger('attempt_count')->default(0);
            $table->timestamp('submitted_at')->nullable();
            $table->timestamp('completed_at')->nullable();
            $table->timestamps();

            $table->unique(['user_id', 'idempotency_key']);
            $table->index(['status', 'created_at']);
        });

        Schema::create('ai_callback_receipts', function (Blueprint $table) {
            $table->id();
            $table->foreignId('ai_task_id')->constrained('ai_tasks')->cascadeOnDelete();
            $table->string('task_public_id');
            $table->string('ai_job_id');
            $table->string('status');
            $table->string('request_id')->nullable();
            $table->json('payload')->nullable();
            $table->timestamps();
            $table->unique(['task_public_id', 'ai_job_id', 'status'], 'ai_callback_idempotent');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('ai_callback_receipts');
        Schema::dropIfExists('ai_tasks');
    }
};
