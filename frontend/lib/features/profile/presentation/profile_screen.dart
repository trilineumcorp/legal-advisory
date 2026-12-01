import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_messages.dart';
import '../../../core/format/formatters.dart';
import '../../../core/reference/india.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/validators.dart';
import '../../auth/presentation/widgets/submit_mixin.dart';
import '../application/profile_providers.dart';
import '../data/profile_models.dart';
import '../data/profile_repository.dart';
import 'widgets/profile_avatar.dart';

/// Picks an image for the profile photo; replaceable in tests.
final imagePickerProvider = Provider<ImagePicker>((ref) => ImagePicker());

const _genders = {
  'FEMALE': 'Female',
  'MALE': 'Male',
  'NON_BINARY': 'Non-binary',
  'UNDISCLOSED': 'Prefer not to say',
};

/// Edits the client profile (`PUT /me`, guarded by the ETag).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: switch (me) {
        // Rebuild the form when a new version arrives (after save or reload).
        AsyncData(:final value) => _ProfileForm(key: ValueKey(value.etag ?? value.me), data: value),
        AsyncError(:final error) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(meProvider),
        ),
        _ => const SkeletonList(count: 3, avatar: false, lines: 3),
      },
    );
  }
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({super.key, required this.data});

  final VersionedMe data;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> with SubmitMixin {
  final _form = GlobalKey<FormState>();
  late final Me _me = widget.data.me;
  late final _name = TextEditingController(text: _me.fullName);
  late final _line1 = TextEditingController(text: _me.profile?.address?.line1);
  late final _line2 = TextEditingController(text: _me.profile?.address?.line2);
  late final _city = TextEditingController(text: _me.profile?.address?.city);
  late final _postal = TextEditingController(text: _me.profile?.address?.postalCode);
  late String? _state = _initialState();
  late final Set<String> _languages = {...?_me.profile?.preferredLanguages};
  late String? _dob = _me.profile?.dateOfBirth;
  late String? _gender = _me.profile?.gender;
  bool _uploading = false;
  ErrorDisplay? _photoError;

  /// The stored state as one of the dropdown's names (address.state is free text).
  String? _initialState() {
    final s = _me.profile?.address?.state;
    if (s == null || s.isEmpty) return null;
    final byCode = indianStates[s];
    if (byCode != null) return byCode;
    return indianStates.values.firstWhere(
      (n) => n.toLowerCase() == s.toLowerCase(),
      orElse: () => s,
    );
  }

  @override
  void dispose() {
    for (final c in [_name, _line1, _line2, _city, _postal]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final ok = await submit(() async {
      await ref
          .read(profileRepositoryProvider)
          .update(
            ProfileUpdate(
              fullName: _name.text,
              line1: _line1.text,
              line2: _line2.text,
              city: _city.text,
              state: _state!,
              postalCode: _postal.text,
              preferredLanguages: _languages.toList(),
              dateOfBirth: _dob,
              gender: _gender,
              locale: _me.locale,
              timezone: _me.timezone,
            ),
            etag: widget.data.etag,
          );
    });
    if (!ok || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile saved')));
    ref.invalidate(meProvider);
    // The name shown across the app comes from the session user.
    await ref.read(authControllerProvider.notifier).refreshUser();
  }

  Future<void> _pickPhoto() async {
    final file = await ref
        .read(imagePickerProvider)
        .pickImage(source: ImageSource.gallery, maxWidth: 1024, maxHeight: 1024, imageQuality: 85);
    if (file == null || !mounted) return;
    final name = file.name.toLowerCase();
    final type =
        file.mimeType ??
        (name.endsWith('.png')
            ? 'image/png'
            : name.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg');
    setState(() {
      _uploading = true;
      _photoError = null;
    });
    try {
      await ref.read(profileRepositoryProvider).uploadAvatar(await file.readAsBytes(), type);
      ref.invalidate(meProvider);
    } on Object catch (e) {
      if (mounted) setState(() => _photoError = describeError(e));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _removePhoto() async {
    setState(() => _uploading = true);
    try {
      await ref.read(profileRepositoryProvider).removeAvatar();
      ref.invalidate(meProvider);
    } on Object catch (e) {
      if (mounted) setState(() => _photoError = describeError(e));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final avatar = _me.profile?.avatar;
    final failure = this.failure;
    final stale =
        failureException is ApiException && (failureException! as ApiException).status == 412;

    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(Gaps.md),
        children: [
          ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Stack(
                    children: [
                      ProfileAvatar(name: _me.fullName, url: avatar?.url, size: 104),
                      if (_uploading)
                        const Positioned.fill(child: Center(child: CircularProgressIndicator())),
                    ],
                  ),
                ),
                const SizedBox(height: Gaps.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: _uploading ? null : _pickPhoto,
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: Text(avatar == null ? 'Add photo' : 'Change photo'),
                    ),
                    if (avatar != null)
                      TextButton(
                        onPressed: _uploading ? null : _removePhoto,
                        child: const Text('Remove'),
                      ),
                  ],
                ),
                if (_photoError != null) MessageBanner.error(_photoError!),
                if (_me.profile?.completed == false)
                  const Padding(
                    padding: EdgeInsets.only(top: Gaps.sm),
                    child: MessageBanner(
                      tone: BannerTone.info,
                      title: 'Complete your profile',
                      message: 'Add your name and city so lawyers know who they are advising.',
                    ),
                  ),
                const SizedBox(height: Gaps.lg),
                Text('Personal details', style: text.titleMedium),
                const SizedBox(height: Gaps.sm + 4),
                TextFormField(
                  key: const Key('profileName'),
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'Full name',
                    errorText: fieldError('full_name'),
                  ),
                  validator: AuthValidators.fullName,
                ),
                const SizedBox(height: Gaps.md),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppTheme.radius),
                        onTap: () async {
                          final now = DateTime.now();
                          final last = DateTime(now.year - 13, now.month, now.day);
                          final initial = _dob == null
                              ? DateTime(now.year - 30)
                              : DateTime.parse(_dob!);
                          final picked = await showDatePicker(
                            context: context,
                            firstDate: DateTime(1900),
                            lastDate: last,
                            initialDate: initial.isAfter(last) ? last : initial,
                          );
                          if (picked != null) setState(() => _dob = Fmt.isoDate(picked));
                        },
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Date of birth',
                            errorText: fieldError('profile.date_of_birth'),
                            suffixIcon: _dob == null
                                ? const Icon(Icons.event_outlined)
                                : IconButton(
                                    tooltip: 'Clear',
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: () => setState(() => _dob = null),
                                  ),
                          ),
                          child: Text(
                            _dob == null ? 'Not set' : Fmt.dateLong(DateTime.parse(_dob!)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Gaps.md),
                DropdownButtonFormField<String?>(
                  initialValue: _gender,
                  decoration: const InputDecoration(labelText: 'Gender (optional)'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Not set')),
                    for (final e in _genders.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => setState(() => _gender = v),
                ),
                const SizedBox(height: Gaps.lg),
                Text('Address', style: text.titleMedium),
                Text(
                  'Your city helps us show lawyers near you. Your address is never shared publicly.',
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: Gaps.sm + 4),
                TextFormField(
                  controller: _line1,
                  decoration: const InputDecoration(labelText: 'Address line 1 (optional)'),
                  inputFormatters: [LengthLimitingTextInputFormatter(200)],
                ),
                const SizedBox(height: Gaps.md),
                TextFormField(
                  controller: _line2,
                  decoration: const InputDecoration(labelText: 'Address line 2 (optional)'),
                  inputFormatters: [LengthLimitingTextInputFormatter(200)],
                ),
                const SizedBox(height: Gaps.md),
                TextFormField(
                  key: const Key('profileCity'),
                  controller: _city,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'City',
                    errorText: fieldError('profile.address.city'),
                  ),
                  inputFormatters: [LengthLimitingTextInputFormatter(100)],
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter your city.' : null,
                ),
                const SizedBox(height: Gaps.md),
                DropdownButtonFormField<String>(
                  key: const Key('profileState'),
                  initialValue: indianStates.values.contains(_state) ? _state : null,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'State'),
                  items: [
                    for (final name in indianStates.values)
                      DropdownMenuItem(value: name, child: Text(name)),
                  ],
                  onChanged: (v) => setState(() => _state = v),
                  validator: (v) => v == null ? 'Choose your state.' : null,
                ),
                const SizedBox(height: Gaps.md),
                TextFormField(
                  controller: _postal,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  decoration: InputDecoration(
                    labelText: 'PIN code (optional)',
                    errorText: fieldError('profile.address.postal_code'),
                  ),
                  validator: (v) =>
                      (v == null || v.isEmpty || RegExp(r'^[1-9][0-9]{5}$').hasMatch(v))
                      ? null
                      : 'Enter a 6-digit PIN code.',
                ),
                const SizedBox(height: Gaps.lg),
                Text('Languages for consultations', style: text.titleMedium),
                const SizedBox(height: Gaps.sm),
                Wrap(
                  spacing: Gaps.sm,
                  runSpacing: Gaps.sm,
                  children: [
                    for (final e in consultationLanguages.entries)
                      FilterChip(
                        label: Text(e.value),
                        selected: _languages.contains(e.key),
                        onSelected: (on) => setState(() {
                          if (on && _languages.length < 10) {
                            _languages.add(e.key);
                          } else {
                            _languages.remove(e.key);
                          }
                        }),
                      ),
                  ],
                ),
                if (failure != null) ...[
                  const SizedBox(height: Gaps.md),
                  MessageBanner.error(
                    failure,
                    action: stale
                        ? TextButton(
                            onPressed: () => ref.invalidate(meProvider),
                            child: const Text('Load latest'),
                          )
                        : null,
                  ),
                ],
                const SizedBox(height: Gaps.lg),
                LoadingButton(
                  key: const Key('saveProfile'),
                  label: 'Save changes',
                  loading: submitting,
                  onPressed: _save,
                ),
                const SizedBox(height: Gaps.lg),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
