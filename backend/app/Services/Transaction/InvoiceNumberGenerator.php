<?php

namespace App\Services\Transaction;

use Carbon\CarbonInterface;
use Illuminate\Support\Facades\DB;

class InvoiceNumberGenerator
{
    /**
     * Menghasilkan nomor invoice unik berformat VLR-YYYYMMDD-NNNNNN secara atomik.
     * Wajib dipanggil di dalam DB::transaction().
     * Tidak menggunakan COUNT(*) agar aman dari race condition concurrent checkout.
     */
    public function nextForDate(?CarbonInterface $date = null): string
    {
        $now = $date ?? now();
        $dateKey = $now->format('Y-m-d');
        $dateCompact = $now->format('Ymd');

        DB::table('invoice_sequences')->insertOrIgnore([
            'sequence_date' => $dateKey,
            'last_number' => 0,
            'updated_at' => $now,
        ]);

        $row = DB::table('invoice_sequences')
            ->where('sequence_date', $dateKey)
            ->lockForUpdate()
            ->first();

        $nextNumber = ((int) ($row->last_number ?? 0)) + 1;

        DB::table('invoice_sequences')
            ->where('sequence_date', $dateKey)
            ->update([
                'last_number' => $nextNumber,
                'updated_at' => $now,
            ]);

        return sprintf('VLR-%s-%06d', $dateCompact, $nextNumber);
    }
}
