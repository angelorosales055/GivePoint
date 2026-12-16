<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('center_item_categories', function (Blueprint $table) {
            $table->foreignId('center_id')->constrained('centers')->cascadeOnDelete();
            $table->foreignId('item_category_id')->constrained('item_categories')->cascadeOnDelete();
            $table->primary(['center_id', 'item_category_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('center_item_categories');
    }
};
