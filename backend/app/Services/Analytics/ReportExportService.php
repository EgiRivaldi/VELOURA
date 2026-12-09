<?php

namespace App\Services\Analytics;

/**
 * Generator ekspor laporan penjualan CSV (Excel-safe + anti CSV Formula Injection)
 * dan PDF 1.4 mandiri ber-branding VELOURA (tanpa arbitrary HTML / remote URL / dependency tambahan).
 */
class ReportExportService
{
    /**
     * Menghasilkan CSV UTF-8 dengan BOM yang aman untuk Microsoft Excel dan bebas CSV Formula Injection.
     */
    public function buildCsv(array $salesReport, array $transactions): string
    {
        $fp = fopen('php://temp', 'r+');
        // UTF-8 BOM untuk kompatibilitas Excel
        fwrite($fp, "\xEF\xBB\xBF");

        $envLabel = strtoupper((string) ($salesReport['environment'] ?? 'sandbox'));
        $period = $salesReport['period'] ?? [];
        $summary = $salesReport['summary'] ?? [];

        $writeRow = function (array $cols) use ($fp): void {
            $safe = array_map([$this, 'neutralizeCsvCell'], $cols);
            fputcsv($fp, $safe);
        };

        $writeRow(['VELOURA - LAPORAN PENJUALAN RESMI']);
        $writeRow(['Environment', $envLabel === 'PRODUCTION' ? 'PRODUCTION (Transaksi Nyata)' : 'SANDBOX (Simulasi Pengujian)']);
        $writeRow(['Periode (WIB)', ($period['start_date'] ?? '-') . ' s/d ' . ($period['end_date'] ?? '-')]);
        $writeRow(['Dibuat Pada', (string) ($salesReport['generated_at_wib'] ?? '-')]);
        $writeRow(['Total Gross Sales Terverifikasi (IDR)', (string) ($summary['gross_sales'] ?? 0)]);
        $writeRow(['Jumlah Transaksi Terverifikasi', (string) ($summary['verified_transactions_count'] ?? 0)]);
        $writeRow(['Jumlah Pesanan Selesai', (string) ($summary['completed_orders_count'] ?? 0)]);
        $writeRow(['Jumlah Pesanan Dibatalkan', (string) ($summary['cancelled_orders_count'] ?? 0)]);
        $writeRow(['Jumlah Pesanan Kedaluwarsa', (string) ($summary['expired_orders_count'] ?? 0)]);
        $writeRow([]);
        $writeRow([
            'No',
            'Nomor Invoice',
            'Pelanggan',
            'Tanggal Pesanan (WIB)',
            'Waktu Settlement (WIB)',
            'Environment',
            'Status Pembayaran',
            'Status Pesanan',
            'Total Pesanan (IDR)',
            'Terverifikasi Lunas (IDR)',
        ]);

        foreach ($transactions as $idx => $tx) {
            $writeRow([
                (string) ($idx + 1),
                (string) ($tx['invoice_number'] ?? ''),
                (string) ($tx['customer_name'] ?? ''),
                (string) ($tx['order_date_wib'] ?? ''),
                (string) ($tx['settled_at_wib'] ?? ''),
                strtoupper((string) ($tx['gateway_environment'] ?? $envLabel)),
                (string) ($tx['payment_status'] ?? ''),
                (string) ($tx['order_status'] ?? ''),
                (string) ($tx['grand_total'] ?? 0),
                (string) ($tx['verified_paid_amount'] ?? 0),
            ]);
        }

        rewind($fp);
        $csv = stream_get_contents($fp);
        fclose($fp);

        return (string) $csv;
    }

    /**
     * Menghasilkan dokumen PDF 1.4 valid dengan branding VELOURA, ringkasan finansial,
     * label environment Sandbox/Production, pagination halaman, dan tabel transaksi Rupiah.
     */
    public function buildPdf(array $salesReport, array $transactions): string
    {
        $envLabel = strtoupper((string) ($salesReport['environment'] ?? 'sandbox'));
        $period = $salesReport['period'] ?? [];
        $summary = $salesReport['summary'] ?? [];

        $linesPerPage = 42;
        $allLines = [
            'VELOURA - LAPORAN PENJUALAN CLICK & COLLECT',
            '================================================================================',
            'Environment  : ' . ($envLabel === 'PRODUCTION' ? 'PRODUCTION (Uang Sungguhan)' : 'SANDBOX (Simulasi - Bukan Pendapatan Nyata)'),
            'Periode WIB  : ' . ($period['start_date'] ?? '-') . ' s/d ' . ($period['end_date'] ?? '-'),
            'Dibuat Pada  : ' . (string) ($salesReport['generated_at_wib'] ?? '-'),
            '--------------------------------------------------------------------------------',
            'RINGKASAN FINANSIAL (VERIFIED MIDTRANS SETTLEMENT)',
            '  Gross Sales Terverifikasi : ' . $this->formatRupiah((int) ($summary['gross_sales'] ?? 0)),
            '  Refund Terverifikasi      : ' . $this->formatRupiah((int) ($summary['verified_refunds'] ?? 0)),
            '  Transaksi Lunas           : ' . (int) ($summary['verified_transactions_count'] ?? 0) . ' transaksi',
            '  Pesanan Selesai           : ' . (int) ($summary['completed_orders_count'] ?? 0) . ' pesanan',
            '  Dibatalkan / Kedaluwarsa  : ' . (int) ($summary['cancelled_orders_count'] ?? 0) . ' / ' . (int) ($summary['expired_orders_count'] ?? 0),
            '================================================================================',
            sprintf('%-3s %-18s %-16s %-10s %-13s %12s', 'No', 'Invoice', 'Pelanggan', 'Bayar', 'Status', 'Nominal'),
            '--------------------------------------------------------------------------------',
        ];

        if (empty($transactions)) {
            $allLines[] = 'Tidak ada transaksi pada periode dan environment yang dipilih.';
        } else {
            foreach ($transactions as $idx => $tx) {
                $allLines[] = sprintf(
                    '%-3d %-18s %-16s %-10s %-13s %12s',
                    $idx + 1,
                    $this->truncateAscii((string) ($tx['invoice_number'] ?? '-'), 18),
                    $this->truncateAscii((string) ($tx['customer_name'] ?? '-'), 16),
                    $this->truncateAscii(strtoupper((string) ($tx['payment_status'] ?? '-')), 10),
                    $this->truncateAscii((string) ($tx['order_status'] ?? '-'), 13),
                    $this->formatRupiah((int) ($tx['grand_total'] ?? 0))
                );
            }
        }

        $pages = array_chunk($allLines, $linesPerPage);
        $totalPages = count($pages);

        return $this->compileMinimalPdf($pages, $totalPages);
    }

    public function neutralizeCsvCell(mixed $value): string
    {
        $str = (string) $value;
        // Cegah CSV Formula Injection pada Excel/Calc (=, +, -, @, TAB, CR)
        if ($str !== '' && preg_match('/^[=+\-@\t\r]/', $str)) {
            return "'" . $str;
        }
        return $str;
    }

    private function formatRupiah(int $amount): string
    {
        return 'Rp ' . number_format($amount, 0, ',', '.');
    }

    private function truncateAscii(string $text, int $max): string
    {
        $ascii = preg_replace('/[^\x20-\x7E]/', ' ', $text) ?? '';
        $ascii = trim(preg_replace('/\s+/', ' ', $ascii) ?? '');
        if (strlen($ascii) <= $max) {
            return $ascii;
        }
        return substr($ascii, 0, max(1, $max - 2)) . '..';
    }

    private function escapePdfText(string $text): string
    {
        $clean = preg_replace('/[^\x20-\x7E]/', ' ', $text) ?? '';
        return str_replace(['\\', '(', ')'], ['\\\\', '\\(', '\\)'], $clean);
    }

    /**
     * Menyusun PDF 1.4 standar dengan font Courier bawaan (Type1, tanpa font embedding eksternal).
     *
     * @param array<int, array<int, string>> $pages
     */
    private function compileMinimalPdf(array $pages, int $totalPages): string
    {
        $objects = [];
        // 1: Catalog, 2: Pages, 3: Font Courier
        $objects[1] = '<< /Type /Catalog /Pages 2 0 R >>';
        $objects[3] = '<< /Type /Font /Subtype /Type1 /BaseFont /Courier >>';

        $pageObjIds = [];
        $nextId = 4;

        foreach ($pages as $pageIdx => $lines) {
            $pageId = $nextId++;
            $contentId = $nextId++;
            $pageObjIds[] = $pageId;

            $streamLines = ["BT", "/F1 9 Tf", "40 800 Td", "14 TL"];
            foreach ($lines as $i => $line) {
                $escaped = $this->escapePdfText($line);
                if ($i === 0) {
                    $streamLines[] = "({$escaped}) Tj";
                } else {
                    $streamLines[] = "T* ({$escaped}) Tj";
                }
            }
            $footer = sprintf('Halaman %d dari %d - VELOURA', $pageIdx + 1, $totalPages);
            $streamLines[] = "T* T* (" . $this->escapePdfText($footer) . ") Tj";
            $streamLines[] = "ET";

            $stream = implode("\n", $streamLines);
            $streamLen = strlen($stream);

            $objects[$contentId] = "<< /Length {$streamLen} >>\nstream\n{$stream}\nendstream";
            $objects[$pageId] = "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 3 0 R >> >> /Contents {$contentId} 0 R >>";
        }

        $kids = implode(' ', array_map(fn ($id) => "{$id} 0 R", $pageObjIds));
        $objects[2] = "<< /Type /Pages /Kids [{$kids}] /Count " . count($pageObjIds) . " >>";

        ksort($objects);

        $pdf = "%PDF-1.4\n";
        $offsets = [0];
        foreach ($objects as $id => $body) {
            $offsets[$id] = strlen($pdf);
            $pdf .= "{$id} 0 obj\n{$body}\nendobj\n";
        }

        $xrefOffset = strlen($pdf);
        $count = count($objects) + 1;
        $pdf .= "xref\n0 {$count}\n0000000000 65535 f \n";
        for ($i = 1; $i < $count; $i++) {
            $pdf .= sprintf("%010d 00000 n \n", $offsets[$i]);
        }
        $pdf .= "trailer\n<< /Size {$count} /Root 1 0 R >>\nstartxref\n{$xrefOffset}\n%%EOF";

        return $pdf;
    }
}
