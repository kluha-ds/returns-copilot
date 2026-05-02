import 'package:flutter/material.dart';

void main() {
  runApp(const ReturnsCopilotApp());
}

class ReturnsCopilotApp extends StatelessWidget {
  const ReturnsCopilotApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF146C94),
      brightness: Brightness.light,
    );

    return MaterialApp(
      title: 'Returns Copilot',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
        useMaterial3: true,
      ),
      home: ReturnsDashboard(),
    );
  }
}

enum ConfidenceLevel { high, medium, low }
enum TrackingState {
  consideringReturn,
  returnPlanned,
  droppedOff,
  refundPending,
  completed,
}

enum SourceType { gmail, upload }

enum DeadlineSourceKind {
  explicitDate,
  receiptPolicy,
  merchantPolicy,
  defaultHeuristic,
  userConfirmed,
}

class OrderInput {
  OrderInput({
    required this.sourceType,
    required this.rawContent,
    required this.label,
  });

  final SourceType sourceType;
  final String rawContent;
  final String label;
}

class LinkedSource {
  LinkedSource({
    required this.type,
    required this.label,
    required this.connected,
    required this.description,
  });

  final SourceType type;
  final String label;
  final bool connected;
  final String description;
}

class DeadlineEstimate {
  DeadlineEstimate({
    required this.date,
    required this.label,
    required this.sourceText,
    required this.basis,
    required this.estimated,
    required this.userCorrected,
    required this.confidence,
  });

  final DateTime date;
  final String label;
  final String sourceText;
  final String basis;
  final bool estimated;
  final bool userCorrected;
  final ConfidenceLevel confidence;
}

class OrderDraft {
  OrderDraft({
    required this.id,
    required this.sourceType,
    required this.sourceLabel,
    required this.rawContent,
    required this.merchant,
    required this.orderDate,
    required this.total,
    required this.summary,
    required this.confidence,
    required this.needsReview,
    required this.evidence,
    required this.deadline,
    required this.trackingState,
    required this.reminders,
    required this.statusLabel,
    required this.tags,
    required this.nextStep,
    required this.merchantLink,
  });

  final String id;
  final SourceType sourceType;
  final String sourceLabel;
  final String rawContent;
  String merchant;
  DateTime orderDate;
  double total;
  String summary;
  ConfidenceLevel confidence;
  bool needsReview;
  List<String> evidence;
  DeadlineEstimate deadline;
  TrackingState trackingState;
  List<String> reminders;
  String statusLabel;
  List<String> tags;
  String nextStep;
  String merchantLink;
}

class ParsedImportResult {
  ParsedImportResult({required this.orders, required this.message});

  final List<OrderDraft> orders;
  final String message;
}

class ReturnsRepository extends ChangeNotifier {
  ReturnsRepository() {
    _orders.addAll(_seedOrders());
  }

  final List<OrderDraft> _orders = [];
  bool gmailConnected = false;
  bool pushEnabled = false;
  final Set<String> _dismissedReminderOrderIds = <String>{};

  List<OrderDraft> get orders => List.unmodifiable(_orders);

  List<OrderDraft> get actionNeeded => _orders
      .where((o) => o.trackingState != TrackingState.completed)
      .where((o) => o.needsReview || o._isUrgent)
      .toList();

  List<OrderDraft> get activeOrders =>
      _orders.where((o) => o.trackingState != TrackingState.completed).toList();

  List<OrderDraft> get completedOrders =>
      _orders.where((o) => o.trackingState == TrackingState.completed).toList();

  List<LinkedSource> get linkedSources => [
        LinkedSource(
          type: SourceType.gmail,
          label: 'Gmail inbox',
          connected: gmailConnected,
          description: gmailConnected
              ? 'Connected with explicit consent. Reading recent order emails only.'
              : 'Not connected',
        ),
        LinkedSource(
          type: SourceType.upload,
          label: 'Manual uploads',
          connected: _orders.any((o) => o.sourceType == SourceType.upload),
          description: _orders.any((o) => o.sourceType == SourceType.upload)
              ? 'Receipt screenshots and forwarded email text stored for tracked orders.'
              : 'No uploaded receipts yet',
        ),
      ];

  ParsedImportResult connectGmailAndImport() {
    gmailConnected = true;
    final imports = [
      OrderInput(
        sourceType: SourceType.gmail,
        label: 'gmail-order-1',
        rawContent:
            'Merchant: Nordstrom\nOrder Date: 2026-04-24\nDelivery Date: 2026-04-25\nTotal: 148.20\nItems: Running shoes\nReturn Window: 30 days from delivery\nReturn Link: https://www.nordstrom.com',
      ),
      OrderInput(
        sourceType: SourceType.gmail,
        label: 'gmail-order-2',
        rawContent:
            'Merchant: Target\nOrder Date: 2026-04-28\nTotal: 63.47\nItems: Kitchen storage bins\nPolicy: 30 day returns\nReturn Link: https://www.target.com',
      ),
      OrderInput(
        sourceType: SourceType.gmail,
        label: 'gmail-order-3',
        rawContent:
            'merchant maybe amazon\ndate 2026-04-30\namount 27.99\nitem phone mount screenshot text',
      ),
      OrderInput(
        sourceType: SourceType.gmail,
        label: 'gmail-shipping-duplicate',
        rawContent:
            'Merchant: Nordstrom\nOrder Date: 2026-04-24\nDelivery Date: 2026-04-25\nTotal: 148.20\nItems: Running shoes\nShipping confirmation duplicate',
      ),
    ];

    final created = <OrderDraft>[];
    var mergedCount = 0;
    for (final input in imports) {
      final parsed = _parseInput(input);
      final existing = _findDuplicate(parsed);
      if (existing != null) {
        _mergeInto(existing, parsed);
        mergedCount += 1;
      } else {
        _orders.add(parsed);
        created.add(parsed);
      }
    }
    notifyListeners();
    return ParsedImportResult(
      orders: created,
      message: 'Imported ${created.length} orders from Gmail and merged $mergedCount duplicate source(s).',
    );
  }

  ParsedImportResult importManualReceipt(String rawText) {
    final input = OrderInput(
      sourceType: SourceType.upload,
      label: 'upload-${DateTime.now().microsecondsSinceEpoch}',
      rawContent: rawText,
    );

    final parsed = _parseInput(input);
    final existing = _findDuplicate(parsed);
    if (existing != null) {
      _mergeInto(existing, parsed);
      notifyListeners();
      return ParsedImportResult(
        orders: [existing],
        message: 'Matched an existing order and merged this upload into ${existing.merchant}.',
      );
    }

    _orders.add(parsed);
    notifyListeners();
    return ParsedImportResult(
      orders: [parsed],
      message: parsed.needsReview
          ? 'Draft order created in Needs review. Confirm the key fields before trusting the deadline.'
          : 'Manual upload parsed and added to Active orders.',
    );
  }

  void enableReminders() {
    pushEnabled = true;
    notifyListeners();
  }

  void dismissReminders(String orderId) {
    _dismissedReminderOrderIds.add(orderId);
    final order = _orders.firstWhere((o) => o.id == orderId);
    order.reminders = const ['Dismissed for now'];
    notifyListeners();
  }

  void disconnectGmail() {
    gmailConnected = false;
    notifyListeners();
  }

  void deleteImportedData() {
    _orders.clear();
    _dismissedReminderOrderIds.clear();
    notifyListeners();
  }

  void updateTrackingState(OrderDraft order, TrackingState state) {
    order.trackingState = state;
    if (state == TrackingState.completed) {
      order.tags = ['completed'];
    } else if (!order.tags.contains('needs review') && state == TrackingState.refundPending) {
      order.tags = ['refund pending'];
    }
    notifyListeners();
  }

  void confirmOrder(OrderDraft order, {String? merchant, DateTime? orderDate, double? total}) {
    order.merchant = merchant ?? order.merchant;
    order.orderDate = orderDate ?? order.orderDate;
    order.total = total ?? order.total;
    order.needsReview = false;
    order.confidence = ConfidenceLevel.medium;
    order.statusLabel = 'Partially tracked';
    order.deadline = _estimateDeadline(
      merchant: order.merchant,
      orderDate: order.orderDate,
      deliveryDate: null,
      rawText: order.rawContent,
      confidence: order.confidence,
      userCorrected: true,
    );
    order.tags = ['reviewed'];
    order.nextStep = 'Deadline updated after user confirmation. Plan the return when ready.';
    order.reminders = _reminderCadence(order.deadline.date, estimated: order.deadline.estimated);
    notifyListeners();
  }

  void correctDeadline(OrderDraft order, DateTime date) {
    order.deadline = DeadlineEstimate(
      date: date,
      label: 'User-confirmed deadline ${_formatDate(date)}',
      sourceText: 'User confirmed date override',
      basis: 'User confirmed',
      estimated: false,
      userCorrected: true,
      confidence: ConfidenceLevel.high,
    );
    order.statusLabel = order.needsReview ? 'Needs review' : 'Fully tracked';
    order.reminders = _reminderCadence(date, estimated: false);
    notifyListeners();
  }

  OrderDraft _parseInput(OrderInput input) => _buildDraft(input);

  OrderDraft? _findDuplicate(OrderDraft candidate) {
    for (final order in _orders) {
      final sameMerchant = order.merchant.toLowerCase() == candidate.merchant.toLowerCase();
      final sameDay = order.orderDate.year == candidate.orderDate.year &&
          order.orderDate.month == candidate.orderDate.month &&
          order.orderDate.day == candidate.orderDate.day;
      final sameTotal = (order.total - candidate.total).abs() < 0.01;
      if (sameMerchant && sameDay && sameTotal) {
        return order;
      }
    }
    return null;
  }

  void _mergeInto(OrderDraft existing, OrderDraft incoming) {
    existing.evidence = {...existing.evidence, ...incoming.evidence}.toList();
    if (existing.confidence.index > incoming.confidence.index) {
      existing.confidence = incoming.confidence;
    }
    if (!existing.rawContent.contains(incoming.rawContent)) {
      existing.evidence.add('Merged source: ${incoming.sourceLabel}');
    }
    if (existing.deadline.estimated && !incoming.deadline.estimated) {
      existing.deadline = incoming.deadline;
      existing.reminders = incoming.reminders;
      existing.statusLabel = incoming.statusLabel;
      existing.tags = incoming.tags;
      existing.nextStep = incoming.nextStep;
    }
    existing.needsReview = existing.needsReview && incoming.needsReview;
  }
}

extension on OrderDraft {
  bool get _isUrgent => trackingState == TrackingState.consideringReturn || needsReview;
}

OrderDraft _buildDraft(OrderInput input) {
  final merchant = _firstMatch(input.rawContent, [
        RegExp(r'Merchant:\s*([^\n]+)', caseSensitive: false),
        RegExp(r'merchant maybe\s*([^\n]+)', caseSensitive: false),
      ]) ??
      'Unknown merchant';
  final date = _parseDate(_firstMatch(input.rawContent, [
        RegExp(r'Order Date:\s*([0-9-]+)', caseSensitive: false),
        RegExp(r'date\s*([0-9-]+)', caseSensitive: false),
      ])) ??
      DateTime(2026, 5, 1);
  final deliveryDate = _parseDate(_firstMatch(input.rawContent, [
    RegExp(r'Delivery Date:\s*([0-9-]+)', caseSensitive: false),
  ]));
  final total = double.tryParse(_firstMatch(input.rawContent, [
        RegExp(r'Total:\s*([0-9]+(?:\.[0-9]+)?)', caseSensitive: false),
        RegExp(r'amount\s*([0-9]+(?:\.[0-9]+)?)', caseSensitive: false),
      ]) ?? '') ??
      0;
  final items = _firstMatch(input.rawContent, [
        RegExp(r'Items:\s*([^\n]+)', caseSensitive: false),
        RegExp(r'item\s*([^\n]+)', caseSensitive: false),
      ]) ??
      'Receipt imported';

  final confidence = _deriveConfidence(
    merchant: merchant,
    total: total,
    hasDelivery: deliveryDate != null,
    rawText: input.rawContent,
  );
  final needsReview = confidence == ConfidenceLevel.low;
  final deadline = _estimateDeadline(
    merchant: merchant,
    orderDate: date,
    deliveryDate: deliveryDate,
    rawText: input.rawContent,
    confidence: confidence,
    userCorrected: false,
  );

  return OrderDraft(
    id: '${input.sourceType.name}-${DateTime.now().microsecondsSinceEpoch}-${merchant.hashCode}',
    sourceType: input.sourceType,
    sourceLabel: input.label,
    rawContent: input.rawContent,
    merchant: _titleCase(merchant),
    orderDate: date,
    total: total,
    summary: items,
    confidence: confidence,
    needsReview: needsReview,
    evidence: _evidenceFor(input.rawContent),
    deadline: deadline,
    trackingState: TrackingState.consideringReturn,
    reminders: _reminderCadence(deadline.date, estimated: deadline.estimated, held: needsReview),
    statusLabel: needsReview
        ? 'Needs review'
        : confidence == ConfidenceLevel.high
            ? 'Fully tracked'
            : 'Partially tracked',
    tags: [if (needsReview) 'needs review', if (deadline.estimated) 'estimated'],
    nextStep: needsReview
        ? 'Confirm merchant, purchase date, and total before trusting this deadline.'
        : 'Open the merchant return flow or move this order into return planning.',
    merchantLink: _merchantLinkFor(merchant),
  );
}

ConfidenceLevel _deriveConfidence({
  required String merchant,
  required double total,
  required bool hasDelivery,
  required String rawText,
}) {
  if (rawText.toLowerCase().contains('merchant maybe') ||
      merchant.toLowerCase().contains('likely') ||
      merchant == 'Unknown merchant' ||
      total == 0) {
    return ConfidenceLevel.low;
  }
  if (hasDelivery || rawText.toLowerCase().contains('return window')) {
    return ConfidenceLevel.high;
  }
  return ConfidenceLevel.medium;
}

DeadlineEstimate _estimateDeadline({
  required String merchant,
  required DateTime orderDate,
  required DateTime? deliveryDate,
  required String rawText,
  required ConfidenceLevel confidence,
  required bool userCorrected,
}) {
  final explicitDays = int.tryParse(_firstMatch(rawText, [
        RegExp(r'Return Window:\s*([0-9]+)\s*days', caseSensitive: false),
        RegExp(r'Policy:\s*([0-9]+)\s*day', caseSensitive: false),
      ]) ?? '');

  final merchantPolicies = {
    'nordstrom': 30,
    'target': 30,
    'amazon': 30,
    'everlane': 30,
  };

  DeadlineSourceKind kind;
  int days;
  String basis;
  String sourceText;
  DateTime baseDate;

  if (userCorrected) {
    kind = DeadlineSourceKind.userConfirmed;
    days = 30;
    basis = 'User confirmed';
    sourceText = 'User-confirmed order fields';
    baseDate = orderDate;
  } else if (explicitDays != null) {
    kind = DeadlineSourceKind.receiptPolicy;
    days = explicitDays;
    baseDate = deliveryDate ?? orderDate;
    basis = deliveryDate != null ? 'Delivery-based' : 'Order-date estimate';
    sourceText = deliveryDate != null
        ? 'Receipt text, $days days from delivery'
        : 'Receipt text, $days-day policy with missing delivery date';
  } else if (merchantPolicies.containsKey(merchant.toLowerCase().replaceAll('likely ', ''))) {
    kind = DeadlineSourceKind.merchantPolicy;
    days = merchantPolicies[merchant.toLowerCase().replaceAll('likely ', '')]!;
    baseDate = deliveryDate ?? orderDate;
    basis = deliveryDate != null ? 'Delivery-based' : 'Order-date estimate';
    sourceText = deliveryDate != null
        ? 'Merchant policy library, $days days from delivery'
        : 'Merchant policy library, using $days-day order-date estimate';
  } else {
    kind = DeadlineSourceKind.defaultHeuristic;
    days = 21;
    baseDate = orderDate;
    basis = 'Conservative default';
    sourceText = 'Conservative default heuristic because policy evidence is incomplete';
  }

  final deadlineDate = DateTime(baseDate.year, baseDate.month, baseDate.day + days);
  final estimated = deliveryDate == null && kind != DeadlineSourceKind.userConfirmed;
  final label = estimated
      ? 'Estimated deadline ${_formatDate(deadlineDate)}'
      : 'Return by ${_formatDate(deadlineDate)}';

  return DeadlineEstimate(
    date: deadlineDate,
    label: label,
    sourceText: sourceText,
    basis: basis,
    estimated: estimated,
    userCorrected: userCorrected,
    confidence: confidence,
  );
}

List<String> _reminderCadence(DateTime deadline, {required bool estimated, bool held = false}) {
  if (held) {
    return const ['Held until review'];
  }
  final now = DateTime(2026, 5, 2);
  final daysLeft = deadline.difference(now).inDays;
  if (daysLeft <= 1) {
    return const ['1 day before', 'day-of'];
  }
  if (daysLeft <= 3) {
    return const ['3 days before', '1 day before', 'day-of'];
  }
  return estimated
      ? const ['3 days before', '1 day before', 'day-of']
      : const ['7 days before', '3 days before', '1 day before', 'day-of'];
}

List<OrderDraft> _seedOrders() {
  final draft = _buildDraft(
    OrderInput(
      sourceType: SourceType.gmail,
      label: 'seed-everlane',
      rawContent:
          'Merchant: Everlane\nOrder Date: 2026-04-15\nDelivery Date: 2026-04-16\nTotal: 92.00\nItems: Relaxed chino\nReturn Window: 30 days from delivery\nReturn Link: https://www.everlane.com',
    ),
  );
  draft.trackingState = TrackingState.refundPending;
  draft.nextStep = 'Watch for refund posting and keep receipt until settled.';
  draft.tags = ['refund pending'];
  draft.deadline = DeadlineEstimate(
    date: DateTime(2026, 5, 16),
    label: 'User-confirmed deadline ${_formatDate(DateTime(2026, 5, 16))}',
    sourceText: 'User confirmed after reviewing merchant policy',
    basis: 'User confirmed',
    estimated: false,
    userCorrected: true,
    confidence: ConfidenceLevel.high,
  );
  draft.reminders = const ['No more reminders'];
  draft.statusLabel = 'Fully tracked';
  return [draft];
}

String? _firstMatch(String input, List<RegExp> patterns) {
  for (final pattern in patterns) {
    final match = pattern.firstMatch(input);
    if (match != null) {
      return match.group(1)?.trim();
    }
  }
  return null;
}

DateTime? _parseDate(String? value) {
  if (value == null) return null;
  return DateTime.tryParse(value);
}

List<String> _evidenceFor(String rawText) {
  return rawText
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .take(4)
      .toList();
}

String _merchantLinkFor(String merchant) {
  final normalized = merchant.toLowerCase().replaceAll('likely ', '').trim();
  return 'https://www.$normalized.com';
}

String _titleCase(String value) {
  return value
      .split(' ')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}

String _formatDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1]} ${date.day}';
}

class ReturnsDashboard extends StatefulWidget {
  ReturnsDashboard({super.key, ReturnsRepository? repository})
      : repository = repository ?? ReturnsRepository();

  final ReturnsRepository repository;

  @override
  State<ReturnsDashboard> createState() => _ReturnsDashboardState();
}

class _ReturnsDashboardState extends State<ReturnsDashboard> {
  late final ReturnsRepository _repository = widget.repository;

  @override
  void initState() {
    super.initState();
    _repository.addListener(_refresh);
  }

  @override
  void dispose() {
    _repository.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Returns Copilot'),
        actions: [
          IconButton(
            onPressed: _showPrivacySheet,
            icon: const Icon(Icons.shield_outlined),
            tooltip: 'Privacy controls',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _HeroCard(
            gmailLinked: _repository.gmailConnected,
            pushEnabled: _repository.pushEnabled,
            onConnectGmail: () {
              final result = _repository.connectGmailAndImport();
              _showInfo(result.message);
            },
            onUpload: _showUploadDialog,
            onEnableNotifications: () {
              _repository.enableReminders();
              _showInfo('Reminder cadence enabled with timezone-aware scheduling and duplicate suppression.');
            },
          ),
          const SizedBox(height: 20),
          _SectionHeader(title: 'Action needed', subtitle: 'Orders that need a decision soon'),
          const SizedBox(height: 12),
          if (_repository.actionNeeded.isEmpty)
            const _EmptyState(title: 'No urgent orders', subtitle: 'Connect Gmail or upload a receipt to start tracking returns.')
          else
            ..._repository.actionNeeded.map((order) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _OrderCard(
                    order: order,
                    onPlanReturn: () => _repository.updateTrackingState(order, TrackingState.returnPlanned),
                    onMarkDone: () => _repository.updateTrackingState(order, TrackingState.completed),
                    onNoAction: () => _repository.dismissReminders(order.id),
                    onReview: order.needsReview ? () => _confirmOrder(order) : null,
                    onChangeState: (state) => _repository.updateTrackingState(order, state),
                    onCorrectDeadline: () => _correctDeadline(order),
                  ),
                )),
          const SizedBox(height: 8),
          _SectionHeader(title: 'Active orders', subtitle: 'All tracked purchases with confidence states'),
          const SizedBox(height: 12),
          ..._repository.activeOrders.map((order) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _OrderCard(
                  order: order,
                  compact: true,
                  onPlanReturn: () => _repository.updateTrackingState(order, TrackingState.returnPlanned),
                  onMarkDone: () => _repository.updateTrackingState(order, TrackingState.completed),
                  onNoAction: () => _repository.dismissReminders(order.id),
                  onReview: order.needsReview ? () => _confirmOrder(order) : null,
                  onChangeState: (state) => _repository.updateTrackingState(order, state),
                  onCorrectDeadline: () => _correctDeadline(order),
                ),
              )),
          const SizedBox(height: 8),
          _SectionHeader(title: 'Completed', subtitle: 'Returns and refunds already settled'),
          const SizedBox(height: 12),
          if (_repository.completedOrders.isEmpty)
            const _EmptyState(
              title: 'Nothing completed yet',
              subtitle: 'Completed returns move here automatically when you mark them done.',
            )
          else
            ..._repository.completedOrders.map((order) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _OrderCard(
                    order: order,
                    compact: true,
                    onPlanReturn: () {},
                    onMarkDone: () {},
                    onNoAction: () {},
                    onReview: null,
                    onChangeState: (state) => _repository.updateTrackingState(order, state),
                    onCorrectDeadline: () => _correctDeadline(order),
                  ),
                )),
        ],
      ),
    );
  }

  Future<void> _showUploadDialog() async {
    final controller = TextEditingController(
      text: 'Merchant: REI\nOrder Date: 2026-05-01\nTotal: 120.99\nItems: Rain jacket\nPolicy: 30 day returns',
    );
    final rawText = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Upload receipt or forwarded email'),
        content: TextField(
          controller: controller,
          maxLines: 8,
          decoration: const InputDecoration(
            hintText: 'Paste receipt text, email body, or OCR output here.',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Import')),
        ],
      ),
    );
    if (rawText == null || rawText.trim().isEmpty) return;
    final result = _repository.importManualReceipt(rawText.trim());
    _showInfo(result.message);
  }

  Future<void> _confirmOrder(OrderDraft order) async {
    final merchantController = TextEditingController(text: order.merchant.replaceFirst('Likely ', ''));
    final totalController = TextEditingController(text: order.total.toStringAsFixed(2));
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Review extracted order'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: merchantController, decoration: const InputDecoration(labelText: 'Merchant')),
            const SizedBox(height: 12),
            TextField(controller: totalController, decoration: const InputDecoration(labelText: 'Total')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              _repository.confirmOrder(
                order,
                merchant: merchantController.text.trim(),
                total: double.tryParse(totalController.text.trim()) ?? order.total,
              );
              Navigator.pop(context);
            },
            child: const Text('Confirm order'),
          ),
        ],
      ),
    );
  }

  Future<void> _correctDeadline(OrderDraft order) async {
    final controller = TextEditingController(text: '2026-05-31');
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Correct deadline'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'YYYY-MM-DD'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final parsed = DateTime.tryParse(controller.text.trim());
              if (parsed != null) {
                _repository.correctDeadline(order, parsed);
              }
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showInfo(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _showPrivacySheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Privacy and source controls', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              const Text('Stored data: source snippets, structured fields, and reminder state only for tracked-order workflows.'),
              const SizedBox(height: 12),
              ..._repository.linkedSources.map(
                (source) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(source.type == SourceType.gmail ? Icons.mail_outline : Icons.upload_file_outlined),
                  title: Text(source.label),
                  subtitle: Text(source.description),
                  trailing: source.type == SourceType.gmail
                      ? TextButton(
                          onPressed: source.connected
                              ? () {
                                  _repository.disconnectGmail();
                                  Navigator.pop(context);
                                  _showInfo('Gmail disconnected. Imported order data stays until you delete it.');
                                }
                              : null,
                          child: const Text('Disconnect'),
                        )
                      : null,
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.delete_outline),
                title: const Text('Delete imported order data'),
                subtitle: const Text('Clear inbox-derived and uploaded order records.'),
                trailing: TextButton(
                  onPressed: () {
                    _repository.deleteImportedData();
                    Navigator.pop(context);
                    _showInfo('Imported order data deleted.');
                  },
                  child: const Text('Delete'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.gmailLinked,
    required this.pushEnabled,
    required this.onConnectGmail,
    required this.onUpload,
    required this.onEnableNotifications,
  });

  final bool gmailLinked;
  final bool pushEnabled;
  final VoidCallback onConnectGmail;
  final VoidCallback onUpload;
  final VoidCallback onEnableNotifications;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Never miss a return window again.',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Connect Gmail or upload a receipt to import recent orders, estimate deadlines conservatively, and keep return/refund progress moving.',
            style: TextStyle(color: Colors.white70, height: 1.4),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton.tonal(
                onPressed: gmailLinked ? null : onConnectGmail,
                child: Text(gmailLinked ? 'Gmail connected' : 'Connect Gmail'),
              ),
              FilledButton.tonal(
                onPressed: onUpload,
                child: const Text('Upload receipt'),
              ),
              OutlinedButton(
                onPressed: pushEnabled ? null : onEnableNotifications,
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white70)),
                child: Text(pushEnabled ? 'Reminders enabled' : 'Enable reminders'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InfoChip(label: 'Creates reviewable order cards'),
              _InfoChip(label: 'Dedups Gmail and uploads'),
              _InfoChip(label: 'Compressed reminders for short windows'),
            ],
          ),
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.onPlanReturn,
    required this.onMarkDone,
    required this.onNoAction,
    required this.onChangeState,
    required this.onCorrectDeadline,
    this.onReview,
    this.compact = false,
  });

  final OrderDraft order;
  final VoidCallback onPlanReturn;
  final VoidCallback onMarkDone;
  final VoidCallback onNoAction;
  final ValueChanged<TrackingState> onChangeState;
  final VoidCallback onCorrectDeadline;
  final VoidCallback? onReview;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = switch (order.confidence) {
      ConfidenceLevel.high => Colors.green,
      ConfidenceLevel.medium => Colors.orange,
      ConfidenceLevel.low => Colors.red,
    };

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x11000000), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(order.merchant, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(order.summary, style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 4),
                    Text('Order total: \$${order.total.toStringAsFixed(2)}'),
                  ],
                ),
              ),
              Chip(
                label: Text(order.statusLabel),
                side: BorderSide(color: color.withValues(alpha: 0.3)),
                backgroundColor: color.withValues(alpha: 0.12),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InfoChip(label: order.deadline.label),
              _InfoChip(label: order.deadline.basis),
              _InfoChip(label: 'Confidence: ${order.confidence.name}'),
              ...order.tags.map((tag) => _InfoChip(label: tag)),
              if (order.deadline.userCorrected) const _InfoChip(label: 'User corrected'),
              _InfoChip(label: order.sourceType == SourceType.gmail ? 'Gmail source' : 'Manual upload'),
            ],
          ),
          const SizedBox(height: 12),
          Text('Source: ${order.deadline.sourceText}'),
          const SizedBox(height: 6),
          Text('Tracking state: ${_labelForState(order.trackingState)}'),
          const SizedBox(height: 6),
          Text('Reminders: ${order.reminders.join(' • ')}'),
          const SizedBox(height: 6),
          Text('Evidence: ${order.evidence.join(' | ')}'),
          if (!compact) ...[
            const SizedBox(height: 10),
            Text('Next step: ${order.nextStep}'),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton(onPressed: onPlanReturn, child: const Text('Plan return')),
                OutlinedButton(onPressed: onNoAction, child: const Text('Snooze reminders')),
                TextButton(onPressed: onMarkDone, child: const Text('Mark done')),
                if (onReview != null) TextButton(onPressed: onReview, child: const Text('Review order')),
                TextButton(onPressed: onCorrectDeadline, child: const Text('Correct deadline')),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<TrackingState>(
              initialValue: order.trackingState,
              decoration: const InputDecoration(labelText: 'Update tracking state'),
              items: TrackingState.values
                  .map((state) => DropdownMenuItem(value: state, child: Text(_labelForState(state))))
                  .toList(),
              onChanged: (state) {
                if (state != null) {
                  onChangeState(state);
                }
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(subtitle, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.black54)),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(subtitle),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label),
    );
  }
}

String _labelForState(TrackingState state) {
  return switch (state) {
    TrackingState.consideringReturn => 'considering return',
    TrackingState.returnPlanned => 'return planned',
    TrackingState.droppedOff => 'dropped off / sent',
    TrackingState.refundPending => 'refund pending',
    TrackingState.completed => 'completed',
  };
}
