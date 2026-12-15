import 'package:flutter/material.dart';

import '../../../../core/format/formatters.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/lawyer_models.dart';
import 'lawyer_widgets.dart';

/// A lawyer's service with its mode, duration and server-calculated price.
class ServiceTile extends StatelessWidget {
  const ServiceTile({super.key, required this.service, required this.onTap, this.selected = false});

  final PublicService service;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      key: ValueKey('service-${service.id}'),
      clipBehavior: Clip.antiAlias,
      shape: selected
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTheme.radius + 2),
              side: BorderSide(color: scheme.primary, width: 1.8),
            )
          : null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Gaps.md),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: scheme.primaryContainer,
                foregroundColor: scheme.onPrimaryContainer,
                child: Icon(modeIcon(service.mode)),
              ),
              const SizedBox(width: Gaps.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(service.title, style: text.titleSmall),
                    Text(
                      '${service.mode.label} · ${Fmt.duration(service.durationMinutes)}',
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    if (service.description != null && service.description!.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          service.description!.trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: Gaps.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    Fmt.money(service.pricing.total, service.pricing.currency),
                    style: text.titleMedium?.copyWith(color: AppColors.linkBlue),
                  ),
                  Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
