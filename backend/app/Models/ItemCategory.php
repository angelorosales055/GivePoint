<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;

class ItemCategory extends Model
{
    protected $fillable = ['name'];

    public function centers(): BelongsToMany
    {
        return $this->belongsToMany(Center::class, 'center_item_categories');
    }
}
