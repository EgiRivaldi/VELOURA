<?php

namespace App\Services\Store;

use App\Models\StoreSetting;
use App\Models\User;
use App\Services\Admin\AdminAuditService;

/**
 * Pengelolaan pengaturan toko Click & Collect yang persisten pada MariaDB.
 * Tidak mengarang alamat atau jam operasional palsu apabila belum diisi oleh Super Admin.
 */
class StoreSettingsService
{
    public function __construct(
        private readonly AdminAuditService $auditService,
    ) {
    }

    public function currentRecord(): ?StoreSetting
    {
        return StoreSetting::orderBy('id_setting')->first();
    }

    public function lowStockThreshold(): int
    {
        $record = $this->currentRecord();
        if ($record && $record->low_stock_threshold > 0) {
            return (int) $record->low_stock_threshold;
        }
        return 5;
    }

    /**
     * Informasi publik toko yang aman ditampilkan kepada Customer (Checkout & Tiket Pengambilan).
     */
    public function publicStoreInfo(): array
    {
        $record = $this->currentRecord();

        $name = trim((string) ($record?->store_name ?: config('veloura.store.name', 'VELOURA')));
        $address = trim((string) ($record?->pickup_address ?: config('veloura.store.address', '')));
        $phone = trim((string) ($record?->contact_phone ?: config('veloura.store.phone', '')));
        $email = trim((string) ($record?->contact_email ?: ''));
        $hours = trim((string) ($record?->operating_hours ?: config('veloura.store.hours', '')));
        $instructions = trim((string) ($record?->pickup_instructions ?: ''));

        $isConfigured = $address !== '' || $phone !== '' || $hours !== '';

        return [
            'name' => $name !== '' ? $name : 'VELOURA',
            'address' => $address,
            'phone' => $phone,
            'email' => $email,
            'hours' => $hours,
            'pickup_instructions' => $instructions,
            'is_configured' => $isConfigured,
            'status_message' => $isConfigured
                ? 'Informasi pengambilan di toko tersedia.'
                : 'Konfigurasi alamat dan jam operasional toko belum diatur oleh pengelola.',
        ];
    }

    /**
     * Pengaturan lengkap untuk Admin Toko / Super Admin.
     */
    public function adminSettingsPayload(): array
    {
        $record = $this->currentRecord();
        $public = $this->publicStoreInfo();

        return array_merge($public, [
            'low_stock_threshold' => $this->lowStockThreshold(),
            'updated_at' => $record?->updated_at?->copy()->utc()->toIso8601String(),
        ]);
    }

    public function updateSettings(array $data, User $actor, ?string $ipAddress = null): array
    {
        $record = $this->currentRecord();
        $before = $record ? $record->only([
            'store_name',
            'pickup_address',
            'contact_phone',
            'contact_email',
            'operating_hours',
            'pickup_instructions',
            'low_stock_threshold',
        ]) : [];

        $payload = [
            'store_name' => trim((string) ($data['store_name'] ?? 'VELOURA')) ?: 'VELOURA',
            'pickup_address' => isset($data['pickup_address']) ? trim((string) $data['pickup_address']) : null,
            'contact_phone' => isset($data['contact_phone']) ? trim((string) $data['contact_phone']) : null,
            'contact_email' => isset($data['contact_email']) ? trim((string) $data['contact_email']) : null,
            'operating_hours' => isset($data['operating_hours']) ? trim((string) $data['operating_hours']) : null,
            'pickup_instructions' => isset($data['pickup_instructions']) ? trim((string) $data['pickup_instructions']) : null,
            'low_stock_threshold' => isset($data['low_stock_threshold'])
                ? max(1, min(1000, (int) $data['low_stock_threshold']))
                : $this->lowStockThreshold(),
            'updated_by' => (int) $actor->id_user,
        ];

        if ($record) {
            $record->update($payload);
        } else {
            $record = StoreSetting::create($payload);
        }

        $this->auditService->record(
            actor: $actor,
            action: 'store_settings.updated',
            targetType: 'store_settings',
            targetId: $record->id_setting,
            summary: 'Pengaturan informasi toko Click & Collect diperbarui.',
            changes: ['before' => $before, 'after' => $payload],
            ipAddress: $ipAddress
        );

        return $this->adminSettingsPayload();
    }
}
