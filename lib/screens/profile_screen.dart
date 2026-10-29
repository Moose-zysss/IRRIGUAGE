import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'package:provider/provider.dart';

import '../providers/history_provider.dart';
import '../services/auth_service.dart';
import '../widgets/app_notice.dart';
import '../widgets/app_ui.dart';

class ProfileScreen extends StatefulWidget {
  final User user;

  const ProfileScreen({super.key, required this.user});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _sendingVerification = false;

  /// Always read the freshest user object (names and verification can change).
  User get _user => FirebaseAuth.instance.currentUser ?? widget.user;

  @override
  void initState() {
    super.initState();
    _refreshUser();
  }

  Future<void> _refreshUser() async {
    try {
      await FirebaseAuth.instance.currentUser?.reload();
    } catch (_) {
      // Offline or expired session: keep showing what we already have.
    }
    if (mounted) setState(() {});
  }

  // ------------------------------------------------------------- helpers

  bool _hasProvider(String id) =>
      _user.providerData.any((info) => info.providerId == id);

  bool get _usesPassword => _hasProvider('password');

  bool get _usesGoogle => _hasProvider('google.com');

  String get _displayName {
    final name = _user.displayName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final email = _user.email?.trim();
    if (email != null && email.isNotEmpty) return email;
    return 'User';
  }

  String get _initial => _displayName[0].toUpperCase();

  String get _signInMethod {
    final names = <String>[];
    for (final info in _user.providerData) {
      switch (info.providerId) {
        case 'google.com':
          names.add('Google');
        case 'password':
          names.add('Email and password');
        case 'phone':
          names.add('Phone number');
        default:
          names.add(info.providerId);
      }
    }
    return names.isEmpty ? 'Unknown' : names.join(', ');
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Not available';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final d = date.toLocal();
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }

  void _toast(String message, {bool error = false}) =>
      error ? AppNotice.error(message) : AppNotice.success(message);

  // ------------------------------------------------------------- actions

  Future<void> _editName() async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _EditNameDialog(user: _user),
    );
    if (changed == true && mounted) {
      setState(() {});
      _toast('Name updated');
    }
  }

  Future<void> _changePassword() async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _ChangePasswordDialog(user: _user),
    );
    if (changed == true && mounted) _toast('Password changed');
  }

  Future<void> _sendVerification() async {
    setState(() => _sendingVerification = true);
    try {
      await _user.sendEmailVerification();
      if (mounted) _toast('Verification email sent to ${_user.email}');
    } catch (e) {
      if (mounted) _toast(_authMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _sendingVerification = false);
    }
  }

  Future<void> _confirmSignOut() async {
    final ok = await AppDialog.confirm(
      context,
      title: 'Sign out?',
      message: 'You’ll need to sign in again to use the app.',
      confirmLabel: 'Sign out',
      destructive: true,
    );
    if (!ok) return;

    // Disconnects the device, signs out of Google AND Firebase.
    await AuthService().signOut();
    if (!mounted) return;
    context.read<HistoryProvider>().reset(); // drop the old account's history
    // Clear the whole stack so Back can’t return to a signed-in screen.
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }

  // --------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    return SubPageScaffold(
      title: 'Profile',
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
        children: [
          _buildIdentity(),
          const SizedBox(height: 28),
          const AppSectionLabel('Account details'),
          _buildDetailsCard(),
          if (_usesPassword || _usesGoogle) ...[
            const SizedBox(height: 24),
            const AppSectionLabel('Security'),
            _buildSecurityCard(),
          ],
          const SizedBox(height: 32),
          _buildSignOut(),
        ],
      ),
    );
  }

  Widget _buildIdentity() {
    final photo = _user.photoURL;
    final hasPhoto = photo != null && photo.isNotEmpty;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppPalette.of(context).muted, width: 2),
          ),
          child: CircleAvatar(
            radius: 52,
            backgroundColor: AppPalette.of(
              context,
            ).surface.withValues(alpha: 0.2),
            backgroundImage:
                hasPhoto ? CachedNetworkImageProvider(photo) : null,
            child:
                hasPhoto
                    ? null
                    : Text(
                      _initial,
                      style: TextStyle(
                        fontSize: 42,
                        fontWeight: FontWeight.bold,
                        color: AppPalette.of(context).ink,
                      ),
                    ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _displayName,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: AppPalette.of(context).ink,
          ),
        ),
        if (_user.email != null && _user.email!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            _user.email!,
            style: TextStyle(fontSize: 13, color: AppPalette.of(context).muted),
          ),
        ],
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: _editName,
          icon: const Icon(Icons.edit_outlined, size: 16),
          label: const Text('Edit name'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppPalette.of(context).ink,
            side: BorderSide(color: AppPalette.of(context).muted),
            shape: const StadiumBorder(),
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 16),
          ),
        ),
      ],
    );
  }

  Widget _buildDetailsCard() {
    final name = _user.displayName?.trim();
    final email = _user.email;
    final hasEmail = email != null && email.isNotEmpty;
    final verified = _user.emailVerified;
    final meta = _user.metadata;

    return AppGlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          AppInfoRow(
            label: 'Name',
            value: (name == null || name.isEmpty) ? 'Not set' : name,
          ),
          const AppDivider(),
          AppInfoRow(label: 'Email', value: hasEmail ? email : 'None'),
          const AppDivider(),
          AppInfoRow(label: 'Sign-in method', value: _signInMethod),
          if (hasEmail) ...[
            const AppDivider(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Text(
                    'Email status',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppPalette.of(context).muted,
                    ),
                  ),
                  const Spacer(),
                  _StatusChip(
                    label: verified ? 'Verified' : 'Not verified',
                    color:
                        verified
                            ? AppPalette.of(context).accent
                            : Colors.orangeAccent,
                  ),
                ],
              ),
            ),
            if (!verified)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _sendingVerification ? null : _sendVerification,
                  child:
                      _sendingVerification
                          ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                          : Text(
                            'Send verification email',
                            style: TextStyle(
                              color: AppPalette.of(context).accent,
                            ),
                          ),
                ),
              ),
          ],
          const AppDivider(),
          AppInfoRow(
            label: 'Member since',
            value: _formatDate(meta.creationTime),
          ),
          const AppDivider(),
          AppInfoRow(
            label: 'Last sign-in',
            value: _formatDate(meta.lastSignInTime),
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityCard() {
    return AppGlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child:
          _usesPassword
              ? AppTile(
                icon: Icons.lock_outline_rounded,
                title: 'Change password',
                subtitle: 'Update the password you sign in with',
                onTap: _changePassword,
              )
              : const AppTile(
                icon: Icons.lock_outline_rounded,
                title: 'Password',
                subtitle:
                    'You sign in with Google, so your password is managed in your Google account.',
              ),
    );
  }

  Widget _buildSignOut() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: _confirmSignOut,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD64545),
              foregroundColor: Colors.white,
              elevation: 0,
              shadowColor: Colors.transparent,
              side: BorderSide.none,
              shape: const StadiumBorder(),
              textStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.normal),
            ),
            child: const Text('Sign out'),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Signing out doesn’t change your device settings.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: AppPalette.of(context).muted),
        ),
      ],
    );
  }
}

// ======================================================================
// Helpers
// ======================================================================

String _authMessage(Object error) {
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return 'That current password isn’t right.';
      case 'weak-password':
        return 'That password is too weak. Use at least 6 characters.';
      case 'too-many-requests':
        return 'Too many attempts. Wait a few minutes and try again.';
      case 'network-request-failed':
        return 'No internet connection. Check it and try again.';
      case 'requires-recent-login':
        return 'For security, sign out and sign back in, then try again.';
    }
  }
  return 'Something went wrong. Please try again.';
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

// ======================================================================
// Edit name
// ======================================================================

class _EditNameDialog extends StatefulWidget {
  final User user;

  const _EditNameDialog({required this.user});

  @override
  State<_EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<_EditNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.user.displayName ?? '',
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a name.');
      return;
    }
    if (name == (widget.user.displayName ?? '')) {
      Navigator.pop(context, false);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.user.updateDisplayName(name);
      await widget.user.reload();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = _authMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppPalette.of(context).surface,
      shape: AppDialog.shape(context),
      title: Text(
        'Edit name',
        style: TextStyle(
          color: AppPalette.of(context).ink,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        enabled: !_saving,
        maxLength: 40,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        cursorColor: AppPalette.of(context).accent,
        style: TextStyle(color: AppPalette.of(context).ink),
        decoration: AppUi.inputDecoration(context, 'Name').copyWith(
          errorText: _error,
          errorStyle: const TextStyle(color: Colors.orangeAccent),
        ),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: Text(
            'Cancel',
            style: TextStyle(color: AppPalette.of(context).muted),
          ),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppPalette.of(context).accent,
            foregroundColor: AppPalette.of(context).onAccent,
            shape: const StadiumBorder(),
          ),
          child:
              _saving
                  ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppPalette.of(context).ink,
                    ),
                  )
                  : const Text('Save'),
        ),
      ],
    );
  }
}

// ======================================================================
// Change password
// ======================================================================

class _ChangePasswordDialog extends StatefulWidget {
  final User user;

  const _ChangePasswordDialog({required this.user});

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_current.text.isEmpty) {
      setState(() => _error = 'Enter your current password.');
      return;
    }
    if (_new.text.length < 6) {
      setState(() => _error = 'The new password needs at least 6 characters.');
      return;
    }
    if (_new.text == _current.text) {
      setState(
        () =>
            _error = 'The new password must be different from the current one.',
      );
      return;
    }
    if (_new.text != _confirm.text) {
      setState(() => _error = 'The new passwords don’t match.');
      return;
    }

    final email = widget.user.email;
    if (email == null || email.isEmpty) {
      setState(() => _error = 'This account has no email address.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: _current.text,
      );
      await widget.user.reauthenticateWithCredential(credential);
      await widget.user.updatePassword(_new.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = _authMessage(e);
        });
      }
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool last = false,
  }) {
    return TextField(
      controller: controller,
      obscureText: _obscure,
      enabled: !_saving,
      cursorColor: AppPalette.of(context).accent,
      style: TextStyle(color: AppPalette.of(context).ink),
      textInputAction: last ? TextInputAction.done : TextInputAction.next,
      onSubmitted: last ? (_) => _submit() : null,
      decoration: AppUi.inputDecoration(
        context,
        label,
        suffixIcon: IconButton(
          tooltip: _obscure ? 'Show passwords' : 'Hide passwords',
          icon: Icon(
            _obscure
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            color: AppPalette.of(context).muted,
            size: 20,
          ),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppPalette.of(context).surface,
      shape: AppDialog.shape(context),
      scrollable: true,
      title: Text(
        'Change password',
        style: TextStyle(
          color: AppPalette.of(context).ink,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _field(_current, 'Current password'),
          const SizedBox(height: 12),
          _field(_new, 'New password'),
          const SizedBox(height: 12),
          _field(_confirm, 'Confirm new password', last: true),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline, color: Colors.orangeAccent, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _error!,
                    style: TextStyle(color: Colors.orangeAccent, fontSize: 13),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: Text(
            'Cancel',
            style: TextStyle(color: AppPalette.of(context).muted),
          ),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppPalette.of(context).accent,
            foregroundColor: AppPalette.of(context).onAccent,
            shape: const StadiumBorder(),
          ),
          child:
              _saving
                  ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppPalette.of(context).ink,
                    ),
                  )
                  : const Text('Update'),
        ),
      ],
    );
  }
}
