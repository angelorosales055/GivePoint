<?php

namespace App\Models;

use Carbon\Carbon;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\SoftDeletes;

class Center extends Model
{
    use SoftDeletes;

    public const STATUS_PENDING = 'pending';
    public const STATUS_APPROVED = 'approved';
    public const STATUS_REJECTED = 'rejected';

    protected $fillable = [
        'owner_id',
        'name',
        'organization_name',
        'address',
        'barangay',
        'city',
        'latitude',
        'longitude',
        'contact_number',
        'operating_days',
        'opens_at',
        'closes_at',
        'registration_status',
        'rejection_reason',
        'is_active',
        'proof_file_path',
        'proof_original_name',
        'reviewed_by',
        'reviewed_at',
    ];

    protected function casts(): array
    {
        return [
            'latitude' => 'float',
            'longitude' => 'float',
            'is_active' => 'boolean',
            'reviewed_at' => 'datetime',
        ];
    }

    public function owner(): BelongsTo
    {
        return $this->belongsTo(User::class, 'owner_id');
    }

    public function reviewer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'reviewed_by');
    }

    public function categories(): BelongsToMany
    {
        return $this->belongsToMany(ItemCategory::class, 'center_item_categories');
    }

    public function savedByUsers(): BelongsToMany
    {
        return $this->belongsToMany(User::class, 'saved_centers')
            ->withPivot('created_at');
    }

    public function scopeVisibleToDonors(Builder $query): Builder
    {
        return $query
            ->where('registration_status', self::STATUS_APPROVED)
            ->where('is_active', true);
    }

    public function isVisibleToDonors(): bool
    {
        return $this->registration_status === self::STATUS_APPROVED
            && $this->is_active === true
            && $this->deleted_at === null;
    }

    public function distanceKm(float $lat, float $lng): float
    {
        $earthRadiusKm = 6371.0;
        $dLat = deg2rad($this->latitude - $lat);
        $dLng = deg2rad($this->longitude - $lng);

        $a = sin($dLat / 2) * sin($dLat / 2)
            + cos(deg2rad($lat)) * cos(deg2rad($this->latitude))
            * sin($dLng / 2) * sin($dLng / 2);

        $c = 2 * atan2(sqrt($a), sqrt(1 - $a));

        return round($earthRadiusKm * $c, 2);
    }

    public function isOpenNow(?Carbon $now = null): bool
    {
        if (! $this->is_active || $this->registration_status !== self::STATUS_APPROVED) {
            return false;
        }

        $now = ($now ?? Carbon::now('Asia/Manila'))->copy()->setTimezone('Asia/Manila');
        if (! $this->isOperatingOnDay((int) $now->dayOfWeekIso)) {
            return false;
        }

        $current = $now->format('H:i');

        return $current >= $this->opens_at && $current < $this->closes_at;
    }

    private function isOperatingOnDay(int $isoDay): bool
    {
        $normalized = strtolower(trim($this->operating_days));
        $normalized = str_replace(['–', '—', ' to '], ['-', '-', '-'], $normalized);

        if ($normalized === '' || str_contains($normalized, 'daily') || str_contains($normalized, 'every day')) {
            return true;
        }
        if ($normalized === 'weekdays' || str_contains($normalized, 'mon-fri') || str_contains($normalized, 'monday-friday')) {
            return $isoDay >= 1 && $isoDay <= 5;
        }
        if (str_contains($normalized, 'mon-sat') || str_contains($normalized, 'monday-saturday')) {
            return $isoDay >= 1 && $isoDay <= 6;
        }
        if (str_contains($normalized, 'mon-sun') || str_contains($normalized, 'monday-sunday')) {
            return true;
        }
        if ($normalized === 'weekends' || str_contains($normalized, 'sat-sun') || str_contains($normalized, 'saturday-sunday')) {
            return $isoDay >= 6;
        }

        $dayMap = [
            1 => ['mon', 'monday'],
            2 => ['tue', 'tues', 'tuesday'],
            3 => ['wed', 'wednesday'],
            4 => ['thu', 'thur', 'thurs', 'thursday'],
            5 => ['fri', 'friday'],
            6 => ['sat', 'saturday'],
            7 => ['sun', 'sunday'],
        ];

        foreach ($dayMap[$isoDay] ?? [] as $token) {
            if (preg_match('/\b'.preg_quote($token, '/').'\b/', $normalized) === 1) {
                return true;
            }
        }

        return false;
    }
}
