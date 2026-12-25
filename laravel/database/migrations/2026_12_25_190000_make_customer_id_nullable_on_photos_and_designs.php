<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('customer_photos', function (Blueprint $table) {
            $table->dropForeign(['customer_id']);
        });

        Schema::table('customer_photos', function (Blueprint $table) {
            $table->unsignedBigInteger('customer_id')->nullable()->change();
            $table->foreign('customer_id')
                ->references('id')
                ->on('customers')
                ->nullOnDelete();
        });

        Schema::table('designs', function (Blueprint $table) {
            $table->dropForeign(['customer_id']);
        });

        Schema::table('designs', function (Blueprint $table) {
            $table->unsignedBigInteger('customer_id')->nullable()->change();
            $table->foreign('customer_id')
                ->references('id')
                ->on('customers')
                ->nullOnDelete();
        });
    }

    public function down(): void
    {
        // Keep nullable on rollback to avoid failing on existing null rows.
        Schema::table('designs', function (Blueprint $table) {
            $table->dropForeign(['customer_id']);
        });
        Schema::table('designs', function (Blueprint $table) {
            $table->foreign('customer_id')
                ->references('id')
                ->on('customers')
                ->nullOnDelete();
        });

        Schema::table('customer_photos', function (Blueprint $table) {
            $table->dropForeign(['customer_id']);
        });
        Schema::table('customer_photos', function (Blueprint $table) {
            $table->foreign('customer_id')
                ->references('id')
                ->on('customers')
                ->nullOnDelete();
        });
    }
};
