import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/error_messages.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/widgets/submit_mixin.dart';
import '../../catalog/application/catalog_providers.dart';
import '../../catalog/data/catalog_models.dart';
import '../../lawyers/presentation/widgets/lawyer_widgets.dart';
import '../application/lawyer_providers.dart';
import '../data/lawyer_account_models.dart';
import '../data/lawyer_repository.dart';
import 'widgets/lawyer_ui.dart';

/// Rupees typed by the lawyer → paise, or null.
int? _paise(String rupees) {
  final v = double.tryParse(rupees.trim());
  if (v == null || v <= 0) return null;
  return (v * 100).round();
}

String _rupees(int paise) =>
    paise % 100 == 0 ? '${paise ~/ 100}' : (paise / 100).toStringAsFixed(2);

/// Server breakdown of a fee: what the client pays and the lawyer earns.
class PriceBreakdownView extends StatelessWidget {
  const PriceBreakdownView({super.key, required this.price, this.compact = false});

  final LawyerPrice price;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    if (compact) {
      return Text(
        'Client pays ${Fmt.money(price.total)} · You earn ${Fmt.money(price.lawyerEarnings)}',
        style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
      );
    }
    Widget row(String l, int v, {bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(l, style: strong ? text.titleSmall : text.bodyMedium)),
          Text(Fmt.money(v), style: strong ? text.titleSmall : text.bodyMedium),
        ],
      ),
    );
    return Container(
      key: const Key('pricePreview'),
      padding: const EdgeInsets.all(Gaps.md - 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppTheme.radius),
      ),
      child: Column(
        children: [
          row('Client pays', price.total, strong: true),
          if (price.platformFee > 0) row('  incl. convenience fee', price.platformFee),
          if (price.tax > 0) row('  incl. GST', price.tax),
          const Divider(height: Gaps.md),
          row('Your fee', price.consultationFee),
          row('Platform commission (${price.commissionPercent})', -price.commission),
          row('You earn', price.lawyerEarnings, strong: true),
        ],
      ),
    );
  }
}

/// The lawyer's services.
class LawyerServicesScreen extends ConsumerWidget {
  const LawyerServicesScreen({super.key});

  Future<void> _toggle(BuildContext context, WidgetRef ref, OwnService s, bool active) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(lawyerRepositoryProvider).updateService(s.id, {'is_active': active});
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(describeError(e).message)));
    }
    ref
      ..invalidate(ownServicesProvider)
      ..invalidate(onboardingProvider);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, OwnService s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove this service?'),
        content: Text(
          '"${s.title}" will no longer be offered. Existing bookings are not affected.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(110, 44)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(lawyerRepositoryProvider).deleteService(s.id);
      messenger.showSnackBar(const SnackBar(content: Text('Service removed')));
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(describeError(e).message)));
    }
    ref
      ..invalidate(ownServicesProvider)
      ..invalidate(onboardingProvider);
  }

  void _edit(BuildContext context, {OwnService? service}) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => ServiceEditorScreen(service: service)));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.watch(ownServicesProvider);
    final onboarding = ref.watch(onboardingProvider).value;
    final step = onboarding?.stateOf(OnboardingStep.services);
    final editable = step?.editable ?? true;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Services')),
      floatingActionButton: editable
          ? FloatingActionButton.extended(
              key: const Key('addService'),
              onPressed: () => _edit(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add service'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(ownServicesProvider.future),
        child: AsyncView(
          value: services,
          onRetry: () => ref.invalidate(ownServicesProvider),
          data: (list) => ListView(
            padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.md, Gaps.md, 96),
            children: [
              ContentWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (onboarding != null)
                      EditLockBanner(state: step, status: onboarding.verificationStatus),
                    if (list.isEmpty)
                      const EmptyState(
                        icon: Icons.work_outline_rounded,
                        title: 'No services yet',
                        message:
                            'Add the consultations you offer. Each one has a type, a length and '
                            'your fee.',
                      )
                    else
                      for (final s in list)
                        Card(
                          key: ValueKey('own-service-${s.id}'),
                          margin: const EdgeInsets.only(bottom: Gaps.sm),
                          child: Padding(
                            padding: const EdgeInsets.all(Gaps.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(modeIcon(s.mode)),
                                    const SizedBox(width: Gaps.sm + 4),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(s.title, style: text.titleMedium),
                                          Text(
                                            '${s.mode.label} · ${Fmt.duration(s.durationMinutes)}'
                                            ' · fee ${Fmt.money(s.price.amount)}',
                                            style: text.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Switch(
                                      key: ValueKey('active-${s.id}'),
                                      value: s.isActive,
                                      onChanged: editable
                                          ? (v) => _toggle(context, ref, s, v)
                                          : null,
                                    ),
                                  ],
                                ),
                                if (s.pricing != null) ...[
                                  const SizedBox(height: Gaps.xs),
                                  PriceBreakdownView(price: s.pricing!, compact: true),
                                ],
                                if (!s.isActive)
                                  Text(
                                    'Not offered to clients',
                                    style: text.labelSmall?.copyWith(
                                      color: Theme.of(context).colorScheme.error,
                                    ),
                                  ),
                                if (editable)
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      TextButton(
                                        onPressed: () => _delete(context, ref, s),
                                        child: const Text('Remove'),
                                      ),
                                      TextButton(
                                        onPressed: () => _edit(context, service: s),
                                        child: const Text('Edit'),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Adds or edits a service. The fee range, modes and durations come from
/// the admin-configured template; the price preview from the server.
class ServiceEditorScreen extends ConsumerStatefulWidget {
  const ServiceEditorScreen({super.key, this.service});

  /// The service to edit, or null to add one.
  final OwnService? service;

  @override
  ConsumerState<ServiceEditorScreen> createState() => _ServiceEditorScreenState();
}

class _ServiceEditorScreenState extends ConsumerState<ServiceEditorScreen> with SubmitMixin {
  final _form = GlobalKey<FormState>();
  late String? _templateId = widget.service?.legalServiceId;
  late ConsultationMode? _mode = widget.service?.mode;
  late int? _duration = widget.service?.durationMinutes;
  late final _fee = TextEditingController(
    text: widget.service == null ? '' : _rupees(widget.service!.price.amount),
  );
  late final _title = TextEditingController(text: widget.service?.title);
  late final _description = TextEditingController(text: widget.service?.description);
  late bool _active = widget.service?.isActive ?? true;
  LawyerPrice? _preview;
  String? _previewError;
  Timer? _debounce;

  bool get _editing => widget.service != null;

  @override
  void initState() {
    super.initState();
    if (_fee.text.isNotEmpty) _schedulePreview();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _fee.dispose();
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  void _schedulePreview() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), _loadPreview);
  }

  Future<void> _loadPreview() async {
    final amount = _paise(_fee.text);
    if (amount == null) {
      setState(() => _preview = null);
      return;
    }
    try {
      final p = await ref
          .read(lawyerRepositoryProvider)
          .previewPrice(amount, legalServiceId: _templateId);
      if (mounted) {
        setState(() {
          _preview = p;
          _previewError = null;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _preview = null;
          _previewError =
              describeError(e).fieldErrors.values.firstOrNull ?? describeError(e).message;
        });
      }
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final repo = ref.read(lawyerRepositoryProvider);
    final fee = _paise(_fee.text)!;
    final ok = await submit(() async {
      if (_editing) {
        final s = widget.service!;
        await repo.updateService(s.id, {
          if (_title.text.trim() != s.title) 'title': _title.text.trim(),
          if ((_description.text.trim()) != (s.description ?? ''))
            'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
          if (_mode != s.mode) 'mode': _mode!.wire,
          if (_duration != s.durationMinutes) 'duration_minutes': _duration,
          if (fee != s.price.amount) 'price_amount': fee,
          if (_active != s.isActive) 'is_active': _active,
        });
      } else {
        await repo.addService(
          legalServiceId: _templateId!,
          mode: _mode!,
          durationMinutes: _duration!,
          priceAmount: fee,
          title: _title.text,
          description: _description.text,
          isActive: _active,
        );
      }
    });
    ref
      ..invalidate(ownServicesProvider)
      ..invalidate(onboardingProvider);
    if (ok && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_editing ? 'Service updated' : 'Service added')));
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final templates = ref.watch(servicesProvider(null));
    final profile = ref.watch(ownProfileProvider).value;
    final text = Theme.of(context).textTheme;
    final template = templates.value?.where((t) => t.id == _templateId).firstOrNull;
    final modes = [
      for (final m in template?.allowedModes ?? const <ConsultationMode>[])
        if (profile == null || profile.consultationModes.contains(m)) m,
    ];

    return LawyerFormScaffold(
      title: _editing ? 'Edit service' : 'Add service',
      formKey: _form,
      saving: submitting,
      failure: failure,
      onSave: _save,
      saveLabel: _editing ? 'Save changes' : 'Add service',
      children: [
        if (!_editing)
          AsyncView(
            inline: true,
            value: templates,
            onRetry: () => ref.invalidate(servicesProvider(null)),
            data: (list) => DropdownButtonFormField<String>(
              key: const Key('template'),
              initialValue: _templateId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Service'),
              items: [
                for (final t in list)
                  DropdownMenuItem(
                    value: t.id,
                    child: Text(t.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() {
                _templateId = v;
                _mode = null;
                _duration = null;
                _schedulePreview();
              }),
              validator: (v) => v == null ? 'Choose a service.' : null,
            ),
          )
        else
          Text(widget.service!.templateName, style: text.titleMedium),
        if (template != null) ...[
          const SizedBox(height: Gaps.sm),
          Text(
            'Fee between ${template.minPrice.formatted} and ${template.maxPrice.formatted}.',
            style: text.bodySmall,
          ),
        ],
        const SizedBox(height: Gaps.lg),
        Text('Consultation type', style: text.titleSmall),
        const SizedBox(height: Gaps.sm),
        if (template != null && modes.isEmpty)
          const MessageBanner(
            tone: BannerTone.info,
            title: 'No matching consultation type',
            message: 'Turn on a consultation type this service allows in your profile first.',
          ),
        Wrap(
          spacing: Gaps.sm,
          runSpacing: Gaps.sm,
          children: [
            for (final m in template == null && _mode != null ? [_mode!] : modes)
              ChoiceChip(
                key: ValueKey('svc-mode-${m.wire}'),
                avatar: Icon(modeIcon(m), size: 18),
                label: Text(m.label),
                selected: _mode == m,
                onSelected: (_) => setState(() => _mode = m),
              ),
          ],
        ),
        const SizedBox(height: Gaps.lg),
        Text('Length', style: text.titleSmall),
        const SizedBox(height: Gaps.sm),
        Wrap(
          spacing: Gaps.sm,
          runSpacing: Gaps.sm,
          children: [
            for (final d in template?.allowedDurations ?? [?_duration])
              ChoiceChip(
                key: ValueKey('svc-duration-$d'),
                label: Text(Fmt.duration(d)),
                selected: _duration == d,
                onSelected: (_) => setState(() => _duration = d),
              ),
          ],
        ),
        FormField<void>(
          validator: (_) =>
              _mode == null || _duration == null ? 'Choose a type and a length.' : null,
          builder: (f) => f.hasError
              ? Text(f.errorText!, style: TextStyle(color: Theme.of(context).colorScheme.error))
              : const SizedBox.shrink(),
        ),
        const SizedBox(height: Gaps.lg),
        TextFormField(
          key: const Key('serviceFee'),
          controller: _fee,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          decoration: InputDecoration(
            labelText: 'Your consultation fee',
            prefixText: '₹ ',
            errorText: fieldError('price_amount') ?? _previewError,
          ),
          onChanged: (_) => _schedulePreview(),
          validator: (v) => _paise(v ?? '') == null ? 'Enter your fee.' : null,
        ),
        if (_preview != null) ...[
          const SizedBox(height: Gaps.sm),
          PriceBreakdownView(price: _preview!),
        ],
        const SizedBox(height: Gaps.lg),
        TextFormField(
          controller: _title,
          maxLength: 120,
          decoration: const InputDecoration(labelText: 'Title (optional)'),
        ),
        TextFormField(
          controller: _description,
          maxLength: 2000,
          minLines: 2,
          maxLines: 5,
          decoration: const InputDecoration(labelText: 'Description (optional)'),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _active,
          title: const Text('Offer to clients'),
          subtitle: const Text('Turn off to save the service without offering it yet.'),
          onChanged: (v) => setState(() => _active = v),
        ),
      ],
    );
  }
}

/// Sets the fees of all services at once, with the server's breakdown.
class LawyerPricingScreen extends ConsumerStatefulWidget {
  const LawyerPricingScreen({super.key});

  @override
  ConsumerState<LawyerPricingScreen> createState() => _LawyerPricingScreenState();
}

class _LawyerPricingScreenState extends ConsumerState<LawyerPricingScreen> with SubmitMixin {
  final _fees = <String, TextEditingController>{};

  @override
  void dispose() {
    for (final c in _fees.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controller(OwnService s) =>
      _fees.putIfAbsent(s.id, () => TextEditingController(text: _rupees(s.price.amount)));

  Future<void> _save(List<OwnService> services) async {
    final changes = <String, int>{};
    for (final s in services) {
      final p = _paise(_controller(s).text);
      if (p == null) {
        setState(
          () => failure = const ErrorDisplay(
            title: 'Check the fees',
            message: 'Enter a fee for every service.',
          ),
        );
        return;
      }
      if (p != s.price.amount) changes[s.id] = p;
    }
    if (changes.isEmpty) {
      await Navigator.of(context).maybePop();
      return;
    }
    final ok = await submit(() => ref.read(lawyerRepositoryProvider).setPrices(changes));
    ref
      ..invalidate(ownServicesProvider)
      ..invalidate(onboardingProvider);
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Prices saved')));
      await Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = ref.watch(ownServicesProvider);
    final onboarding = ref.watch(onboardingProvider).value;
    final step = onboarding?.stateOf(OnboardingStep.pricing);
    final list = services.value ?? const <OwnService>[];
    return LawyerFormScaffold(
      title: 'Pricing',
      saving: submitting,
      failure: failure,
      locked: !(step?.editable ?? true) || list.isEmpty,
      onSave: () => _save(list),
      saveLabel: 'Save prices',
      children: [
        if (onboarding != null) EditLockBanner(state: step, status: onboarding.verificationStatus),
        AsyncView(
          inline: true,
          value: services,
          onRetry: () => ref.invalidate(ownServicesProvider),
          data: (list) => list.isEmpty
              ? const EmptyState(
                  icon: Icons.currency_rupee_rounded,
                  title: 'Add a service first',
                  message: 'Set fees once you have added the consultations you offer.',
                )
              : Column(
                  children: [
                    for (final s in list)
                      Card(
                        margin: const EdgeInsets.only(bottom: Gaps.sm),
                        child: Padding(
                          padding: const EdgeInsets.all(Gaps.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(s.title, style: Theme.of(context).textTheme.titleSmall),
                              Text('${s.mode.label} · ${Fmt.duration(s.durationMinutes)}'),
                              const SizedBox(height: Gaps.sm),
                              TextField(
                                key: ValueKey('fee-${s.id}'),
                                controller: _controller(s),
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Fee',
                                  prefixText: '₹ ',
                                ),
                              ),
                              if (s.pricing != null) ...[
                                const SizedBox(height: Gaps.xs),
                                PriceBreakdownView(price: s.pricing!, compact: true),
                              ],
                            ],
                          ),
                        ),
                      ),
                    Text(
                      'Fees must stay within each service\'s range. Saved prices update the '
                      'breakdown.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
