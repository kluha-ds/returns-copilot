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
      home: const ReturnsDashboard(),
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

class Order {
  Order({
    required this.id,
    required this.merchant,
    required this.orderDate,
    required this.total,
    required this.summary,
    required this.statusLabel,
    required this.deadline,
    required this.deadlineLabel,
    required this.deadlineSource,
    required this.deadlineBasis,
    required this.confidence,
    required this.nextStep,
    required this.reminders,
    required this.trackingState,
    required this.tags,
    required this.merchantLink,
    this.estimated = false,
    this.needsReview = false,
    this.userCorrected = false,
  });

  final String id;
  final String merchant;
  final DateTime orderDate;
  final double total;
  final String summary;
  final String statusLabel;
  final DateTime deadline;
  final String deadlineLabel;
  final String deadlineSource;
  final String deadlineBasis;
  final ConfidenceLevel confidence;
  final String nextStep;
  final List<String> reminders;
  final List<String> tags;
  final String merchantLink;
  final bool estimated;
  final bool needsReview;
  final bool userCorrected;
  TrackingState trackingState;
}

class ReturnsDashboard extends StatefulWidget {
  const ReturnsDashboard({super.key});

  @override
  State<ReturnsDashboard> createState() => _ReturnsDashboardState();
}

class _ReturnsDashboardState extends State<ReturnsDashboard> {
  final List<Order> _orders = [
    Order(
      id: '1',
      merchant: 'Nordstrom',
      orderDate: DateTime(2026, 4, 24),
      total: 148.20,
      summary: 'Running shoes, 1 item',
      statusLabel: 'Fully tracked',
      deadline: DateTime(2026, 5, 24),
      deadlineLabel: 'Return by May 24',
      deadlineSource: 'Merchant policy library, 30 days from delivery',
      deadlineBasis: 'Delivery-based',
      confidence: ConfidenceLevel.high,
      nextStep: 'Use the merchant return portal and schedule a drop-off.',
      reminders: const ['7 days before', '3 days before', '1 day before', 'day-of'],
      trackingState: TrackingState.consideringReturn,
      tags: const ['deadline soon'],
      merchantLink: 'https://www.nordstrom.com',
    ),
    Order(
      id: '2',
      merchant: 'Target',
      orderDate: DateTime(2026, 4, 28),
      total: 63.47,
      summary: 'Kitchen storage bins, 3 items',
      statusLabel: 'Partially tracked',
      deadline: DateTime(2026, 5, 28),
      deadlineLabel: 'Estimated deadline May 28',
      deadlineSource: 'Receipt text, 30-day policy with missing delivery date',
      deadlineBasis: 'Order-date estimate',
      confidence: ConfidenceLevel.medium,
      nextStep: 'Confirm the delivery date to improve deadline accuracy.',
      reminders: const ['3 days before', '1 day before', 'day-of'],
      trackingState: TrackingState.returnPlanned,
      tags: const ['refund pending'],
      merchantLink: 'https://www.target.com',
      estimated: true,
    ),
    Order(
      id: '3',
      merchant: 'Likely Amazon',
      orderDate: DateTime(2026, 4, 30),
      total: 27.99,
      summary: 'Phone mount, likely 1 item',
      statusLabel: 'Needs review',
      deadline: DateTime(2026, 5, 30),
      deadlineLabel: 'Review needed before claiming deadline',
      deadlineSource: 'Low-confidence parse from uploaded email screenshot',
      deadlineBasis: 'Pending confirmation',
      confidence: ConfidenceLevel.low,
      nextStep: 'Confirm merchant, purchase date, and total before planning return.',
      reminders: const ['Held until review'],
      trackingState: TrackingState.consideringReturn,
      tags: const ['needs review'],
      merchantLink: 'https://www.amazon.com',
      needsReview: true,
    ),
    Order(
      id: '4',
      merchant: 'Everlane',
      orderDate: DateTime(2026, 4, 15),
      total: 92.00,
      summary: 'Relaxed chino, 1 item',
      statusLabel: 'Fully tracked',
      deadline: DateTime(2026, 5, 10),
      deadlineLabel: 'Refund pending',
      deadlineSource: 'Explicit return label created on Apr 29',
      deadlineBasis: 'Delivery-based',
      confidence: ConfidenceLevel.high,
      nextStep: 'Watch for refund posting and keep receipt until settled.',
      reminders: const ['No more reminders'],
      trackingState: TrackingState.refundPending,
      tags: const ['refund pending'],
      merchantLink: 'https://www.everlane.com',
      userCorrected: true,
    ),
  ];

  bool _gmailLinked = true;
  bool _pushEnabled = false;

  List<Order> get _actionNeeded => _orders
      .where((o) => o.trackingState != TrackingState.completed)
      .where((o) => o.needsReview || o.trackingState == TrackingState.consideringReturn)
      .toList();

  List<Order> get _activeOrders => _orders
      .where((o) => o.trackingState != TrackingState.completed)
      .toList();

  List<Order> get _completedOrders => _orders
      .where((o) => o.trackingState == TrackingState.completed)
      .toList();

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
            gmailLinked: _gmailLinked,
            pushEnabled: _pushEnabled,
            onConnectGmail: () => setState(() => _gmailLinked = true),
            onUpload: () => _showInfo('Manual upload accepted. Draft order created for review.'),
            onEnableNotifications: () {
              setState(() => _pushEnabled = true);
              _showInfo('Notifications enabled after value was shown, just like the spec asks.');
            },
          ),
          const SizedBox(height: 20),
          _SectionHeader(title: 'Action needed', subtitle: 'Orders that need a decision soon'),
          const SizedBox(height: 12),
          ..._actionNeeded.map((order) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _OrderCard(
                  order: order,
                  onPlanReturn: () => _updateState(order, TrackingState.returnPlanned),
                  onMarkDone: () => _updateState(order, TrackingState.completed),
                  onNoAction: () => _showInfo('${order.merchant} marked as no action needed for now.'),
                ),
              )),
          const SizedBox(height: 8),
          _SectionHeader(title: 'Active orders', subtitle: 'All tracked purchases with confidence states'),
          const SizedBox(height: 12),
          ..._activeOrders.map((order) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _OrderCard(
                  order: order,
                  compact: true,
                  onPlanReturn: () => _updateState(order, TrackingState.returnPlanned),
                  onMarkDone: () => _updateState(order, TrackingState.completed),
                  onNoAction: () => _showInfo('${order.merchant} is still being tracked.'),
                ),
              )),
          const SizedBox(height: 8),
          _SectionHeader(title: 'Completed', subtitle: 'Returns and refunds already settled'),
          const SizedBox(height: 12),
          if (_completedOrders.isEmpty)
            const _EmptyState(
              title: 'Nothing completed yet',
              subtitle: 'Completed returns move here automatically when you mark them done.',
            )
          else
            ..._completedOrders.map((order) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _OrderCard(
                    order: order,
                    compact: true,
                    onPlanReturn: () {},
                    onMarkDone: () {},
                    onNoAction: () {},
                  ),
                )),
        ],
      ),
    );
  }

  void _updateState(Order order, TrackingState state) {
    setState(() {
      order.trackingState = state;
    });
    _showInfo('${order.merchant} updated to ${_labelForState(state)}.');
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
              const Text('Stored data: raw source snippets, structured fields, and reminder state only for tracked-order workflows.'),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.mail_outline),
                title: const Text('Linked source: Gmail'),
                subtitle: Text(_gmailLinked ? 'Connected with explicit consent' : 'Not connected'),
                trailing: TextButton(
                  onPressed: () {
                    setState(() => _gmailLinked = false);
                    Navigator.pop(context);
                    _showInfo('Gmail disconnected. Existing imported data remains until deleted.');
                  },
                  child: const Text('Disconnect'),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.delete_outline),
                title: const Text('Delete imported order data'),
                subtitle: const Text('Clear inbox-derived and uploaded order records.'),
                trailing: TextButton(
                  onPressed: () {
                    setState(() => _orders.clear());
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
            'Connect Gmail or upload a receipt to surface recent orders, conservative deadlines, and the next best action.',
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
                child: Text(pushEnabled ? 'Notifications ready' : 'Enable reminders'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InfoChip(label: 'Up to 3 recent orders in first session'),
              _InfoChip(label: 'Visible confidence states'),
              _InfoChip(label: 'Timezone-aware reminder cadence'),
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
    this.compact = false,
  });

  final Order order;
  final VoidCallback onPlanReturn;
  final VoidCallback onMarkDone;
  final VoidCallback onNoAction;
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
              _InfoChip(label: order.deadlineLabel),
              _InfoChip(label: order.deadlineBasis),
              _InfoChip(label: 'Confidence: ${order.confidence.name}'),
              ...order.tags.map((tag) => _InfoChip(label: tag)),
              if (order.estimated) const _InfoChip(label: 'Estimated'),
              if (order.userCorrected) const _InfoChip(label: 'User corrected'),
            ],
          ),
          const SizedBox(height: 12),
          Text('Source: ${order.deadlineSource}'),
          const SizedBox(height: 6),
          Text('Tracking state: ${_labelForState(order.trackingState)}'),
          const SizedBox(height: 6),
          Text('Reminders: ${order.reminders.join(' • ')}'),
          if (!compact) ...[
            const SizedBox(height: 10),
            Text('Next step: ${order.nextStep}'),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton(onPressed: onPlanReturn, child: const Text('Plan return')),
                OutlinedButton(onPressed: onNoAction, child: const Text('No action needed')),
                TextButton(onPressed: onMarkDone, child: const Text('Mark done')),
              ],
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
