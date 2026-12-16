<?php

namespace Database\Seeders;

use App\Models\ItemCategory;
use Illuminate\Database\Seeder;

class ItemCategorySeeder extends Seeder
{
    public function run(): void
    {
        $categories = [
            'Clothes',
            'Food',
            'Books',
            'School supplies',
            'Household items',
            'Other',
        ];

        foreach ($categories as $name) {
            ItemCategory::firstOrCreate(['name' => $name]);
        }
    }
}
