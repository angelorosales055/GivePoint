<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('centers', function (Blueprint $table) {
            $table->id();
            $table->foreignId('owner_id')->constrained('users')->cascadeOnDelete();
            $table->string('name');
            $table->string('organization_name');
            $table->string('address');
            $table->string('barangay');
            $table->string('city');
            $table->decimal('latitude', 10, 7);
            $table->decimal('longitude', 10, 7);
            $table->string('contact_number', 40);
            $table->string('operating_days', 100);
            $table->string('opens_at', 5);
            $table->string('closes_at', 5);
            $table->enum('registration_status', ['pending', 'approved', 'rejected'])->default('pending');
            $table->text('rejection_reason')->nullable();
            $table->boolean('is_active')->default(true);
            $table->string('proof_file_path')->nullable();
            $table->string('proof_original_name')->nullable();
            $table->foreignId('reviewed_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('reviewed_at')->nullable();
            $table->softDeletes();
            $table->timestamps();

            $table->index(['latitude', 'longitude']);
            $table->index(['registration_status', 'is_active']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('centers');
    }
};
