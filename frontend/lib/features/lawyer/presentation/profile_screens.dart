import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/formatters.dart';
import '../../../core/reference/india.dart';
import '../../../core/theme/app_theme.dart' show AppColors, Gaps;
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/widgets/submit_mixin.dart';
import '../../catalog/application/catalog_providers.dart';
import '../../catalog/data/catalog_models.dart';
import '../../lawyers/presentation/widgets/lawyer_widgets.dart';
import '../application/lawyer_providers.dart';
import '../data/lawyer_account_models.dart';
import '../data/lawyer_repository.dart';
import '../lawyer_routes.dart';
import 'widgets/lawyer_ui.dart';

const _genders = {
  'FEMALE': 'Female',
  'MALE': 'Male',
  'NON_BINARY': 'Non-binary',
  'UNDISCLOSED': 'Prefer not to say',
};

/// All profile sections with their completion and lock state.
class LawyerProfileHubScreen extends ConsumerWidget {
  const LawyerProfileHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(ownProfileProvider);
    final onboarding = ref.watch(onboardingProvider).value;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    Widget item(OnboardingStep step, IconData icon, String subtitle) {
      final state = onboarding?.stateOf(step);
      return ListTile(
        key: ValueKey('section-${step.name}'),
        leading: Icon(icon),
        title: Text(step.label),
        subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (state != null && !state.complete)
              Icon(Icons.error_outline_rounded, color: scheme.error, size: 20),
            if (state != null && !state.editable)
              Icon(Icons.lock_outline_rounded, color: scheme.onSurfaceVariant, size: 18),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
        onTap: () => context.push(LawyerRoutes.forStep(step)),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: RefreshIndicator(
        onRefresh: () async {
          invalidateLawyerAccount(ref);
          await ref.read(ownProfileProvider.future);
        },
        child: AsyncView(
          value: profile,
          onRetry: () => ref.invalidate(ownProfileProvider),
          data: (p) => ListView(
            padding: const EdgeInsets.all(Gaps.md),
            children: [
              ContentWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        LawyerAvatar(name: p.personal.displayName, seed: p.id, size: 64),
                        const SizedBox(width: Gaps.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.personal.displayName.isEmpty
                                    ? 'Your name'
                                    : p.personal.displayName,
                                style: text.titleLarge,
                              ),
                              Text(
                                p.professional.headline ?? 'Add a headline',
                                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                p.verificationStatus.label,
                                style: text.labelLarge?.copyWith(color: AppColors.linkBlue),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Gaps.lg),
                    const SectionHeader(title: 'About you'),
                    Card(
                      child: Column(
                        children: [
                          item(
                            OnboardingStep.personal,
                            Icons.badge_outlined,
                            p.personal.displayName,
                          ),
                          const Divider(height: 1),
                          item(
                            OnboardingStep.professional,
                            Icons.work_history_outlined,
                            '${Fmt.years(p.professional.experienceYears)} experience',
                          ),
                          const Divider(height: 1),
                          item(
                            OnboardingStep.barEnrolment,
                            Icons.account_balance_outlined,
                            barCouncils[p.barEnrolment.barCouncilState] ?? 'Not added',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Gaps.md),
                    const SectionHeader(title: 'Practice'),
                    Card(
                      child: Column(
                        children: [
                          item(
                            OnboardingStep.practiceAreas,
                            Icons.category_outlined,
                            p.practiceAreas.map((a) => a.category.name).join(', '),
                          ),
                          const Divider(height: 1),
                          item(
                            OnboardingStep.languages,
                            Icons.translate_rounded,
                            p.languages.map((l) => languageName(l.code)).join(', '),
                          ),
                          const Divider(height: 1),
                          item(
                            OnboardingStep.jurisdiction,
                            Icons.gavel_rounded,
                            p.jurisdiction.courts.join(', '),
                          ),
                          const Divider(height: 1),
                          item(
                            OnboardingStep.office,
                            Icons.location_city_outlined,
                            p.office?.address.city ?? 'Not added',
                          ),
                          const Divider(height: 1),
                          item(
                            OnboardingStep.consultationTypes,
                            Icons.forum_outlined,
                            p.consultationModes.map((m) => m.label).join(', '),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Gaps.md),
                    const SectionHeader(title: 'Offering'),
                    Card(
                      child: Column(
                        children: [
                          item(
                            OnboardingStep.services,
                            Icons.work_outline_rounded,
                            'What clients can book',
                          ),
                          const Divider(height: 1),
                          item(
                            OnboardingStep.pricing,
                            Icons.currency_rupee_rounded,
                            'Your consultation fees',
                          ),
                          const Divider(height: 1),
                          item(
                            OnboardingStep.availability,
                            Icons.event_repeat_rounded,
                            'When you consult',
                          ),
                          const Divider(height: 1),
                          item(
                            OnboardingStep.documents,
                            Icons.folder_open_rounded,
                            'Verification documents',
                          ),
                        ],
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

/// Loads the profile and the checklist, then builds a section editor.
class _SectionLoader extends ConsumerWidget {
  const _SectionLoader({required this.title, required this.step, required this.builder});

  final String title;
  final OnboardingStep step;
  final Widget Function(
    OwnLawyerProfile profile,
    OnboardingStepState? state,
    VerificationStatus status,
  )
  builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(ownProfileProvider);
    final onboarding = ref.watch(onboardingProvider);
    if (profile.hasValue && onboarding.hasValue) {
      final o = onboarding.value!;
      return builder(profile.value!, o.stateOf(step), o.verificationStatus);
    }
    final error = profile.error ?? onboarding.error;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: error != null
          ? ErrorState(error: error, onRetry: () => invalidateLawyerAccount(ref))
          : const Center(child: CircularProgressIndicator()),
    );
  }
}

/// Save behaviour shared by the section editors.
mixin _SectionSave<T extends ConsumerStatefulWidget> on ConsumerState<T>, SubmitMixin<T> {
  Future<void> saveSection(String section, Map<String, Object?> body) async {
    final ok = await submit(() => ref.read(lawyerRepositoryProvider).saveSection(section, body));
    invalidateLawyerAccount(ref);
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved')));
      context.pop();
    }
  }
}

// ---- Personal ------------------------------------------------------------------

class PersonalSectionScreen extends StatelessWidget {
  const PersonalSectionScreen({super.key});

  @override
  Widget build(BuildContext context) => _SectionLoader(
    title: OnboardingStep.personal.label,
    step: OnboardingStep.personal,
    builder: (p, s, status) => _PersonalForm(profile: p, state: s, status: status),
  );
}

class _PersonalForm extends ConsumerStatefulWidget {
  const _PersonalForm({required this.profile, required this.state, required this.status});

  final OwnLawyerProfile profile;
  final OnboardingStepState? state;
  final VerificationStatus status;

  @override
  ConsumerState<_PersonalForm> createState() => _PersonalFormState();
}

class _PersonalFormState extends ConsumerState<_PersonalForm> with SubmitMixin, _SectionSave {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile.personal.displayName);
  late String? _gender = widget.profile.personal.gender;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locked = !(widget.state?.editable ?? true);
    return LawyerFormScaffold(
      title: OnboardingStep.personal.label,
      formKey: _form,
      saving: submitting,
      failure: failure,
      locked: locked,
      onSave: () {
        if (!_form.currentState!.validate()) return;
        saveSection('personal', {'display_name': _name.text.trim(), 'gender': _gender});
      },
      children: [
        EditLockBanner(state: widget.state, status: widget.status),
        TextFormField(
          key: const Key('displayName'),
          controller: _name,
          enabled: !locked,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: 'Name shown to clients',
            helperText: 'As on your Bar Council enrolment.',
            errorText: fieldError('display_name'),
          ),
          validator: (v) {
            final t = v?.trim() ?? '';
            return t.length < 2 || t.length > 200 ? 'Enter 2 to 200 characters.' : null;
          },
        ),
        const SizedBox(height: Gaps.md),
        DropdownButtonFormField<String>(
          key: const Key('gender'),
          initialValue: _genders.containsKey(_gender) ? _gender : null,
          decoration: const InputDecoration(labelText: 'Gender'),
          items: [
            for (final e in _genders.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: locked ? null : (v) => setState(() => _gender = v),
          validator: (v) => v == null ? 'Choose an option.' : null,
        ),
      ],
    );
  }
}

// ---- Professional ----------------------------------------------------------------

class ProfessionalSectionScreen extends StatelessWidget {
  const ProfessionalSectionScreen({super.key});

  @override
  Widget build(BuildContext context) => _SectionLoader(
    title: OnboardingStep.professional.label,
    step: OnboardingStep.professional,
    builder: (p, s, status) => _ProfessionalForm(profile: p, state: s, status: status),
  );
}

class _ProfessionalForm extends ConsumerStatefulWidget {
  const _ProfessionalForm({required this.profile, required this.state, required this.status});

  final OwnLawyerProfile profile;
  final OnboardingStepState? state;
  final VerificationStatus status;

  @override
  ConsumerState<_ProfessionalForm> createState() => _ProfessionalFormState();
}

class _ProfessionalFormState extends ConsumerState<_ProfessionalForm>
    with SubmitMixin, _SectionSave {
  final _form = GlobalKey<FormState>();
  late final _headline = TextEditingController(text: widget.profile.professional.headline);
  late final _bio = TextEditingController(text: widget.profile.professional.bio);
  late final _years = TextEditingController(text: '${widget.profile.professional.experienceYears}');
  late final List<Education> _education = [...widget.profile.professional.education];

  @override
  void dispose() {
    _headline.dispose();
    _bio.dispose();
    _years.dispose();
    super.dispose();
  }

  Future<void> _addEducation() async {
    final entry = await showDialog<Education>(
      context: context,
      builder: (_) => const _EducationDialog(),
    );
    if (entry != null) setState(() => _education.add(entry));
  }

  @override
  Widget build(BuildContext context) {
    final locked = !(widget.state?.editable ?? true);
    final text = Theme.of(context).textTheme;
    return LawyerFormScaffold(
      title: OnboardingStep.professional.label,
      formKey: _form,
      saving: submitting,
      failure: failure,
      locked: locked,
      onSave: () {
        if (!_form.currentState!.validate()) return;
        saveSection('professional', {
          'headline': _headline.text.trim(),
          'bio': _bio.text.trim(),
          'experience_years': int.parse(_years.text),
          'education': [
            for (final e in _education)
              {'degree': e.degree, 'institution': e.institution, 'year': e.year},
          ],
        });
      },
      children: [
        EditLockBanner(state: widget.state, status: widget.status),
        TextFormField(
          key: const Key('headline'),
          controller: _headline,
          enabled: !locked,
          maxLength: 200,
          decoration: InputDecoration(
            labelText: 'Headline',
            hintText: 'e.g. Family and property disputes',
            errorText: fieldError('headline'),
          ),
          validator: (v) => (v?.trim().length ?? 0) < 5 ? 'Enter at least 5 characters.' : null,
        ),
        const SizedBox(height: Gaps.sm),
        TextFormField(
          key: const Key('bio'),
          controller: _bio,
          enabled: !locked,
          maxLength: 5000,
          minLines: 4,
          maxLines: 10,
          decoration: InputDecoration(
            labelText: 'About you',
            helperText: 'At least 50 characters. Shown on your public profile.',
            alignLabelWithHint: true,
            errorText: fieldError('bio'),
          ),
          validator: (v) => (v?.trim().length ?? 0) < 50 ? 'Write at least 50 characters.' : null,
        ),
        const SizedBox(height: Gaps.sm),
        TextFormField(
          key: const Key('experienceYears'),
          controller: _years,
          enabled: !locked,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(2),
          ],
          decoration: InputDecoration(
            labelText: 'Years of practice',
            errorText: fieldError('experience_years'),
          ),
          validator: (v) {
            final n = int.tryParse(v ?? '');
            return n == null || n > 80 ? 'Enter a number from 0 to 80.' : null;
          },
        ),
        const SizedBox(height: Gaps.lg),
        Row(
          children: [
            Expanded(child: Text('Education', style: text.titleSmall)),
            TextButton.icon(
              onPressed: locked || _education.length >= 10 ? null : _addEducation,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add'),
            ),
          ],
        ),
        if (_education.isEmpty)
          Text('Optional. Add your law degrees.', style: text.bodySmall)
        else
          for (final (i, e) in _education.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.school_outlined),
              title: Text(e.degree),
              subtitle: Text('${e.institution} · ${e.year}'),
              trailing: locked
                  ? null
                  : IconButton(
                      tooltip: 'Remove',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => setState(() => _education.removeAt(i)),
                    ),
            ),
      ],
    );
  }
}

class _EducationDialog extends StatefulWidget {
  const _EducationDialog();

  @override
  State<_EducationDialog> createState() => _EducationDialogState();
}

class _EducationDialogState extends State<_EducationDialog> {
  final _form = GlobalKey<FormState>();
  final _degree = TextEditingController();
  final _institution = TextEditingController();
  final _year = TextEditingController();

  @override
  void dispose() {
    _degree.dispose();
    _institution.dispose();
    _year.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Add education'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _degree,
              decoration: const InputDecoration(labelText: 'Degree', hintText: 'LL.B.'),
              validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Enter the degree.' : null,
            ),
            const SizedBox(height: Gaps.sm),
            TextFormField(
              controller: _institution,
              decoration: const InputDecoration(labelText: 'Institution'),
              validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Enter the institution.' : null,
            ),
            const SizedBox(height: Gaps.sm),
            TextFormField(
              controller: _year,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              decoration: const InputDecoration(labelText: 'Year'),
              validator: (v) {
                final y = int.tryParse(v ?? '');
                return y == null || y < 1950 || y > DateTime.now().year
                    ? 'Enter a valid year.'
                    : null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(
              context,
              Education(
                degree: _degree.text.trim(),
                institution: _institution.text.trim(),
                year: int.parse(_year.text),
              ),
            );
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}

// ---- Bar enrolment ----------------------------------------------------------------

class BarEnrolmentSectionScreen extends StatelessWidget {
  const BarEnrolmentSectionScreen({super.key});

  @override
  Widget build(BuildContext context) => _SectionLoader(
    title: OnboardingStep.barEnrolment.label,
    step: OnboardingStep.barEnrolment,
    builder: (p, s, status) => _BarForm(profile: p, state: s, status: status),
  );
}

class _BarForm extends ConsumerStatefulWidget {
  const _BarForm({required this.profile, required this.state, required this.status});

  final OwnLawyerProfile profile;
  final OnboardingStepState? state;
  final VerificationStatus status;

  @override
  ConsumerState<_BarForm> createState() => _BarFormState();
}

class _BarFormState extends ConsumerState<_BarForm> with SubmitMixin, _SectionSave {
  final _form = GlobalKey<FormState>();
  late String? _council = widget.profile.barEnrolment.barCouncilState;
  late final _number = TextEditingController(text: widget.profile.barEnrolment.enrolmentNumber);
  late String? _date = widget.profile.barEnrolment.enrolmentDate;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locked = !(widget.state?.editable ?? true);
    return LawyerFormScaffold(
      title: OnboardingStep.barEnrolment.label,
      formKey: _form,
      saving: submitting,
      failure: failure,
      locked: locked,
      onSave: () {
        if (!_form.currentState!.validate()) return;
        saveSection('bar-enrolment', {
          'bar_council_state': _council,
          'enrolment_number': _number.text.trim(),
          'enrolment_date': _date,
        });
      },
      children: [
        EditLockBanner(state: widget.state, status: widget.status),
        DropdownButtonFormField<String>(
          key: const Key('barCouncil'),
          initialValue: barCouncils.containsKey(_council) ? _council : null,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'State Bar Council'),
          items: [
            for (final e in barCouncils.entries)
              DropdownMenuItem(
                value: e.key,
                child: Text(e.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: locked ? null : (v) => setState(() => _council = v),
          validator: (v) => v == null ? 'Choose your Bar Council.' : null,
        ),
        const SizedBox(height: Gaps.md),
        TextFormField(
          key: const Key('enrolmentNumber'),
          controller: _number,
          enabled: !locked,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: 'Enrolment number',
            hintText: 'e.g. KAR/1234/2015',
            errorText: fieldError('enrolment_number'),
          ),
          validator: (v) {
            final t = v?.trim() ?? '';
            return t.length < 3 || t.length > 50 ? 'Enter 3 to 50 characters.' : null;
          },
        ),
        const SizedBox(height: Gaps.md),
        FormField<String>(
          initialValue: _date,
          validator: (_) => _date == null ? 'Choose the enrolment date.' : null,
          builder: (field) => InkWell(
            onTap: locked
                ? null
                : () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: context,
                      firstDate: DateTime(1950),
                      lastDate: now,
                      initialDate: _date == null ? DateTime(now.year - 5) : DateTime.parse(_date!),
                    );
                    if (picked != null) setState(() => _date = Fmt.isoDate(picked));
                  },
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: 'Enrolment date',
                errorText: field.errorText ?? fieldError('enrolment_date'),
                suffixIcon: const Icon(Icons.event_outlined),
              ),
              child: Text(_date == null ? 'Choose a date' : Fmt.dateLong(DateTime.parse(_date!))),
            ),
          ),
        ),
      ],
    );
  }
}

// ---- Jurisdiction ----------------------------------------------------------------

class JurisdictionSectionScreen extends StatelessWidget {
  const JurisdictionSectionScreen({super.key});

  @override
  Widget build(BuildContext context) => _SectionLoader(
    title: OnboardingStep.jurisdiction.label,
    step: OnboardingStep.jurisdiction,
    builder: (p, s, status) => _JurisdictionForm(profile: p, state: s, status: status),
  );
}

class _JurisdictionForm extends ConsumerStatefulWidget {
  const _JurisdictionForm({required this.profile, required this.state, required this.status});

  final OwnLawyerProfile profile;
  final OnboardingStepState? state;
  final VerificationStatus status;

  @override
  ConsumerState<_JurisdictionForm> createState() => _JurisdictionFormState();
}

class _JurisdictionFormState extends ConsumerState<_JurisdictionForm>
    with SubmitMixin, _SectionSave {
  late final List<String> _courts = [...widget.profile.jurisdiction.courts];
  late final Set<String> _states = {...widget.profile.jurisdiction.practiceStates};
  final _court = TextEditingController();
  String? _localError;

  @override
  void dispose() {
    _court.dispose();
    super.dispose();
  }

  void _addCourt() {
    final c = _court.text.trim();
    if (c.length < 3 || _courts.contains(c) || _courts.length >= 20) return;
    setState(() {
      _courts.add(c);
      _court.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final locked = !(widget.state?.editable ?? true);
    final text = Theme.of(context).textTheme;
    return LawyerFormScaffold(
      title: OnboardingStep.jurisdiction.label,
      saving: submitting,
      failure: failure,
      locked: locked,
      onSave: () {
        if (_courts.isEmpty || _states.isEmpty) {
          setState(() => _localError = 'Add at least one court and one state.');
          return;
        }
        setState(() => _localError = null);
        saveSection('jurisdiction', {'courts': _courts, 'practice_states': _states.toList()});
      },
      children: [
        EditLockBanner(state: widget.state, status: widget.status),
        Text('Courts', style: text.titleSmall),
        const SizedBox(height: Gaps.sm),
        Wrap(
          spacing: Gaps.sm,
          runSpacing: Gaps.sm,
          children: [
            for (final c in _courts)
              InputChip(
                label: Text(c),
                onDeleted: locked ? null : () => setState(() => _courts.remove(c)),
              ),
          ],
        ),
        if (!locked)
          TextField(
            key: const Key('courtField'),
            controller: _court,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Add a court',
              hintText: 'e.g. Bombay High Court',
              suffixIcon: IconButton(
                key: const Key('addCourt'),
                tooltip: 'Add',
                icon: const Icon(Icons.add_rounded),
                onPressed: _addCourt,
              ),
            ),
            onSubmitted: (_) => _addCourt(),
          ),
        const SizedBox(height: Gaps.lg),
        Text('States where you practise', style: text.titleSmall),
        const SizedBox(height: Gaps.sm),
        Wrap(
          spacing: Gaps.sm,
          runSpacing: Gaps.sm,
          children: [
            for (final e in indianStates.entries)
              FilterChip(
                label: Text(e.value),
                selected: _states.contains(e.key),
                onSelected: locked
                    ? null
                    : (on) => setState(() => on ? _states.add(e.key) : _states.remove(e.key)),
              ),
          ],
        ),
        if (_localError != null)
          Padding(
            padding: const EdgeInsets.only(top: Gaps.sm),
            child: Text(_localError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
      ],
    );
  }
}

// ---- Office ------------------------------------------------------------------------

class OfficeSectionScreen extends StatelessWidget {
  const OfficeSectionScreen({super.key});

  @override
  Widget build(BuildContext context) => _SectionLoader(
    title: OnboardingStep.office.label,
    step: OnboardingStep.office,
    builder: (p, s, status) => _OfficeForm(profile: p, state: s, status: status),
  );
}

class _OfficeForm extends ConsumerStatefulWidget {
  const _OfficeForm({required this.profile, required this.state, required this.status});

  final OwnLawyerProfile profile;
  final OnboardingStepState? state;
  final VerificationStatus status;

  @override
  ConsumerState<_OfficeForm> createState() => _OfficeFormState();
}

class _OfficeFormState extends ConsumerState<_OfficeForm> with SubmitMixin, _SectionSave {
  final _form = GlobalKey<FormState>();
  late final OfficeAddress _a = widget.profile.office?.address ?? const OfficeAddress();
  late final _line1 = TextEditingController(text: _a.line1);
  late final _line2 = TextEditingController(text: _a.line2);
  late final _city = TextEditingController(text: _a.city);
  late final _postal = TextEditingController(text: _a.postalCode);
  late String? _state = indianStates.values.contains(_a.state) ? _a.state : null;

  @override
  void dispose() {
    for (final c in [_line1, _line2, _city, _postal]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locked = !(widget.state?.editable ?? true);
    final office = widget.profile.office;
    return LawyerFormScaffold(
      title: OnboardingStep.office.label,
      formKey: _form,
      saving: submitting,
      failure: failure,
      locked: locked,
      onSave: () {
        if (!_form.currentState!.validate()) return;
        saveSection('office', {
          'address': {
            'line1': _line1.text.trim(),
            'line2': _line2.text.trim().isEmpty ? null : _line2.text.trim(),
            'city': _city.text.trim(),
            'state': _state,
            'postal_code': _postal.text.trim(),
          },
          // The office's time zone sets the lawyer's working day.
          'timezone': office?.timezone ?? 'Asia/Kolkata',
          'location': ?office?.location,
        });
      },
      children: [
        EditLockBanner(state: widget.state, status: widget.status),
        Text(
          'Needed for in-person consultations. Only the city is shown to clients.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: Gaps.md),
        TextFormField(
          key: const Key('officeLine1'),
          controller: _line1,
          enabled: !locked,
          decoration: InputDecoration(
            labelText: 'Address line 1',
            errorText: fieldError('address.line1'),
          ),
          validator: (v) => (v?.trim().length ?? 0) < 3 ? 'Enter the address.' : null,
        ),
        const SizedBox(height: Gaps.md),
        TextFormField(
          controller: _line2,
          enabled: !locked,
          decoration: const InputDecoration(labelText: 'Address line 2 (optional)'),
        ),
        const SizedBox(height: Gaps.md),
        TextFormField(
          key: const Key('officeCity'),
          controller: _city,
          enabled: !locked,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'City'),
          validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Enter the city.' : null,
        ),
        const SizedBox(height: Gaps.md),
        DropdownButtonFormField<String>(
          key: const Key('officeState'),
          initialValue: _state,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'State'),
          items: [
            for (final name in indianStates.values)
              DropdownMenuItem(value: name, child: Text(name)),
          ],
          onChanged: locked ? null : (v) => setState(() => _state = v),
          validator: (v) => v == null ? 'Choose the state.' : null,
        ),
        const SizedBox(height: Gaps.md),
        TextFormField(
          key: const Key('officePin'),
          controller: _postal,
          enabled: !locked,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          decoration: InputDecoration(
            labelText: 'PIN code',
            errorText: fieldError('address.postal_code'),
          ),
          validator: (v) =>
              RegExp(r'^[1-9][0-9]{5}$').hasMatch(v ?? '') ? null : 'Enter a 6-digit PIN code.',
        ),
      ],
    );
  }
}

// ---- Consultation types ------------------------------------------------------------

class ConsultationTypesSectionScreen extends StatelessWidget {
  const ConsultationTypesSectionScreen({super.key});

  @override
  Widget build(BuildContext context) => _SectionLoader(
    title: OnboardingStep.consultationTypes.label,
    step: OnboardingStep.consultationTypes,
    builder: (p, s, status) => _ModesForm(profile: p, state: s, status: status),
  );
}

class _ModesForm extends ConsumerStatefulWidget {
  const _ModesForm({required this.profile, required this.state, required this.status});

  final OwnLawyerProfile profile;
  final OnboardingStepState? state;
  final VerificationStatus status;

  @override
  ConsumerState<_ModesForm> createState() => _ModesFormState();
}

class _ModesFormState extends ConsumerState<_ModesForm> with SubmitMixin, _SectionSave {
  late final Set<ConsultationMode> _modes = {...widget.profile.consultationModes};

  @override
  Widget build(BuildContext context) {
    final locked = !(widget.state?.editable ?? true);
    return LawyerFormScaffold(
      title: OnboardingStep.consultationTypes.label,
      saving: submitting,
      failure: failure,
      locked: locked || _modes.isEmpty,
      onSave: () => saveSection('consultation-types', {
        'modes': [for (final m in _modes) m.wire],
      }),
      children: [
        EditLockBanner(state: widget.state, status: widget.status),
        Text(
          'How clients can consult you. In-person consultations need an office address.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: Gaps.md),
        for (final m in ConsultationMode.values)
          if (m != ConsultationMode.unknown)
            CheckboxListTile(
              key: ValueKey('mode-${m.wire}'),
              value: _modes.contains(m),
              secondary: Icon(modeIcon(m)),
              title: Text(m.label),
              onChanged: locked
                  ? null
                  : (on) => setState(() => on == true ? _modes.add(m) : _modes.remove(m)),
            ),
      ],
    );
  }
}

// ---- Practice areas ----------------------------------------------------------------

class PracticeAreasScreen extends StatelessWidget {
  const PracticeAreasScreen({super.key});

  @override
  Widget build(BuildContext context) => _SectionLoader(
    title: OnboardingStep.practiceAreas.label,
    step: OnboardingStep.practiceAreas,
    builder: (p, s, status) => _PracticeAreasForm(profile: p, state: s, status: status),
  );
}

class _PracticeAreasForm extends ConsumerStatefulWidget {
  const _PracticeAreasForm({required this.profile, required this.state, required this.status});

  final OwnLawyerProfile profile;
  final OnboardingStepState? state;
  final VerificationStatus status;

  @override
  ConsumerState<_PracticeAreasForm> createState() => _PracticeAreasFormState();
}

class _PracticeAreasFormState extends ConsumerState<_PracticeAreasForm>
    with SubmitMixin, _SectionSave {
  /// Category ID → years of experience (null when not given).
  late final Map<String, int?> _selected = {
    for (final a in widget.profile.practiceAreas) a.category.id: a.yearsExperience,
  };
  late String? _primary = widget.profile.practiceAreas
      .where((a) => a.isPrimary)
      .firstOrNull
      ?.category
      .id;
  String? _localError;

  void _toggle(Category c, bool on) => setState(() {
    if (on && _selected.length < 10) {
      _selected[c.id] = null;
      _primary ??= c.id;
    } else if (!on) {
      _selected.remove(c.id);
      if (_primary == c.id) _primary = _selected.keys.firstOrNull;
    }
  });

  @override
  Widget build(BuildContext context) {
    final locked = !(widget.state?.editable ?? true);
    final categories = ref.watch(categoriesProvider);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return LawyerFormScaffold(
      title: OnboardingStep.practiceAreas.label,
      saving: submitting,
      failure: failure,
      locked: locked,
      onSave: () {
        if (_selected.isEmpty || _primary == null) {
          setState(() => _localError = 'Choose at least one area and mark one as primary.');
          return;
        }
        setState(() => _localError = null);
        saveSection('practice-areas', {
          'areas': [
            for (final e in _selected.entries)
              {'category_id': e.key, 'is_primary': e.key == _primary, 'years_experience': e.value},
          ],
        });
      },
      children: [
        EditLockBanner(state: widget.state, status: widget.status),
        Text('Choose up to 10 areas and mark your main one as primary.', style: text.bodyMedium),
        const SizedBox(height: Gaps.md),
        AsyncView(
          inline: true,
          value: categories,
          onRetry: () => ref.invalidate(categoriesProvider),
          data: (tree) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final c in [
                for (final top in tree) ...[top, ...top.children],
              ])
                Card(
                  margin: const EdgeInsets.only(bottom: Gaps.sm),
                  child: Column(
                    children: [
                      CheckboxListTile(
                        key: ValueKey('area-${c.slug}'),
                        value: _selected.containsKey(c.id),
                        title: Text(c.name),
                        subtitle: tree.contains(c) ? null : const Text('Subcategory'),
                        onChanged: locked ? null : (on) => _toggle(c, on ?? false),
                      ),
                      if (_selected.containsKey(c.id))
                        Padding(
                          padding: const EdgeInsets.fromLTRB(Gaps.md, 0, Gaps.md, Gaps.sm),
                          child: Row(
                            children: [
                              ChoiceChip(
                                key: ValueKey('primary-${c.slug}'),
                                label: const Text('Primary'),
                                selected: _primary == c.id,
                                onSelected: locked ? null : (_) => setState(() => _primary = c.id),
                              ),
                              const SizedBox(width: Gaps.md),
                              Expanded(
                                child: DropdownButtonFormField<int?>(
                                  initialValue: _selected[c.id],
                                  decoration: const InputDecoration(
                                    labelText: 'Years in this area',
                                    isDense: true,
                                  ),
                                  items: [
                                    const DropdownMenuItem(value: null, child: Text('Not given')),
                                    for (final y in [1, 2, 3, 5, 7, 10, 15, 20, 25, 30])
                                      DropdownMenuItem(value: y, child: Text(Fmt.years(y))),
                                  ],
                                  onChanged: locked
                                      ? null
                                      : (v) => setState(() => _selected[c.id] = v),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (_localError != null)
          Text(
            _localError!,
            key: const Key('areasError'),
            style: TextStyle(color: scheme.error),
          ),
      ],
    );
  }
}

// ---- Languages ---------------------------------------------------------------------

const _proficiency = {'NATIVE': 'Native', 'FLUENT': 'Fluent', 'CONVERSATIONAL': 'Conversational'};

class LanguagesScreen extends StatelessWidget {
  const LanguagesScreen({super.key});

  @override
  Widget build(BuildContext context) => _SectionLoader(
    title: OnboardingStep.languages.label,
    step: OnboardingStep.languages,
    builder: (p, s, status) => _LanguagesForm(profile: p, state: s, status: status),
  );
}

class _LanguagesForm extends ConsumerStatefulWidget {
  const _LanguagesForm({required this.profile, required this.state, required this.status});

  final OwnLawyerProfile profile;
  final OnboardingStepState? state;
  final VerificationStatus status;

  @override
  ConsumerState<_LanguagesForm> createState() => _LanguagesFormState();
}

class _LanguagesFormState extends ConsumerState<_LanguagesForm> with SubmitMixin, _SectionSave {
  /// Language code → proficiency (null when not given).
  late final Map<String, String?> _languages = {
    for (final l in widget.profile.languages) l.code: l.proficiency,
  };

  @override
  Widget build(BuildContext context) {
    final locked = !(widget.state?.editable ?? true);
    return LawyerFormScaffold(
      title: OnboardingStep.languages.label,
      saving: submitting,
      failure: failure,
      locked: locked || _languages.isEmpty,
      onSave: () => saveSection('languages', {
        'languages': [
          for (final e in _languages.entries) {'code': e.key, 'proficiency': e.value},
        ],
      }),
      children: [
        EditLockBanner(state: widget.state, status: widget.status),
        Text(
          'Languages you can consult in (up to 10). Clients can filter by language.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: Gaps.md),
        for (final e in consultationLanguages.entries)
          Card(
            margin: const EdgeInsets.only(bottom: Gaps.xs + 2),
            child: Column(
              children: [
                CheckboxListTile(
                  key: ValueKey('lang-${e.key}'),
                  value: _languages.containsKey(e.key),
                  title: Text(e.value),
                  onChanged: locked
                      ? null
                      : (on) => setState(() {
                          if (on == true && _languages.length < 10) {
                            _languages[e.key] = null;
                          } else if (on != true) {
                            _languages.remove(e.key);
                          }
                        }),
                ),
                if (_languages.containsKey(e.key))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Gaps.md, 0, Gaps.md, Gaps.sm),
                    child: Wrap(
                      spacing: Gaps.sm,
                      children: [
                        for (final p in _proficiency.entries)
                          ChoiceChip(
                            label: Text(p.value),
                            selected: _languages[e.key] == p.key,
                            onSelected: locked
                                ? null
                                : (on) => setState(() => _languages[e.key] = on ? p.key : null),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
