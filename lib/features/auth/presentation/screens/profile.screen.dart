import 'package:async_provider_go/core/widgets/error_view.dart';
import 'package:async_provider_go/features/auth/domain/models/user_profile.model.dart';
import 'package:async_provider_go/features/auth/presentation/providers/auth.provider.dart';
import 'package:async_provider_go/features/auth/presentation/providers/profile.provider.dart';
import 'package:async_provider_go/features/auth/presentation/widgets/profile_shimmer.widget.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

/// Full profile management screen.
///
/// Passive view — all logic is delegated to [ProfileProvider] and [AuthProvider].
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final AuthProvider _authProvider;
  late final ProfileProvider _profileProvider;

  final _nameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _imagePicker = ImagePicker();

  /// Local preview shown immediately after picking, before upload completes.
  XFile? _pickedFile;
  bool _nameInitialized = false;

  @override
  void initState() {
    super.initState();
    _authProvider = context.read<AuthProvider>();
    _profileProvider = context.read<ProfileProvider>();
    _profileProvider.addListener(_onProfileStateChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) => _loadProfile());
  }

  @override
  void dispose() {
    _profileProvider.removeListener(_onProfileStateChanged);
    _nameController.dispose();
    super.dispose();
  }

  // ── State listener ─────────────────────────────────────────────────────────

  void _onProfileStateChanged() {
    final state = _profileProvider.state;
    // Pre-fill the name field once when the profile first loads.
    if (state is ProfileLoaded && !_nameInitialized) {
      _nameController.text = state.profile.displayName;
      _nameInitialized = true;
    }
    // Clear local preview once upload completes.
    if (state is ProfileLoaded && !state.isUploadingAvatar && _pickedFile != null) {
      setState(() => _pickedFile = null);
    }
  }

  // ── Actions ────────────────────────────────────────────────────────────────

  void _loadProfile() {
    final userId = _authProvider.currentUser?.id;
    if (userId != null) _profileProvider.loadProfile(userId);
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
  }

  Future<void> _saveName() async {
    if (!_formKey.currentState!.validate()) return;
    final userId = _authProvider.currentUser?.id;
    if (userId == null) return;

    final error = await _profileProvider.updateDisplayName(
      userId,
      _nameController.text,
    );
    if (error != null) _showError(error);
  }

  Future<void> _pickAvatar(ImageSource source) async {
    Navigator.pop(context); // close bottom sheet
    final file = await _imagePicker.pickImage(source: source, imageQuality: 90);
    if (file == null || !mounted) return;

    setState(() => _pickedFile = file);

    final userId = _authProvider.currentUser?.id;
    if (userId == null) return;

    final error = await _profileProvider.uploadAvatar(userId, file);
    if (error != null) {
      setState(() => _pickedFile = null); // clear preview on failure
      _showError(error);
    }
  }

  Future<void> _removeAvatar() async {
    Navigator.pop(context); // close bottom sheet
    final userId = _authProvider.currentUser?.id;
    if (userId == null) return;

    final error = await _profileProvider.removeAvatar(userId);
    if (error != null) _showError(error);
  }

  void _showAvatarBottomSheet(bool hasAvatar) {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => _pickAvatar(ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take photo'),
              onTap: () => _pickAvatar(ImageSource.camera),
            ),
            if (hasAvatar)
              ListTile(
                leading: Icon(
                  Icons.delete_outline,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(
                  'Remove photo',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                onTap: _removeAvatar,
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      _authProvider.logout();
    }
  }

  Future<void> _confirmDeleteAccount(String userId) async {
    final confirmController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) => AlertDialog(
          title: const Text('Delete Account'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This is permanent and cannot be undone. '
                'All your data and posts will be deleted.',
              ),
              const SizedBox(height: 16),
              const Text('Type DELETE to confirm:'),
              const SizedBox(height: 8),
              TextField(
                controller: confirmController,
                decoration: const InputDecoration(border: OutlineInputBorder()),
                onChanged: (_) => setDialogState(() {}),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: confirmController.text == 'DELETE'
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
              ),
              child: const Text('Delete Account'),
            ),
          ],
        ),
      ),
    );

    confirmController.dispose();

    if (confirmed == true && mounted) {
      final error = await _profileProvider.deleteAccount(userId);
      if (error != null) _showError(error);
      // On success: Supabase fires SIGNED_OUT → AuthProvider stream →
      // AuthUnauthenticated → GoRouter redirect → /login
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final profileState = context.watch<ProfileProvider>().state;
    final authUser = context.watch<AuthProvider>().currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: switch (profileState) {
        ProfileInitial() || ProfileLoading() => const ProfileShimmer(),
        ProfileError(message: var m) => ErrorView(
          message: m,
          onRetry: _loadProfile,
          // ↓ add this
          onLogout: _confirmLogout,
        ),
        ProfileLoaded(
          profile: var profile,
          isUploadingAvatar: var isUploadingAvatar,
          isSavingName: var isSavingName,
          isDeletingAccount: var isDeletingAccount,
        ) =>
          AbsorbPointer(
            absorbing: isDeletingAccount,
            child: Stack(
              children: [
                _buildContent(
                  context,
                  profile: profile,
                  userId: authUser?.id ?? '',
                  email: authUser?.email ?? '',
                  isUploadingAvatar: isUploadingAvatar,
                  isSavingName: isSavingName,
                  isDeletingAccount: isDeletingAccount,
                ),
                if (isDeletingAccount)
                  const Center(child: CircularProgressIndicator()),
              ],
            ),
          ),
      },
    );
  }

  Widget _buildContent(
    BuildContext context, {
    required UserProfile profile,
    required String userId,
    required String email,
    required bool isUploadingAvatar,
    required bool isSavingName,
    required bool isDeletingAccount,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Avatar ──────────────────────────────────────────────────────
            _buildAvatarSection(
              profile: profile,
              isUploadingAvatar: isUploadingAvatar,
            ),
            const SizedBox(height: 32),

            // ── Display name ─────────────────────────────────────────────────
            Text(
              'Display Name',
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(color: Colors.grey[600]),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Enter your display name',
              ),
              enabled: !isSavingName && !isDeletingAccount,
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.length < 2) return 'At least 2 characters required.';
                if (t.length > 50) return 'Max 50 characters.';
                return null;
              },
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: isSavingName || isDeletingAccount ? null : _saveName,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: isSavingName
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save Name'),
              ),
            ),
            const SizedBox(height: 24),

            // ── Email (read-only) ────────────────────────────────────────────
            Text(
              'Email',
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(color: Colors.grey[600]),
            ),
            const SizedBox(height: 4),
            Text(
              email,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 40),

            // ── Logout ───────────────────────────────────────────────────────
            OutlinedButton(
              onPressed: isDeletingAccount ? null : _confirmLogout,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 4),
                child: Text('Log out'),
              ),
            ),
            const SizedBox(height: 12),

            // ── Delete account ───────────────────────────────────────────────
            OutlinedButton(
              onPressed: isDeletingAccount
                  ? null
                  : () => _confirmDeleteAccount(userId),
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
                side: BorderSide(color: Theme.of(context).colorScheme.error),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 4),
                child: Text('Delete Account'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarSection({
    required UserProfile profile,
    required bool isUploadingAvatar,
  }) {
    final hasAvatar = profile.avatarUrl != null;

    return Center(
      child: GestureDetector(
        onTap: isUploadingAvatar
            ? null
            : () => _showAvatarBottomSheet(hasAvatar),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Avatar
            CircleAvatar(
              radius: 48,
              backgroundColor:
                  Theme.of(context).colorScheme.primary.withOpacity(0.1),
              child: _buildAvatarChild(profile),
            ),

            // Upload overlay
            if (isUploadingAvatar)
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: Colors.black45,
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              ),

            // Camera badge
            if (!isUploadingAvatar)
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.camera_alt,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarChild(UserProfile profile) {
    // 1. Local preview (picked but not yet uploaded)
    if (_pickedFile != null) {
      return ClipOval(
        child: Image.network(
          _pickedFile!.path,
          width: 96,
          height: 96,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _defaultAvatarIcon(),
        ),
      );
    }

    // 2. Remote avatar via CachedNetworkImage
    final url = profile.cachedAvatarUrl;
    if (url != null) {
      return ClipOval(
        child: CachedNetworkImage(
          imageUrl: url,
          width: 96,
          height: 96,
          fit: BoxFit.cover,
          placeholder: (_, __) => const CircularProgressIndicator(),
          errorWidget: (_, __, ___) => _defaultAvatarIcon(),
        ),
      );
    }

    // 3. Default icon
    return _defaultAvatarIcon();
  }

  Widget _defaultAvatarIcon() => Icon(
        Icons.person,
        size: 48,
        color: Theme.of(context).colorScheme.primary,
      );
}