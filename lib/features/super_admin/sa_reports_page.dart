import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_downloader.dart';
import '../../../core/widgets/empty_state.dart';
import 'providers/sa_store_admins_provider.dart';

class SAReportsPage extends ConsumerStatefulWidget {
  const SAReportsPage({super.key});

  @override
  ConsumerState<SAReportsPage> createState() => _SAReportsPageState();
}

class _SAReportsPageState extends ConsumerState<SAReportsPage> {
  String _environment = 'sandbox';
  String _period = 'month';
  DateTime? _customStart;
  DateTime? _customEnd;

  bool _isLoading = true;
  bool _isExportingCsv = false;
  bool _isExportingPdf = false;
  String? _error;

  Map<String, dynamic> _salesReport = const {};
  List<Map<String, dynamic>> _transactions = const [];
  List<Map<String, dynamic>> _bestSelling = const [];
  Map<String, dynamic> _inventory = const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAll());
  }

  String? _fmtDate(DateTime? d) {
    if (d == null) return null;
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  String _rupiah(int amount) {
    final neg = amount < 0;
    final str = amount.abs().toString();
    final buf = StringBuffer();
    var c = 0;
    for (var i = str.length - 1; i >= 0; i--) {
      buf.write(str[i]);
      c++;
      if (c % 3 == 0 && i > 0) buf.write('.');
    }
    return '${neg ? '-' : ''}Rp ${buf.toString().split('').reversed.join()}';
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final repo = ref.read(reportRepositoryProvider);
    final startStr = _period == 'custom' ? _fmtDate(_customStart) : null;
    final endStr = _period == 'custom' ? _fmtDate(_customEnd) : null;

    try {
      final sales = await repo.getSalesReport(
        period: _period,
        environment: _environment,
        startDate: startStr,
        endDate: endStr,
      );
      final tx = await repo.getTransactions(
        period: _period,
        environment: _environment,
        startDate: startStr,
        endDate: endStr,
      );
      final best = await repo.getBestSellingProducts(
        period: _period,
        environment: _environment,
        startDate: startStr,
        endDate: endStr,
      );
      final inv = await repo.getInventoryReport();

      if (!mounted) return;
      setState(() {
        _salesReport = sales;
        _transactions = tx;
        _bestSelling = best;
        _inventory = inv;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.displayMessage;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat laporan dari server VELOURA.';
        _isLoading = false;
      });
    }
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      initialDateRange: _customStart != null && _customEnd != null
          ? DateTimeRange(start: _customStart!, end: _customEnd!)
          : DateTimeRange(
              start: now.subtract(const Duration(days: 7)),
              end: now,
            ),
    );
    if (range == null) return;
    setState(() {
      _period = 'custom';
      _customStart = range.start;
      _customEnd = range.end;
    });
    await _loadAll();
  }

  Future<void> _export(String format) async {
    if (_isExportingCsv || _isExportingPdf) return;
    setState(() {
      if (format == 'csv') _isExportingCsv = true;
      if (format == 'pdf') _isExportingPdf = true;
    });

    try {
      final startStr = _period == 'custom' ? _fmtDate(_customStart) : null;
      final endStr = _period == 'custom' ? _fmtDate(_customEnd) : null;
      final bytes = await ref
          .read(reportRepositoryProvider)
          .exportSalesReportBytes(
            format: format,
            period: _period,
            environment: _environment,
            startDate: startStr,
            endDate: endStr,
          );

      final periodMap = _salesReport['period'] as Map<String, dynamic>? ?? {};
      final s = periodMap['start_date']?.toString() ?? 'start';
      final e = periodMap['end_date']?.toString() ?? 'end';
      final filename = 'veloura_sales_${_environment}_${s}_to_$e.$format';
      final mime = format == 'pdf' ? 'application/pdf' : 'text/csv;charset=utf-8';

      final saved = await downloadReportFile(
        bytes: bytes,
        filename: filename,
        mimeType: mime,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved
                ? 'Laporan $filename (${bytes.length} bytes) berhasil diunduh.'
                : 'Ekspor $format (${bytes.length} bytes) berhasil dibuat di server.',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal ekspor $format: ${e.displayMessage}'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isExportingCsv = false;
          _isExportingPdf = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = _salesReport['summary'] as Map<String, dynamic>? ?? {};
    final periodMeta = _salesReport['period'] as Map<String, dynamic>? ?? {};
    final chartSeries = (_salesReport['chart_series'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final invSummary = _inventory['summary'] as Map<String, dynamic>? ?? {};
    final invItems = (_inventory['data'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    final isSandbox = _environment == 'sandbox';
    final grossSales = (summary['gross_sales'] as num?)?.toInt() ?? 0;
    final verifiedCount =
        (summary['verified_transactions_count'] as num?)?.toInt() ?? 0;
    final completedCount =
        (summary['completed_orders_count'] as num?)?.toInt() ?? 0;
    final cancelledCount =
        (summary['cancelled_orders_count'] as num?)?.toInt() ?? 0;
    final expiredCount =
        (summary['expired_orders_count'] as num?)?.toInt() ?? 0;
    final growth = summary['sales_growth_percent'];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Laporan Penjualan & Inventori'),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: _loadAll,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            // 1. Environment Switcher (Sandbox vs Production)
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('SANDBOX (Simulasi)')),
                    selected: isSandbox,
                    selectedColor: const Color(0xFFFFF3E0),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isSandbox
                          ? const Color(0xFFE65100)
                          : AppColors.grey700,
                    ),
                    onSelected: (_) {
                      if (_environment != 'sandbox') {
                        setState(() => _environment = 'sandbox');
                        _loadAll();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('PRODUCTION (Nyata)')),
                    selected: !isSandbox,
                    selectedColor: AppColors.success.withValues(alpha: 0.16),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: !isSandbox ? AppColors.success : AppColors.grey700,
                    ),
                    onSelected: (_) {
                      if (_environment != 'production') {
                        setState(() => _environment = 'production');
                        _loadAll();
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Banner Environment Jujur
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isSandbox
                    ? const Color(0xFFFFF8E1)
                    : AppColors.success.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSandbox
                      ? const Color(0xFFFFB300)
                      : AppColors.success,
                ),
              ),
              child: Text(
                isSandbox
                    ? 'Environment: SANDBOX (Data simulasi Midtrans Sandbox - bukan pendapatan uang sungguhan).'
                    : 'Environment: PRODUCTION (Hanya transaksi pembayaran nyata terverifikasi).',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isSandbox
                      ? const Color(0xFFBF360C)
                      : AppColors.success,
                ),
              ),
            ),
            const SizedBox(height: 12),

            // 2. Period Filter Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _periodChip('Hari Ini', 'today'),
                  _periodChip('7 Hari', '7d'),
                  _periodChip('Bulan Ini', 'month'),
                  _periodChip('Tahun Ini', 'year'),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      avatar: const Icon(Icons.date_range, size: 16),
                      label: Text(
                        _period == 'custom' && _customStart != null
                            ? '${_fmtDate(_customStart)} s/d ${_fmtDate(_customEnd)}'
                            : 'Custom',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: _pickCustomRange,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 3. Export CSV & PDF Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _isExportingCsv
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.table_view_rounded, size: 18),
                    label: Text(_isExportingCsv ? 'Mengunduh...' : 'Ekspor CSV'),
                    onPressed: _isExportingCsv ? null : () => _export('csv'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _isExportingPdf
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : const Icon(Icons.picture_as_pdf_rounded, size: 18),
                    label: Text(_isExportingPdf ? 'Mengunduh...' : 'Ekspor PDF'),
                    onPressed: _isExportingPdf ? null : () => _export('pdf'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Icon(Icons.cloud_off,
                          size: 42, color: AppColors.error),
                      const SizedBox(height: 8),
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _loadAll,
                        child: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              // 4. Financial Summary Card
              Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Periode WIB: ${periodMeta['start_date'] ?? '-'} s/d ${periodMeta['end_date'] ?? '-'}',
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.grey500),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isSandbox
                            ? 'Gross Sales Sandbox Terverifikasi'
                            : 'Pendapatan Production Terverifikasi',
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.grey700),
                      ),
                      Text(
                        _rupiah(grossSales),
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: isSandbox
                              ? const Color(0xFFE65100)
                              : AppColors.success,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        growth == null
                            ? 'Pertumbuhan periode: Tidak tersedia (periode sebelumnya Rp 0)'
                            : 'Pertumbuhan vs periode sebelumnya: $growth%',
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.grey700),
                      ),
                      const Divider(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _miniMetric('Lunas', '$verifiedCount'),
                          _miniMetric('Selesai', '$completedCount'),
                          _miniMetric('Batal', '$cancelledCount'),
                          _miniMetric('Kedaluwarsa', '$expiredCount'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 5. Sales Trend Bar Chart
              const Text(
                'Grafik Tren Penjualan Terverifikasi',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: chartSeries.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 18),
                          child: Center(
                            child: Text(
                              'Belum ada transaksi terverifikasi pada periode dan environment ini.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 12, color: AppColors.grey500),
                            ),
                          ),
                        )
                      : _buildBarChart(chartSeries),
                ),
              ),
              const SizedBox(height: 16),

              // 6. Best-Selling Products
              const Text(
                'Produk Terlaris (Settlement Terverifikasi)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (_bestSelling.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Belum ada produk terjual pada periode & environment terpilih.',
                      style: TextStyle(fontSize: 12, color: AppColors.grey500),
                    ),
                  ),
                )
              else
                ..._bestSelling.map(
                  (p) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.lightPink,
                        child: Text(
                          '${p['qty_sold']}x',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      title: Text(
                        p['product_name']?.toString() ?? 'Produk',
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${p['category_name'] ?? 'Lainnya'} • ${(p['is_active'] == true) ? 'Aktif' : 'Nonaktif (Historis)'}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: Text(
                        _rupiah((p['sales_total'] as num?)?.toInt() ?? 0),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 16),

              // 7. Inventory Snapshot
              const Text(
                'Snapshot Inventori Saat Ini',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _miniMetric(
                              'Varian', '${invSummary['total_variants'] ?? 0}'),
                          _miniMetric('Fisik',
                              '${invSummary['total_physical_stock'] ?? 0}'),
                          _miniMetric('Reservasi',
                              '${invSummary['total_reserved_stock'] ?? 0}'),
                          _miniMetric('Stok Rendah',
                              '${invSummary['low_stock_variants_count'] ?? 0}'),
                        ],
                      ),
                      const Divider(height: 20),
                      ...invItems.take(8).map((v) {
                        final avail =
                            (v['available_stock'] as num?)?.toInt() ?? 0;
                        final isLow = v['is_low_stock'] == true;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${v['product_name']} (${v['color']}/${v['size']})',
                                  style: const TextStyle(fontSize: 12),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                'Tersedia: $avail (Fisik ${v['physical_stock']}, Res ${v['reserved_stock']})',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: isLow
                                      ? AppColors.error
                                      : AppColors.darkText,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 8. Transactions List
              const Text(
                'Riwayat Transaksi Terfilter',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (_transactions.isEmpty)
                const EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'Tidak Ada Transaksi',
                  subtitle:
                      'Belum ada transaksi pada periode dan environment ini.',
                )
              else
                ..._transactions.map(
                  (tx) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(
                        tx['invoice_number']?.toString() ?? '-',
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${tx['customer_name']} • ${tx['order_date_wib']} WIB\nBayar: ${tx['payment_status']} • Pesanan: ${tx['order_status']}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      isThreeLine: true,
                      trailing: Text(
                        _rupiah((tx['grand_total'] as num?)?.toInt() ?? 0),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _periodChip(String label, String value) {
    final selected = _period == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: selected,
        selectedColor: AppColors.primary,
        labelStyle: TextStyle(
          color: selected ? AppColors.white : AppColors.darkText,
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        ),
        onSelected: (_) {
          if (_period != value) {
            setState(() => _period = value);
            _loadAll();
          }
        },
      ),
    );
  }

  Widget _miniMetric(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: AppColors.darkText,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppColors.grey500),
        ),
      ],
    );
  }

  Widget _buildBarChart(List<Map<String, dynamic>> series) {
    int maxVal = 1;
    for (final s in series) {
      final v = (s['gross_sales'] as num?)?.toInt() ?? 0;
      if (v > maxVal) maxVal = v;
    }

    return SizedBox(
      height: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: series.take(10).map((s) {
          final v = (s['gross_sales'] as num?)?.toInt() ?? 0;
          final label = (s['label']?.toString() ?? '').split('-').last;
          final ratio = v / maxVal;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    '${s['transactions'] ?? 0}',
                    style: const TextStyle(
                        fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    height: (95 * ratio).clamp(8, 95).toDouble(),
                    decoration: BoxDecoration(
                      color: _environment == 'sandbox'
                          ? const Color(0xFFFFB300)
                          : AppColors.primary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    style:
                        const TextStyle(fontSize: 10, color: AppColors.grey700),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
