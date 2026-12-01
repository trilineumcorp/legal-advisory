import 'package:flutter/material.dart';

import '../../../../core/format/formatters.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../lawyers/presentation/widgets/lawyer_widgets.dart';
import '../../data/booking_models.dart';

enum _Tone { good, waiting, attention, ended, bad }

_Tone _tone(BookingStatus s) => switch (s) {
  BookingStatus.accepted || BookingStatus.inProgress || BookingStatus.completed => _Tone.good,
  BookingStatus.confirmed || BookingStatus.paymentPending => _Tone.waiting,
  BookingStatus.pending || BookingStatus.rescheduleRequested => _Tone.attention,
  BookingStatus.refundPending || BookingStatus.refunded || BookingStatus.unknown => _Tone.ended,
  BookingStatus.cancelled || BookingStatus.rejected || BookingStatus.noShow => _Tone.bad,
};

/// Coloured label for a booking status.
class BookingStatusChip extends StatelessWidget {
  const BookingStatusChip({super.key, required this.status, this.onDark = false});

  final BookingStatus status;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = onDark
        ? (Colors.white.withValues(alpha: 0.18), Colors.white)
        : switch (_tone(status)) {
            _Tone.good => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
            _Tone.waiting => (scheme.primaryContainer, scheme.onPrimaryContainer),
            _Tone.attention => (scheme.secondaryContainer, scheme.onSecondaryContainer),
            _Tone.ended => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
            _Tone.bad => (scheme.errorContainer, scheme.onErrorContainer),
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(
        status.label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: fg),
      ),
    );
  }
}

/// A booking in a list.
class BookingCard extends StatelessWidget {
  const BookingCard({
    super.key,
    required this.booking,
    required this.now,
    required this.onTap,
    this.title,
    this.showPrice = true,
  });

  final Booking booking;
  final DateTime now;
  final VoidCallback onTap;

  /// Heading; the lawyer's name by default (lawyers see the client's).
  final String? title;
  final bool showPrice;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final local = booking.startAt.toLocal();
    return Card(
      key: ValueKey('booking-${booking.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Gaps.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                padding: const EdgeInsets.symmetric(vertical: Gaps.sm),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(AppTheme.radius - 2),
                ),
                child: Column(
                  children: [
                    Text(
                      Fmt.month(local).toUpperCase(),
                      style: text.labelSmall?.copyWith(color: scheme.onPrimaryContainer),
                    ),
                    Text(
                      Fmt.dayNumber(local),
                      style: text.titleLarge?.copyWith(color: scheme.onPrimaryContainer),
                    ),
                    Text(
                      Fmt.weekday(local),
                      style: text.labelSmall?.copyWith(color: scheme.onPrimaryContainer),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Gaps.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title ?? booking.lawyerName,
                      style: text.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      booking.serviceTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: Gaps.xs + 2),
                    Row(
                      children: [
                        Icon(modeIcon(booking.mode), size: 16, color: scheme.onSurfaceVariant),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            Fmt.timeRange(booking.startAt, booking.endAt),
                            style: text.labelLarge,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Gaps.sm),
                    Row(
                      children: [
                        BookingStatusChip(status: booking.status),
                        const Spacer(),
                        if (showPrice) Text(Fmt.money(booking.price.total), style: text.labelLarge),
                      ],
                    ),
                    if (booking.canPayAt(now))
                      Padding(
                        padding: const EdgeInsets.only(top: Gaps.xs),
                        child: Text(
                          'Pay within ${Fmt.countdown(booking.holdExpiresAt!.difference(now))} '
                          'to keep this slot',
                          style: text.labelMedium?.copyWith(color: scheme.error),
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

/// A label and value row in a details card.
class DetailRow extends StatelessWidget {
  const DetailRow({
    super.key,
    required this.label,
    required this.value,
    this.emphasize = false,
    this.icon,
  });

  final String label;
  final String value;
  final bool emphasize;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final style = emphasize ? text.titleMedium : text.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: scheme.onSurfaceVariant),
            const SizedBox(width: Gaps.sm + 4),
          ],
          Expanded(
            child: Text(
              label,
              style: style?.copyWith(color: emphasize ? null : scheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(width: Gaps.md),
          Flexible(
            child: Text(value, textAlign: TextAlign.end, style: style),
          ),
        ],
      ),
    );
  }
}

/// Price breakdown calculated by the server (paise).
class PriceBreakdown extends StatelessWidget {
  const PriceBreakdown({
    super.key,
    required this.consultationFee,
    required this.platformFee,
    required this.tax,
    required this.total,
    this.refund,
  });

  final int consultationFee;
  final int platformFee;
  final int tax;
  final int total;

  /// Refund owed back to the client, if any.
  final int? refund;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        DetailRow(label: 'Consultation fee', value: Fmt.money(consultationFee)),
        if (platformFee > 0) DetailRow(label: 'Convenience fee', value: Fmt.money(platformFee)),
        if (tax > 0) DetailRow(label: 'GST', value: Fmt.money(tax)),
        const Divider(height: Gaps.md),
        DetailRow(label: 'Total', value: Fmt.money(total), emphasize: true),
        if (refund != null && refund! > 0)
          DetailRow(label: 'Refund', value: Fmt.money(refund!), emphasize: true),
      ],
    );
  }
}
