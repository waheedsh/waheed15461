import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../services/report_export_service.dart';

class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  static const _dark = Color(0xFF2D084B);
  static const _purple = Color(0xFF542080);
  static const _gold = Color(0xFFE7C46A);
  static const _light = Color(0xFFF1E9FA);
  static const _background = Color(0xFFF8F6FA);
  static const _success = Color(0xFF36A852);
  static const _warning = Color(0xFFF5A742);
  static const _error = Color(0xFFE54848);

  final _exportService = ReportExportService();
  DateTimeRange? _range;
  DateTimeRange? _pendingCustomRange;
  String _preset = 'All Time';
  late Future<_ReportData> _reportFuture;
  _ReportData _current = const _ReportData();

  @override
  void initState() {
    super.initState();
    _reportFuture = _load(_range);
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _background,
      child: FutureBuilder<_ReportData>(
        future: _reportFuture,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _state('Unable to load reports', snapshot.error.toString(),
                Icons.cloud_off_rounded, true);
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _state(
                'Preparing reports',
                'Calculating live system data...',
                Icons.analytics_rounded,
                false);
          }
          final data = snapshot.data ?? const _ReportData();
          _current = data;
          return RefreshIndicator(
            color: _purple,
            onRefresh: () async => _refresh(),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                _section(_header()),
                _section(_filters()),
                _section(_kpis(data)),
                if (_hasNoRecords(data)) _section(_emptyRangeState()),
                _section(_bookingCard(data)),
                _section(_revenueCard(data)),
                _section(_customerHallCard(data)),
              ],
            ),
          );
        },
      ),
    );
  }

  SliverToBoxAdapter _section(Widget child) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: child,
      ),
    );
  }

  Future<_ReportData> _load(DateTimeRange? range) async {
    final db = FirebaseFirestore.instance;
    final users = db.collection('users');
    final halls = db.collection('halls');
    final bookings = db.collection('bookings');
    final payments = db.collection('payments');
    final reviews = db.collection('reviews');

    final lifetimeCounts = range == null
        ? Future<List<int>>.value(const [])
        : Future.wait<int>([
            users
                .where('role', isEqualTo: 'customer')
                .count()
                .get()
                .then((result) => result.count ?? 0),
            halls.count().get().then((result) => result.count ?? 0),
          ]);

    final result = await Future.wait<List<Map<String, dynamic>>>([
      _readRows(_dateQuery(users, range)),
      _readRows(_dateQuery(halls, range)),
      _readRows(_dateQuery(bookings, range)),
      _readRows(_dateQuery(payments, range)),
      _readReviews(reviews, range),
    ]);
    final counts = await lifetimeCounts;

    return _ReportData(
      users: result[0],
      halls: result[1],
      bookings: result[2],
      payments: result[3],
      reviews: result[4],
      lifetimeCustomers: range == null
          ? result[0].where((row) => _role(row) == 'customer').length
          : counts[0],
      lifetimeHalls: range == null ? result[1].length : counts[1],
    );
  }

  Query<Map<String, dynamic>> _dateQuery(
    CollectionReference<Map<String, dynamic>> collection,
    DateTimeRange? range, {
    String field = 'createdAt',
  }) {
    if (range == null) return collection;

    final start =
        DateTime(range.start.year, range.start.month, range.start.day);
    final endExclusive =
        DateTime(range.end.year, range.end.month, range.end.day + 1);
    return collection
        .where(field, isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where(field, isLessThan: Timestamp.fromDate(endExclusive));
  }

  Future<List<Map<String, dynamic>>> _readRows(
    Query<Map<String, dynamic>> query,
  ) async {
    final snapshot = await query.get();
    return snapshot.docs.map((document) => document.data()).toList();
  }

  Future<List<Map<String, dynamic>>> _readReviews(
    CollectionReference<Map<String, dynamic>> collection,
    DateTimeRange? range,
  ) async {
    if (range == null) return _readRows(collection);

    final snapshots = await Future.wait([
      _dateQuery(collection, range).get(),
      _dateQuery(collection, range, field: 'date').get(),
    ]);
    final documents = <String, Map<String, dynamic>>{};
    for (final snapshot in snapshots) {
      for (final document in snapshot.docs) {
        documents[document.id] = document.data();
      }
    }
    return documents.values.toList();
  }

  void _refresh() {
    setState(() => _reportFuture = _load(_range));
  }

  Widget _header() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [Color(0xFF542080), Color(0xFF2D084B)]),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _gold.withValues(alpha: 0.75)),
            ),
            child: const Icon(Icons.analytics_rounded, color: _gold, size: 25),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('BUSINESS INTELLIGENCE',
                    style: TextStyle(
                        color: _gold,
                        fontSize: 10,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w800)),
                SizedBox(height: 4),
                Text('Reports',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800)),
                SizedBox(height: 4),
                Text(
                  'Monitor bookings, revenue and system performance',
                  style: TextStyle(color: Color(0xFFDCCFE8), fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            style: IconButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.12),
                foregroundColor: Colors.white),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
    );
  }

  Widget _filters() {
    final pendingRange = _pendingCustomRange;
    const presets = [
      'Today',
      'Last 7 Days',
      'Last 30 Days',
      'Last 6 Months',
      'This Year',
      'Custom',
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE8E2F1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in presets)
                ChoiceChip(
                  label: Text(preset),
                  selected: preset == 'Custom'
                      ? pendingRange != null
                      : _preset == preset,
                  selectedColor: _purple,
                  backgroundColor: _light,
                  labelStyle: TextStyle(
                    color: (preset == 'Custom'
                            ? pendingRange != null
                            : _preset == preset)
                        ? Colors.white
                        : _purple,
                    fontSize: 11,
                  ),
                  onSelected: (_) => _applyPreset(preset),
                ),
              OutlinedButton.icon(
                onPressed: _reset,
                icon: const Icon(Icons.restart_alt_rounded, size: 17),
                label: const Text('Reset'),
              ),
              PopupMenuButton<String>(
                onSelected: _export,
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'pdf', child: Text('Download PDF')),
                  PopupMenuItem(value: 'csv', child: Text('Export CSV')),
                  PopupMenuItem(value: 'print', child: Text('Print Report')),
                ],
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                      color: _light, borderRadius: BorderRadius.circular(10)),
                  child: const Text('Export',
                      style: TextStyle(
                          color: _purple, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _range == null
                ? 'Showing reports for: All time'
                : 'Showing reports for: ${_formatDate(_range!.start)} – ${_formatDate(_range!.end)}',
            style: TextStyle(
                color: Colors.grey.shade700,
                fontSize: 11,
                fontWeight: FontWeight.w600),
          ),
          if (pendingRange != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Custom range: ${_formatDate(pendingRange.start)} – ${_formatDate(pendingRange.end)}',
                    style: const TextStyle(
                        color: _purple,
                        fontSize: 11,
                        fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => _applyRange('Custom', pendingRange),
                  style: FilledButton.styleFrom(backgroundColor: _purple),
                  icon: const Icon(Icons.check_rounded, size: 17),
                  label: const Text('Apply Filter'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _applyPreset(String preset) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (preset == 'Custom') {
      _pickCustom();
      return;
    }
    late DateTimeRange range;
    if (preset == 'Today') {
      range = DateTimeRange(start: today, end: today);
    } else if (preset == 'Last 7 Days') {
      range = DateTimeRange(
          start: today.subtract(const Duration(days: 6)), end: today);
    } else if (preset == 'Last 30 Days') {
      range = DateTimeRange(
          start: today.subtract(const Duration(days: 29)), end: today);
    } else if (preset == 'Last 6 Months') {
      range = DateTimeRange(
          start: DateTime(now.year, now.month - 5, 1), end: today);
    } else {
      range = DateTimeRange(start: DateTime(now.year, 1, 1), end: today);
    }
    _applyRange(preset, range);
  }

  void _applyRange(String preset, DateTimeRange range) {
    setState(() {
      _preset = preset;
      _range = range;
      _pendingCustomRange = null;
      _reportFuture = _load(range);
    });
  }

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 2),
      initialDateRange: _pendingCustomRange ?? _range,
    );
    if (range == null) return;
    setState(() => _pendingCustomRange = range);
  }

  void _reset() {
    setState(() {
      _preset = 'All Time';
      _range = null;
      _pendingCustomRange = null;
      _reportFuture = _load(null);
    });
  }

  bool _hasNoRecords(_ReportData data) =>
      data.users.isEmpty &&
      data.halls.isEmpty &&
      data.bookings.isEmpty &&
      data.payments.isEmpty &&
      data.reviews.isEmpty;

  Widget _emptyRangeState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _light),
      ),
      child: const Column(
        children: [
          Icon(Icons.event_busy_rounded, color: _purple, size: 32),
          SizedBox(height: 8),
          Text(
            'No report records for this date range',
            style: TextStyle(
                color: _dark, fontSize: 14, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 4),
          Text(
            'Choose another range or reset to view all available records.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _kpis(_ReportData data) {
    final successful = data.payments.where(_isSuccessfulPayment).length;
    final pending =
        data.payments
            .where((row) => _paymentStatus(row) == 'pending_verification')
            .length;
    final items = [
      _Stat('Total Revenue', _formatCurrency(_received(data)),
          Icons.account_balance_wallet_rounded, _success),
      _Stat('Total Bookings', '${data.bookings.length}',
          Icons.calendar_month_rounded, _purple),
      _Stat('Customers (Lifetime)', '${data.lifetimeCustomers}',
          Icons.people_alt_rounded, const Color(0xFF6851A5)),
      _Stat('Halls (Lifetime)', '${data.lifetimeHalls}',
          Icons.apartment_rounded, const Color(0xFF9A6B16)),
      _Stat('Successful Payments', '$successful', Icons.verified_rounded,
          _success),
      _Stat('Pending Payments', '$pending', Icons.hourglass_top_rounded,
          _warning),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 3
            : constraints.maxWidth >= 520
                ? 2
                : 1;
        const gap = 12.0;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: items
              .map((item) => SizedBox(width: width, child: _statCard(item)))
              .toList(),
        );
      },
    );
  }

  Widget _statCard(_Stat item) {
    return Container(
      constraints: const BoxConstraints(minHeight: 104),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: [Colors.white, item.color.withValues(alpha: 0.09)]),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: item.color.withValues(alpha: 0.15)),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
                color: item.color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(14)),
            child: Icon(item.icon, color: item.color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(item.value,
                    style: const TextStyle(
                        color: _dark,
                        fontSize: 20,
                        fontWeight: FontWeight.w800)),
                Text(item.title,
                    style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 11,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bookingCard(_ReportData data) {
    int count(List<String> statuses) => data.bookings
        .where((row) => statuses
            .contains(row['status']?.toString().trim().toLowerCase() ?? ''))
        .length;
    return _card(
      'Booking Reports',
      'Status and booking performance',
      Icons.calendar_month_rounded,
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _metric('Confirmed', '${count(['approved', 'confirmed'])}', _purple),
          _metric('Pending', '${count(['pending'])}', _warning),
          _metric('Completed', '${count(['completed'])}', _success),
          _metric('Cancelled',
              '${count(['cancelled', 'canceled', 'rejected'])}', _error),
        ],
      ),
    );
  }

  Widget _revenueCard(_ReportData data) {
    final methods = <String, int>{};
    for (final row in data.payments) {
      final method = row['paymentMethod']?.toString().trim();
      if (method != null && method.isNotEmpty) {
        methods[method] = (methods[method] ?? 0) + 1;
      }
    }
    return _card(
      'Revenue & Payment Reports',
      'Collected revenue and payment methods',
      Icons.payments_rounded,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _metric('Received Revenue', _formatCurrency(_received(data)),
                  _success),
              _metric(
                  'Pending Amount', _formatCurrency(_pending(data)), _warning),
              _metric(
                  'Successful',
                  '${data.payments.where(_isSuccessfulPayment).length}',
                  _success),
              _metric(
                  'Failed',
                  '${data.payments.where((r) => _paymentStatus(r) == 'failed').length}',
                  _error),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: methods.entries
                .map((entry) => _metric(entry.key, '${entry.value}', _purple))
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _customerHallCard(_ReportData data) {
    final customers =
        data.users.where((row) => _role(row) == 'customer').length;
    final approved = data.halls
        .where((row) =>
            row['isActive'] == true ||
            row['status']?.toString().toLowerCase() == 'approved')
        .length;
    final pending = data.halls
        .where((row) =>
            row['isActive'] == false ||
            row['status']?.toString().toLowerCase() == 'pending')
        .length;
    return _card(
      'Customer & Hall Reports',
      'Registered customers and wedding hall performance',
      Icons.groups_rounded,
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _metric('New Customers', '$customers', const Color(0xFF6851A5)),
          _metric('New Halls', '${data.halls.length}', _purple),
          _metric('Approved Halls', '$approved', _success),
          _metric('Pending Halls', '$pending', _warning),
          _metric('Reviews', '${data.reviews.length}', _purple),
        ],
      ),
    );
  }

  Widget _card(String title, String subtitle, IconData icon, Widget child) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient:
            const LinearGradient(colors: [Colors.white, Color(0xFFFCFAFE)]),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _gold.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                    color: _light, borderRadius: BorderRadius.circular(13)),
                child: Icon(icon, color: _purple, size: 21),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            color: _dark,
                            fontSize: 16,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(subtitle,
                        style: TextStyle(
                            color: Colors.grey.shade600, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _metric(String title, String value, Color color) {
    return Container(
      constraints: const BoxConstraints(minWidth: 145),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: color.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value,
              style: TextStyle(
                  color: color, fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(title,
              style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 10,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  String _role(Map<String, dynamic> row) {
    return row['role']
            ?.toString()
            .trim()
            .toLowerCase()
            .replaceAll(RegExp(r'[\s_-]'), '') ??
        '';
  }

  String _paymentStatus(Map<String, dynamic> row) {
    return row['paymentStatus']?.toString().trim().toLowerCase() ?? '';
  }

  bool _isSuccessfulPayment(Map<String, dynamic> row) {
    final status = _paymentStatus(row);
    return status == 'success' || status == 'paid';
  }

  double _received(_ReportData data) {
    return data.payments.fold(0.0, (total, row) {
      if (!_isSuccessfulPayment(row)) return total;
      final amount = row['totalAmount'];
      return total +
          (amount is num
              ? amount.toDouble()
              : double.tryParse(amount?.toString() ?? '') ?? 0);
    });
  }

  double _pending(_ReportData data) {
    return data.payments.fold(0.0, (total, row) {
      final status = _paymentStatus(row);
      if (status != 'pending' && status != 'unpaid') return total;
      final amount = row['totalAmount'];
      return total +
          (amount is num
              ? amount.toDouble()
              : double.tryParse(amount?.toString() ?? '') ?? 0);
    });
  }

  DateTime? _dateValue(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  String _formatCurrency(double amount) => 'PKR ${amount.toStringAsFixed(0)}';

  Widget _state(String title, String message, IconData icon, bool retry) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        padding: const EdgeInsets.all(26),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE9E2EF)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 46, color: _purple),
            const SizedBox(height: 14),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: _dark, fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.grey.shade700, fontSize: 13, height: 1.45)),
            if (retry) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _export(String type) async {
    final data = _current;
    final headers = [
      'Type',
      'Booking ID',
      'Customer',
      'Hall',
      'Status',
      'Amount',
      'Date',
    ];
    final rows = data.bookings
        .map((row) => [
              'Booking',
              row['bookingId']?.toString() ?? '',
              row['customerName']?.toString() ?? '',
              row['hallName']?.toString() ?? '',
              row['status']?.toString() ?? '',
              '${row['totalPrice'] ?? 0}',
              _dateValue(row['createdAt']) == null
                  ? ''
                  : _formatDate(_dateValue(row['createdAt'])!),
            ])
        .toList();
    final summary = <String, dynamic>{
      'Total revenue': _formatCurrency(_received(data)),
      'Total bookings': data.bookings.length,
      'Customers (lifetime)': data.lifetimeCustomers,
      'New customers':
          data.users.where((row) => _role(row) == 'customer').length,
      'Wedding halls (lifetime)': data.lifetimeHalls,
      'New halls': data.halls.length,
      'Successful payments': data.payments.where(_isSuccessfulPayment).length,
      'Pending payments':
          data.payments
              .where((row) => _paymentStatus(row) == 'pending_verification')
              .length,
    };
    if (type == 'csv') {
      _exportService.exportCsv(
        fileName:
            'smart_wedding_hall_report_${DateTime.now().millisecondsSinceEpoch}.csv',
        headers: headers,
        rows: rows,
      );
    } else if (type == 'print') {
      await _exportService.printPdf(
        reportTitle: 'Smart Wedding Hall - Admin Reports',
        startLabel: _range == null ? 'All time' : _formatDate(_range!.start),
        endLabel: _range == null ? 'Present' : _formatDate(_range!.end),
        summary: summary,
        tableHeaders: headers,
        tableRows: rows,
      );
    } else {
      await _exportService.exportPdf(
        reportTitle: 'Smart Wedding Hall - Admin Reports',
        startLabel: _range == null ? 'All time' : _formatDate(_range!.start),
        endLabel: _range == null ? 'Present' : _formatDate(_range!.end),
        summary: summary,
        tableHeaders: headers,
        tableRows: rows,
      );
    }
  }
}

class _ReportData {
  const _ReportData({
    this.users = const [],
    this.halls = const [],
    this.bookings = const [],
    this.payments = const [],
    this.reviews = const [],
    this.lifetimeCustomers = 0,
    this.lifetimeHalls = 0,
  });
  final List<Map<String, dynamic>> users;
  final List<Map<String, dynamic>> halls;
  final List<Map<String, dynamic>> bookings;
  final List<Map<String, dynamic>> payments;
  final List<Map<String, dynamic>> reviews;
  final int lifetimeCustomers;
  final int lifetimeHalls;
}

class _Stat {
  const _Stat(this.title, this.value, this.icon, this.color);
  final String title;
  final String value;
  final IconData icon;
  final Color color;
}
