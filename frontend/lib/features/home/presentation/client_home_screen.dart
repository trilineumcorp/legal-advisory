import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/application/auth_flow.dart';
import '../../bookings/application/booking_providers.dart';
import '../../bookings/data/booking_models.dart';
import '../../bookings/presentation/widgets/booking_widgets.dart';
import '../../catalog/application/catalog_providers.dart';
import '../../catalog/presentation/category_visuals.dart';
import '../../client/client_routes.dart';
import '../../lawyers/application/lawyer_providers.dart';
import '../../lawyers/data/lawyer_filters.dart';
import '../../lawyers/presentation/widgets/lawyer_widgets.dart';
import '../../notifications/presentation/notifications_screen.dart';
import '../application/home_location.dart';
import 'widgets/account_menu.dart';

/// Horizontal padding of the home content.
const _side = Gaps.lg - 4;

/// Client home: greeting and location, quick actions, a carousel with the
/// next booking, categories and recommended lawyers. Each section loads on
/// its own, so one failing request never blanks the screen.
class ClientHomeScreen extends ConsumerWidget {
  const ClientHomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    final city = ref.read(homeCityProvider);
    ref
      ..invalidate(categoriesProvider)
      ..invalidate(upcomingBookingProvider)
      ..invalidate(recommendedLawyersProvider);
    await Future.wait([
      ref.read(categoriesProvider.future).catchError((Object _) => const <Never>[]),
      ref.read(upcomingBookingProvider.future).catchError((Object _) => null),
      ref.read(recommendedLawyersProvider(city).future).catchError((Object _) => const <Never>[]),
    ]);
  }

  /// Opens Search with [filters], in the chosen city.
  void _search(BuildContext context, WidgetRef ref, LawyerFilters filters, {bool focus = false}) {
    final city = ref.read(homeCityProvider);
    ref
        .read(searchFiltersProvider.notifier)
        .set(city == null ? filters : filters.copyWith(city: city));
    if (focus) ref.read(searchFocusRequestProvider.notifier).bump();
    context.go(ClientRoutes.search);
  }

  /// Opens the next booking, or the bookings list when there is none.
  void _schedule(BuildContext context, WidgetRef ref) {
    final next = ref.read(upcomingBookingProvider).value;
    if (next != null) {
      context.push(ClientRoutes.booking(next.id));
    } else {
      context.go(ClientRoutes.bookings);
    }
  }

  Future<void> _chooseCity(BuildContext context, WidgetRef ref) async {
    final picked = await showModalBottomSheet<({String? city})>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      builder: (_) => _CitySheet(current: ref.read(homeCityProvider)),
    );
    if (picked != null) await ref.read(homeCityProvider.notifier).set(picked.city);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    if (auth is! AuthAuthenticated) return const Scaffold();
    final user = auth.user;
    final city = ref.watch(homeCityProvider);
    final text = Theme.of(context).textTheme;

    Widget padded(Widget child) => ContentWidth(
      maxWidth: 960,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _side),
        child: child,
      ),
    );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: ListView(
            padding: const EdgeInsets.only(top: Gaps.md, bottom: Gaps.xl),
            children: [
              padded(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Hi, ${user.firstName}',
                                key: const Key('homeGreeting'),
                                style: text.titleLarge?.copyWith(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                              _LocationButton(city: city, onTap: () => _chooseCity(context, ref)),
                            ],
                          ),
                        ),
                        const NotificationBell(route: ClientRoutes.notifications),
                        AccountMenu(user: user),
                      ],
                    ),
                    const SizedBox(height: Gaps.sm),
                    Semantics(
                      header: true,
                      child: Text(
                        'You are just in\nthe right place!',
                        style: text.headlineLarge?.copyWith(
                          fontSize: 34,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                        ),
                      ),
                    ),
                    const SizedBox(height: Gaps.lg),
                    _SearchBar(
                      onTap: () => _search(context, ref, const LawyerFilters(), focus: true),
                    ),
                    const SizedBox(height: Gaps.md + 4),
                    _QuickActions(
                      onBookNow: () => _search(context, ref, const LawyerFilters()),
                      onSchedule: () => _schedule(context, ref),
                      onBookings: () => context.go(ClientRoutes.bookings),
                      onSupport: () => context.push(ClientRoutes.support),
                    ),
                    const SizedBox(height: Gaps.lg),
                  ],
                ),
              ),
              ContentWidth(
                maxWidth: 960,
                child: _Banners(
                  onFind: () => _search(context, ref, const LawyerFilters()),
                  onSupport: () => context.push(ClientRoutes.support),
                ),
              ),
              padded(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: Gaps.lg),
                    _SectionTitle(
                      title: 'Legal categories',
                      onViewAll: () => context.push(ClientRoutes.categories),
                    ),
                    _CategoryStrip(
                      onSelect: (slug, name) => _search(
                        context,
                        ref,
                        LawyerFilters(categorySlug: slug, categoryName: name),
                      ),
                    ),
                    const SizedBox(height: Gaps.lg),
                    _SectionTitle(
                      title: city == null ? 'Recommended lawyers' : 'Recommended in $city',
                      onViewAll: () => _search(context, ref, const LawyerFilters()),
                    ),
                  ],
                ),
              ),
              _RecommendedStrip(city: city),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Choose your location ⌄", or the chosen city.
class _LocationButton extends StatelessWidget {
  const _LocationButton({required this.city, required this.onTap});

  final String? city;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 22sp semibold is large text, so the accent blue meets WCAG AA.
    final style = Theme.of(context).textTheme.titleLarge?.copyWith(
      fontSize: 22,
      fontWeight: FontWeight.w600,
      color: AppColors.actionBlue,
    );
    return Semantics(
      button: true,
      label: city == null ? 'Choose your location' : 'Location: $city. Change location',
      excludeSemantics: true,
      child: InkWell(
        key: const Key('homeLocation'),
        borderRadius: BorderRadius.circular(Gaps.sm),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Gaps.xs),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  city ?? 'Choose your location',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style,
                ),
              ),
              const SizedBox(width: Gaps.xs),
              const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.actionBlue, size: 30),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet listing cities; any other city can be typed. Pops with the
/// choice, where a null city means anywhere.
class _CitySheet extends StatefulWidget {
  const _CitySheet({required this.current});

  final String? current;

  @override
  State<_CitySheet> createState() => _CitySheetState();
}

class _CitySheetState extends State<_CitySheet> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _pick(String? city) => Navigator.of(context).pop((city: city));

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final typed = _query.text.trim();
    final needle = typed.toLowerCase();
    final matches = [
      for (final c in popularCities)
        if (c.toLowerCase().contains(needle)) c,
    ];
    final typedIsListed = popularCities.any((c) => c.toLowerCase() == needle);
    Widget? check(bool selected) =>
        selected ? const Icon(Icons.check_rounded, color: AppColors.linkBlue) : null;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _side),
            child: Text('Choose your location', style: text.titleLarge),
          ),
          const SizedBox(height: Gaps.xs),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _side),
            child: Text(
              'Recommendations and searches from home will show lawyers in this city.',
              style: text.bodyMedium?.copyWith(color: AppColors.muted),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(_side, Gaps.md, _side, Gaps.sm),
            child: TextField(
              key: const Key('cityField'),
              controller: _query,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                hintText: 'Search or type a city',
                prefixIcon: Icon(Icons.search_rounded),
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (v) {
                if (v.trim().isNotEmpty) _pick(v);
              },
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: Gaps.md),
              children: [
                if (typed.isNotEmpty && !typedIsListed)
                  ListTile(
                    leading: const Icon(Icons.add_location_alt_outlined),
                    title: Text('Use "$typed"'),
                    onTap: () => _pick(typed),
                  ),
                if (typed.isEmpty)
                  ListTile(
                    key: const Key('cityAnywhere'),
                    leading: const Icon(Icons.public_rounded),
                    title: const Text('Anywhere'),
                    trailing: check(widget.current == null),
                    onTap: () => _pick(null),
                  ),
                for (final c in matches)
                  ListTile(
                    key: ValueKey('city-$c'),
                    leading: const Icon(Icons.location_city_outlined),
                    title: Text(c),
                    trailing: check(c == widget.current),
                    onTap: () => _pick(c),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Search lawyers',
      child: Material(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(AppTheme.radius + 14),
        child: InkWell(
          key: const Key('homeSearch'),
          borderRadius: BorderRadius.circular(AppTheme.radius + 14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gaps.md + 2, vertical: 15),
            child: Row(
              children: [
                Icon(Icons.search_rounded, color: scheme.onSurfaceVariant),
                const SizedBox(width: Gaps.sm + 4),
                Expanded(
                  child: Text(
                    'Search by name, legal issue or city',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(Icons.tune_rounded, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The rounded card of four round actions; the first is filled.
class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.onBookNow,
    required this.onSchedule,
    required this.onBookings,
    required this.onSupport,
  });

  final VoidCallback onBookNow;
  final VoidCallback onSchedule;
  final VoidCallback onBookings;
  final VoidCallback onSupport;

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.add_rounded, 'Book Now', onBookNow),
      (Icons.calendar_month_outlined, 'Schedule', onSchedule),
      (Icons.receipt_long_outlined, 'My Bookings', onBookings),
      (Icons.support_agent_outlined, 'Support', onSupport),
    ];
    final label = Theme.of(context).textTheme.labelLarge?.copyWith(
      fontSize: 13.5,
      fontWeight: FontWeight.w700,
      color: Colors.white,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(AppTheme.radius * 2),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gaps.sm, vertical: Gaps.md + 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, (icon, text, onTap)) in items.indexed)
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppTheme.radius),
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Gaps.xs),
                    child: Column(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i == 0 ? AppColors.actionBlue : null,
                            border: i == 0 ? null : Border.all(color: Colors.white, width: 2),
                          ),
                          child: Icon(icon, color: Colors.white, size: i == 0 ? 32 : 26),
                        ),
                        const SizedBox(height: Gaps.sm + 2),
                        Text(text, textAlign: TextAlign.center, maxLines: 2, style: label),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Swipeable banners: the next booking first, then what the app offers.
class _Banners extends ConsumerStatefulWidget {
  const _Banners({required this.onFind, required this.onSupport});

  final VoidCallback onFind;
  final VoidCallback onSupport;

  @override
  ConsumerState<_Banners> createState() => _BannersState();
}

class _BannersState extends ConsumerState<_Banners> {
  final _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The Bookings tab explains errors; here a failed load just shows no card.
    final next = ref.watch(upcomingBookingProvider).value;
    final slides = <Widget>[
      if (next != null) UpcomingBookingCard(booking: next),
      _InfoBanner(
        title: 'Verified lawyers',
        message: 'for every legal matter.',
        icon: Icons.verified_user_outlined,
        onTap: widget.onFind,
      ),
      _InfoBanner(
        title: 'Consult your way',
        message: 'by video, call, chat or in person.',
        icon: Icons.forum_outlined,
        onTap: widget.onFind,
      ),
      _InfoBanner(
        title: 'Questions?',
        message: 'Our support team is here to help.',
        icon: Icons.support_agent_outlined,
        onTap: widget.onSupport,
      ),
    ];
    final index = _index.clamp(0, slides.length - 1);
    final height = MediaQuery.textScalerOf(context).scale(176).clamp(176.0, 300.0);
    return Column(
      children: [
        SizedBox(
          height: height,
          child: PageView.builder(
            key: const Key('homeBanners'),
            controller: _pages,
            itemCount: slides.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: _side),
              child: slides[i],
            ),
          ),
        ),
        const SizedBox(height: Gaps.md - 4),
        Semantics(
          label: 'Banner ${index + 1} of ${slides.length}',
          excludeSemantics: true,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < slides.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == index ? 28 : 10,
                  height: 7,
                  decoration: BoxDecoration(
                    color: i == index ? AppColors.actionBlue : const Color(0xFF363636),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Blue gradient behind the banners.
const _bannerGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [AppColors.actionBlue, AppColors.deepBlue],
);

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({
    required this.title,
    required this.message,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String message;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(AppTheme.radius + 10),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(gradient: _bannerGradient),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(Gaps.lg - 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: text.headlineSmall?.copyWith(color: Colors.white, fontSize: 24),
                      ),
                      const SizedBox(height: Gaps.xs),
                      Text(
                        message,
                        style: text.titleMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontWeight: FontWeight.w400,
                          fontSize: 18,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Gaps.md),
                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                  child: Icon(icon, size: 46, color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Banner for the next booking.
class UpcomingBookingCard extends ConsumerWidget {
  const UpcomingBookingCard({super.key, required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final now = ref.watch(clockProvider)();
    final payable = booking.canPayAt(now);
    const onBlue = Colors.white;
    return Material(
      key: const Key('upcomingBooking'),
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(AppTheme.radius + 10),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(gradient: _bannerGradient),
        child: InkWell(
          onTap: () => context.push(ClientRoutes.booking(booking.id)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gaps.lg - 4, Gaps.md, Gaps.md, Gaps.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Icon(modeIcon(booking.mode), color: onBlue, size: 20),
                    const SizedBox(width: Gaps.sm),
                    Expanded(
                      child: Text(
                        '${Fmt.relativeDay(booking.startAt, now: now)} · '
                        '${Fmt.timeRange(booking.startAt, booking.endAt)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall?.copyWith(color: onBlue),
                      ),
                    ),
                    BookingStatusChip(status: booking.status, onDark: true),
                  ],
                ),
                const SizedBox(height: Gaps.sm),
                Text(
                  booking.lawyerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleLarge?.copyWith(color: onBlue, fontWeight: FontWeight.w700),
                ),
                Text(
                  booking.serviceTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(color: onBlue.withValues(alpha: 0.88)),
                ),
                if (payable) ...[
                  const SizedBox(height: Gaps.sm + 2),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.actionBlue,
                    ),
                    onPressed: () => context.push(ClientRoutes.pay(booking.id)),
                    child: Text('Complete payment · ${Fmt.money(booking.price.total)}'),
                  ),
                ] else if (booking.startAt.isAfter(now))
                  Padding(
                    padding: const EdgeInsets.only(top: Gaps.sm),
                    child: Text(
                      'Starts ${Fmt.until(booking.startAt, now: now)}',
                      style: text.labelLarge?.copyWith(color: onBlue, fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Section title with "View all", as in the design.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.onViewAll});

  final String title;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gaps.sm),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleLarge?.copyWith(fontSize: 22, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              textStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w400),
            ),
            onPressed: onViewAll,
            child: const Text('View all'),
          ),
        ],
      ),
    );
  }
}

class _CategoryStrip extends ConsumerWidget {
  const _CategoryStrip({required this.onSelect});

  final void Function(String slug, String name) onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    return switch (categories) {
      AsyncData(:final value) when value.isEmpty => const EmptyState(
        compact: true,
        icon: Icons.category_outlined,
        title: 'No categories yet',
        message: 'Legal categories will appear here once they are set up.',
      ),
      AsyncData(:final value) => Wrap(
        spacing: Gaps.sm,
        runSpacing: Gaps.sm,
        children: [
          for (final c in value.take(8))
            ActionChip(
              key: ValueKey('category-${c.slug}'),
              avatar: Icon(categoryIcon(c.slug), size: 18, color: AppColors.linkBlue),
              label: Text(c.name),
              onPressed: () => onSelect(c.slug, c.name),
            ),
        ],
      ),
      AsyncError(:final error) => ErrorState(
        compact: true,
        error: error,
        onRetry: () => ref.invalidate(categoriesProvider),
      ),
      _ => Skeleton(
        child: Wrap(
          spacing: Gaps.sm,
          runSpacing: Gaps.sm,
          children: [
            for (final w in [110.0, 90.0, 130.0, 100.0, 120.0])
              SkeletonBox(width: w, height: 36, radius: 18),
          ],
        ),
      ),
    };
  }
}

class _RecommendedStrip extends ConsumerWidget {
  const _RecommendedStrip({required this.city});

  final String? city;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lawyers = ref.watch(recommendedLawyersProvider(city));
    const height = 196.0;
    const padding = EdgeInsets.symmetric(horizontal: _side);
    return switch (lawyers) {
      AsyncData(:final value) when value.isEmpty => EmptyState(
        compact: true,
        icon: Icons.person_search_outlined,
        title: city == null ? 'No lawyers available yet' : 'No lawyers in $city yet',
        message: city == null
            ? 'Verified lawyers will appear here as they join.'
            : 'Try another city, or choose Anywhere.',
      ),
      AsyncData(:final value) => SizedBox(
        height: height,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: padding,
          itemCount: value.length,
          separatorBuilder: (_, _) => const SizedBox(width: Gaps.md - 4),
          itemBuilder: (context, i) => LawyerTile(
            lawyer: value[i],
            onTap: () => context.push(ClientRoutes.lawyer(value[i].id)),
          ),
        ),
      ),
      AsyncError(:final error) => ErrorState(
        compact: true,
        error: error,
        onRetry: () => ref.invalidate(recommendedLawyersProvider(city)),
      ),
      _ => SizedBox(
        height: height,
        child: Skeleton(
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            padding: padding,
            itemCount: 3,
            separatorBuilder: (_, _) => const SizedBox(width: Gaps.md - 4),
            itemBuilder: (_, _) =>
                const SizedBox(width: 200, child: Card(child: SizedBox.expand())),
          ),
        ),
      ),
    };
  }
}
