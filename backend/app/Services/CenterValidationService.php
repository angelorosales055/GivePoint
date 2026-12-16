<?php

namespace App\Services;

use App\Models\Center;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\ValidationException;

class CenterValidationService
{
    public const PH_PHONE_REGEX = '/^(?:\+63|0)(?:9\d{9}|2\d{7,8}|[3-8]\d{7,8})$/';

    /**
     * Validates center details, hours, PH phone format, duplicate listing, and proof file.
     *
     * @return array<string, mixed>
     *
     * @throws ValidationException
     */
    public function validate(
        Request $request,
        bool $requireProof = true,
        ?int $ignoreCenterId = null
    ): array {
        $proofRule = $requireProof
            ? ['required', 'file', 'mimes:pdf,jpg,jpeg,png', 'max:5120']
            : ['nullable', 'file', 'mimes:pdf,jpg,jpeg,png', 'max:5120'];

        $validator = Validator::make(
            $request->all(),
            [
                'name' => ['required', 'string', 'max:255'],
                'organization_name' => ['required', 'string', 'max:255'],
                'address' => ['required', 'string', 'max:255'],
                'barangay' => ['required', 'string', 'max:120'],
                'city' => ['required', 'string', 'max:120'],
                'latitude' => ['required', 'numeric', 'between:-90,90'],
                'longitude' => ['required', 'numeric', 'between:-180,180'],
                'contact_number' => ['required', 'string', 'max:40'],
                'operating_days' => ['required', 'string', 'max:100'],
                'opens_at' => ['required', 'date_format:H:i'],
                'closes_at' => ['required', 'date_format:H:i'],
                'categories' => ['required', 'array', 'min:1'],
                'categories.*' => ['integer', 'exists:item_categories,id'],
                'proof' => $proofRule,
            ],
            [
                'opens_at.date_format' => 'Invalid operating hours',
                'closes_at.date_format' => 'Invalid operating hours',
                'categories.required' => 'Please select at least one item type.',
                'categories.min' => 'Please select at least one item type.',
                'proof.required' => 'Please upload a proof of legitimacy (PDF, JPG, or PNG).',
                'proof.mimes' => 'Proof must be a PDF, JPG, or PNG file.',
                'proof.max' => 'Proof file must be 5 MB or smaller.',
            ]
        );

        $validator->after(function ($validator) use ($request, $ignoreCenterId) {
            $contact = (string) $request->input('contact_number', '');
            $normalizedPhone = preg_replace('/[\s\-\(\)]+/', '', trim($contact)) ?? '';
            if ($normalizedPhone !== '' && preg_match(self::PH_PHONE_REGEX, $normalizedPhone) !== 1) {
                $validator->errors()->add(
                    'contact_number',
                    'Enter a valid Philippine mobile or landline number.'
                );
            }

            $opensAt = (string) $request->input('opens_at', '');
            $closesAt = (string) $request->input('closes_at', '');
            if ($opensAt !== '' && $closesAt !== '' && $closesAt <= $opensAt) {
                $validator->errors()->add('closes_at', 'Invalid operating hours');
            }

            $name = strtolower(trim((string) $request->input('name', '')));
            $address = strtolower(trim((string) $request->input('address', '')));
            if ($name !== '' && $address !== '') {
                $duplicateQuery = Center::query()
                    ->whereRaw('LOWER(TRIM(name)) = ?', [$name])
                    ->whereRaw('LOWER(TRIM(address)) = ?', [$address]);

                if ($ignoreCenterId !== null) {
                    $duplicateQuery->where('id', '!=', $ignoreCenterId);
                }

                if ($duplicateQuery->exists()) {
                    $validator->errors()->add(
                        'name',
                        'This donation center is already registered.'
                    );
                }
            }
        });

        return $validator->validate();
    }

    /**
     * Runs Admin verification checks on a center registration (UC4 Verify Center Information).
     *
     * @return array<string, mixed>
     */
    public function verifyRegistration(Center $center): array
    {
        $requiredComplete = ! empty(trim($center->name))
            && ! empty(trim($center->organization_name))
            && ! empty(trim($center->address))
            && ! empty(trim($center->barangay))
            && ! empty(trim($center->city))
            && ! empty(trim($center->contact_number))
            && $center->categories()->count() > 0;

        $normalizedPhone = preg_replace('/[\s\-\(\)]+/', '', trim($center->contact_number)) ?? '';
        $phoneValid = preg_match(self::PH_PHONE_REGEX, $normalizedPhone) === 1;
        $hoursValid = $center->closes_at > $center->opens_at;
        $proofAttached = ! empty($center->proof_file_path)
            && Storage::disk('local')->exists($center->proof_file_path);

        $duplicateExists = Center::query()
            ->where('id', '!=', $center->id)
            ->whereRaw('LOWER(TRIM(name)) = ?', [strtolower(trim($center->name))])
            ->whereRaw('LOWER(TRIM(address)) = ?', [strtolower(trim($center->address))])
            ->exists();

        return [
            'passed' => $requiredComplete && $phoneValid && $hoursValid && $proofAttached && ! $duplicateExists,
            'checks' => [
                'required_details_complete' => $requiredComplete,
                'contact_format_valid' => $phoneValid,
                'operating_hours_valid' => $hoursValid,
                'proof_attached' => $proofAttached,
                'no_duplicate_found' => ! $duplicateExists,
            ],
        ];
    }
}
