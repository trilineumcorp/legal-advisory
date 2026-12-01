import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/widgets/submit_mixin.dart';
import '../../lawyers/application/lawyer_providers.dart';
import '../../lawyers/data/lawyer_models.dart';
import '../application/booking_providers.dart';
import '../data/bookings_repository.dart';
import 'widgets/slot_picker.dart';

/// Proposes a new time for a booking. The lawyer must accept it; until then
/// the original time stays booked.
class RescheduleScreen extends ConsumerStatefulWidget {
  const RescheduleScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<RescheduleScreen> createState() => _RescheduleScreenState();
}

class _RescheduleScreenState extends ConsumerState<RescheduleScreen> with SubmitMixin {
  Slot? _selected;
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _propose() async {
    final slot = _selected;
    if (slot == null) return;
    final ok = await submit(
      () => ref
          .read(bookingsRepositoryProvider)
          .proposeReschedule(widget.bookingId, slot.startAt, reason: _reason.text),
    );
    if (!mounted) return;
    if (ok) {
      ref.invalidate(bookingProvider(widget.bookingId));
      invalidateBookingsFromWidget(ref);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Request sent. The lawyer will respond soon.')));
      context.pop();
    } else if (failureException != null && isSlotTaken(failureException!)) {
      ref.invalidate(availabilityProvider);
      setState(() => _selected = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final booking = ref.watch(bookingProvider(widget.bookingId));
    final failure = this.failure;
    return Scaffold(
      appBar: AppBar(title: const Text('Reschedule')),
      body: switch (booking) {
        AsyncValue(:final value?) => ListView(
          padding: const EdgeInsets.all(Gaps.md),
          children: [
            ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MessageBanner(
                    tone: BannerTone.info,
                    title: 'Currently ${Fmt.day(value.startAt)}, ${Fmt.time(value.startAt)}',
                    message:
                        'Pick a new time. Your current time stays booked until the lawyer '
                        'accepts the change.',
                  ),
                  const SizedBox(height: Gaps.md),
                  SlotPicker(
                    lawyerId: value.lawyerId,
                    serviceId: value.lawyerServiceId,
                    selected: _selected,
                    exclude: value.startAt,
                    onSelect: (s) => setState(() => _selected = s),
                  ),
                  const SizedBox(height: Gaps.md),
                  TextField(
                    controller: _reason,
                    maxLength: 500,
                    maxLines: 3,
                    minLines: 1,
                    decoration: const InputDecoration(
                      labelText: 'Message to the lawyer (optional)',
                    ),
                  ),
                  if (failure != null) ...[
                    const SizedBox(height: Gaps.sm),
                    MessageBanner.error(failure),
                  ],
                ],
              ),
            ),
          ],
        ),
        AsyncError(:final error) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(bookingProvider(widget.bookingId)),
        ),
        _ => const Skeleton(child: SkeletonCard(avatar: false)),
      },
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.sm, Gaps.md, Gaps.md),
          child: LoadingButton(
            key: const Key('proposeReschedule'),
            label: _selected == null
                ? 'Choose a new time'
                : 'Request ${Fmt.day(_selected!.startAt)}, ${Fmt.time(_selected!.startAt)}',
            loading: submitting,
            onPressed: _selected == null ? null : _propose,
          ),
        ),
      ),
    );
  }
}
