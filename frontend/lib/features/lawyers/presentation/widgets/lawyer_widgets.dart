import 'package:flutter/material.dart';

import '../../../../core/format/formatters.dart';
import '../../../../core/reference/india.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../catalog/data/catalog_models.dart';
import '../../data/lawyer_models.dart';

/// Icon for a consultation mode.
IconData modeIcon(ConsultationMode mode) => switch (mode) {
  ConsultationMode.video => Icons.videocam_outlined,
  ConsultationMode.audio => Icons.call_outlined,
  ConsultationMode.chat => Icons.chat_bubble_outline_rounded,
  ConsultationMode.inPerson => Icons.location_on_outlined,
  ConsultationMode.unknown => Icons.help_outline_rounded,
};

/// Round avatar with the lawyer's initials. The API does not publish lawyer
/// photos yet (verification photos are private documents), so a monogram
/// with a stable colour per lawyer stands in.
class LawyerAvatar extends StatelessWidget {
  const LawyerAvatar({super.key, required this.name, required this.seed, this.size = 56});

  final String name;

  /// Picks the background colour (the lawyer ID), so it stays the same.
  final String seed;
  final double size;

  static const _palette = [
    Color(0xFF1F3A5F),
    Color(0xFF2E5E4E),
    Color(0xFF6B3E5E),
    Color(0xFF7A4B1F),
    Color(0xFF3E4C7A),
    Color(0xFF5A5A2E),
  ];

  @override
  Widget build(BuildContext context) {
    final cleaned = name.replaceAll(
      RegExp(r'^(adv\.?|advocate|dr\.?)\s+', caseSensitive: false),
      '',
    );
    final initials = cleaned
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    final color = _palette[seed.codeUnits.fold<int>(0, (a, b) => a + b) % _palette.length];
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.6), width: size / 28),
        ),
        child: Text(
          initials.isEmpty ? '?' : initials,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: size * 0.36,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}

/// "Verified" badge.
class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final icon = Icon(Icons.verified_rounded, size: compact ? 18 : 16, color: scheme.primary);
    if (compact) return Tooltip(message: 'Verified lawyer', child: icon);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const SizedBox(width: 4),
          Text(
            'Verified',
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: scheme.onPrimaryContainer),
          ),
        ],
      ),
    );
  }
}

/// Star rating with count, or "New" before a lawyer has enough reviews.
class RatingLabel extends StatelessWidget {
  const RatingLabel({super.key, this.rating});

  final LawyerRating? rating;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = rating;
    if (r == null) {
      return Text(
        'New',
        style: text.labelMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
    }
    return Semantics(
      label: 'Rated ${Fmt.rating(r.average)} out of 5 from ${r.count} reviews',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star_rounded, size: 18, color: AppColors.gold),
            const SizedBox(width: 2),
            Text(Fmt.rating(r.average), style: text.labelLarge),
            Text(
              ' (${r.count})',
              style: text.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Icons for the consultation modes a lawyer offers.
class ModeIcons extends StatelessWidget {
  const ModeIcons({super.key, required this.modes});

  final List<ConsultationMode> modes;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Consultation by ${modes.map((m) => m.label.toLowerCase()).join(', ')}',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in modes)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Tooltip(
                  message: m.label,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(modeIcon(m), size: 16, color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Small label chip (practice areas, languages).
class TagChip extends StatelessWidget {
  const TagChip(this.label, {super.key, this.highlighted = false});

  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: highlighted
            ? scheme.secondaryContainer.withValues(alpha: 0.8)
            : scheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: highlighted ? scheme.onSecondaryContainer : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// "Mumbai, Maharashtra".
String lawyerPlace(String? city, String? state) => [
  if (city != null && city.isNotEmpty) city,
  stateName(state),
].where((s) => s.isNotEmpty).join(', ');

/// The lawyer card used in search results and lists: photo, name, verified
/// badge, experience, practice areas, languages, rating, starting fee and
/// consultation modes, all from the API.
class LawyerCard extends StatelessWidget {
  const LawyerCard({super.key, required this.lawyer, required this.onTap});

  final PublicLawyer lawyer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final areas = lawyer.sortedPracticeAreas;
    final place = lawyerPlace(lawyer.city, lawyer.state);
    final price = lawyer.priceFrom;
    return Card(
      key: ValueKey('lawyer-${lawyer.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Gaps.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LawyerAvatar(name: lawyer.displayName, seed: lawyer.id),
                  const SizedBox(width: Gaps.md - 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                lawyer.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.titleMedium,
                              ),
                            ),
                            if (lawyer.verified) ...[
                              const SizedBox(width: 4),
                              const VerifiedBadge(compact: true),
                            ],
                          ],
                        ),
                        if (lawyer.headline != null && lawyer.headline!.isNotEmpty)
                          Text(
                            lawyer.headline!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: Gaps.sm + 4,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            RatingLabel(rating: lawyer.rating),
                            _Meta(
                              icon: Icons.work_history_outlined,
                              label: '${Fmt.years(lawyer.experienceYears)} exp.',
                            ),
                            if (place.isNotEmpty) _Meta(icon: Icons.place_outlined, label: place),
                            if (lawyer.distanceKm != null)
                              _Meta(
                                icon: Icons.near_me_outlined,
                                label: '${lawyer.distanceKm!.toStringAsFixed(1)} km',
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (areas.isNotEmpty) ...[
                const SizedBox(height: Gaps.sm + 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final a in areas.take(3))
                      TagChip(a.category.name, highlighted: a.isPrimary),
                    if (areas.length > 3) TagChip('+${areas.length - 3} more'),
                  ],
                ),
              ],
              if (lawyer.languages.isNotEmpty) ...[
                const SizedBox(height: Gaps.sm),
                Row(
                  children: [
                    Icon(Icons.translate_rounded, size: 16, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        lawyer.languages.map((l) => languageName(l.code)).join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: Gaps.sm + 4),
              Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.5)),
              const SizedBox(height: Gaps.sm + 4),
              Row(
                children: [
                  ModeIcons(modes: lawyer.consultationModes),
                  const Spacer(),
                  if (price != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Consultation from',
                          style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                        Text(
                          Fmt.money(price.total, price.currency),
                          style: text.titleMedium?.copyWith(color: AppColors.linkBlue),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 3),
        Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color)),
      ],
    );
  }
}

/// Compact card for horizontal carousels (home screen).
class LawyerTile extends StatelessWidget {
  const LawyerTile({super.key, required this.lawyer, required this.onTap});

  final PublicLawyer lawyer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final area = lawyer.sortedPracticeAreas.firstOrNull?.category.name;
    final price = lawyer.priceFrom;
    return SizedBox(
      width: 200,
      child: Card(
        key: ValueKey('lawyer-tile-${lawyer.id}'),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(Gaps.md - 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    LawyerAvatar(name: lawyer.displayName, seed: lawyer.id, size: 44),
                    const Spacer(),
                    RatingLabel(rating: lawyer.rating),
                  ],
                ),
                const SizedBox(height: Gaps.sm + 2),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        lawyer.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall,
                      ),
                    ),
                    if (lawyer.verified) ...[
                      const SizedBox(width: 3),
                      const VerifiedBadge(compact: true),
                    ],
                  ],
                ),
                Text(
                  [?area, '${Fmt.years(lawyer.experienceYears)} exp.'].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const Spacer(),
                Row(
                  children: [
                    Expanded(child: ModeIcons(modes: lawyer.consultationModes.take(3).toList())),
                    if (price != null)
                      Text(
                        Fmt.money(price.total, price.currency),
                        style: text.titleSmall?.copyWith(color: AppColors.linkBlue),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
