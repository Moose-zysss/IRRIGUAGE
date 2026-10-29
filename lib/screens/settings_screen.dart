import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_info.dart';
import '../providers/connection_service.dart';
import '../widgets/app_header.dart';
import '../widgets/app_ui.dart';
import '../widgets/connection_actions.dart';
import '../widgets/connection_screen.dart';
import '../widgets/gradient_background.dart';
import '../widgets/privacy_screen.dart';
import '../widgets/shell_scope.dart';
import '../widgets/terms_screen.dart';
import 'about_screen.dart';
import 'help_screen.dart';
import 'profile_screen.dart';
import 'version_screen.dart';

class SettingsScreen extends StatefulWidget {
  final User user;

  const SettingsScreen({super.key, required this.user});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationsEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _notificationsEnabled = prefs.getBool('notifications') ?? true;
    });
  }

  Future<void> _savePreferences() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications', _notificationsEnabled);
  }

  String _getInitials() {
    final name = widget.user.displayName?.trim();
    if (name != null && name.isNotEmpty) return name[0].toUpperCase();
    final email = widget.user.email?.trim();
    if (email != null && email.isNotEmpty) return email[0].toUpperCase();
    return 'U';
  }

  String _getDisplayName() {
    final name = widget.user.displayName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final email = widget.user.email?.trim();
    if (email != null && email.isNotEmpty) return email;
    return 'User';
  }

  void _push(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  void _openConnection() => _push(const ConnectionScreen());

  Future<void> _confirmDisconnect() =>
      ConnectionActions.confirmDisconnect(context);

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final body = SafeArea(
      top: false,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AppSectionLabel('Account'),
            _buildProfileCard(),
            const SizedBox(height: 24),
            const AppSectionLabel('Device'),
            _buildDeviceCard(),
            const SizedBox(height: 24),
            const AppSectionLabel('Preferences'),
            _buildPreferencesCard(),
            const SizedBox(height: 24),
            const AppSectionLabel('Help'),
            _buildHelpCard(),
            const SizedBox(height: 24),
            const AppSectionLabel('About'),
            _buildAboutCard(),
            const SizedBox(height: 28),
            _buildFooter(),
          ],
        ),
      ),
    );

    // Inside MainNavigationScreen the header + background are fixed and shared.
    if (ShellScope.isActive(context)) return body;

    return GradientBackground(
      child: Column(children: [const AppHeader(), Expanded(child: body)]),
    );
  }

  // -------------------------------------------------------------- account

  Widget _buildProfileCard() {
    final photo = widget.user.photoURL;
    final hasPhoto = photo != null && photo.isNotEmpty;

    return AppGlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProfileScreen(user: widget.user),
              ),
            );
            if (mounted) setState(() {});
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  backgroundImage: hasPhoto ? NetworkImage(photo) : null,
                  child:
                      hasPhoto
                          ? null
                          : Text(
                            _getInitials(),
                            style: const TextStyle(
                              fontSize: 24,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _getDisplayName(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.user.email ?? 'No email',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Manage account',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.greenAccent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white70),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------------------- device

  Widget _buildDeviceCard() {
    return ListenableBuilder(
      listenable: ConnectionService(),
      builder: (context, _) {
        final service = ConnectionService();
        final isConnected = service.isConnected;
        final deviceId = service.connectedDeviceId;
        final method = service.connectionMethod;
        final statusColor =
            isConnected ? Colors.greenAccent : Colors.orangeAccent;

        return AppGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Status first – always visible (Nielsen #1)
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: statusColor.withValues(alpha: 0.15),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Icon(
                      isConnected
                          ? Icons.check_rounded
                          : Icons.link_off_rounded,
                      color: statusColor,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isConnected ? 'Connected' : 'Not connected',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isConnected
                              ? 'You can see readings and change settings.'
                              : 'Connect your device to see readings and change settings.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white70,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (isConnected) ...[
                const SizedBox(height: 12),
                const AppDivider(),
                AppInfoRow(
                  label: 'Device ID',
                  value: deviceId.isEmpty ? 'Unknown' : deviceId,
                ),
                AppInfoRow(
                  label: 'Connection',
                  value: method == 'bluetooth' ? 'Bluetooth' : 'Remote',
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: _confirmDisconnect,
                    icon: const Icon(Icons.link_off_rounded, size: 18),
                    label: const Text('Disconnect'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white38),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _openConnection,
                    icon: const Icon(Icons.settings_ethernet, size: 18),
                    label: const Text('Connect device'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepOrange,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Center(
                  child: TextButton(
                    onPressed: () => _push(const HelpScreen(initialTab: 2)),
                    child: const Text(
                      'Need help connecting?',
                      style: TextStyle(color: Colors.greenAccent),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------- preferences

  Widget _buildPreferencesCard() {
    return AppGlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        children: [
          AppTile(
            icon: Icons.notifications_active_outlined,
            title: 'Notifications',
            subtitle: 'Alerts from the app',
            onTap: () => _setNotifications(!_notificationsEnabled),
            chevron: false,
            trailing: AppSwitch(
              value: _notificationsEnabled,
              onChanged: _setNotifications,
            ),
          ),
        ],
      ),
    );
  }

  void _setNotifications(bool value) {
    setState(() => _notificationsEnabled = value);
    _savePreferences();
  }

  // ------------------------------------------------------- help & support

  Widget _buildHelpCard() {
    return AppGlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        children: [
          AppTile(
            icon: Icons.menu_book_outlined,
            title: 'User guide',
            subtitle: 'Device setup and how to use the app',
            onTap: () => _push(const HelpScreen()),
          ),
          const AppDivider(),
          AppTile(
            icon: Icons.build_circle_outlined,
            title: 'Troubleshooting',
            subtitle: 'Connection, sensor and pump problems',
            onTap: () => _push(const HelpScreen(initialTab: 2)),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- about

  Widget _buildAboutCard() {
    return AppGlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        children: [
          AppTile(
            icon: Icons.info_outline_rounded,
            title: 'About ${AppInfo.appName}',
            subtitle: 'What it is and how it works',
            onTap: () => _push(const AboutScreen()),
          ),
          const AppDivider(),
          AppTile(
            icon: Icons.new_releases_outlined,
            title: 'Version & release notes',
            trailingText: 'v${AppInfo.version}',
            onTap: () => _push(const VersionScreen()),
          ),
          const AppDivider(),
          AppTile(
            icon: Icons.privacy_tip_outlined,
            title: 'Privacy policy',
            onTap: () => _push(const PrivacyScreen()),
          ),
          const AppDivider(),
          AppTile(
            icon: Icons.description_outlined,
            title: 'Terms and conditions',
            onTap: () => _push(const TermsScreen()),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return Center(
      child: Column(
        children: [
          Text(
            AppInfo.appName,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.white60,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Version ${AppInfo.fullVersion}',
            style: const TextStyle(fontSize: 12, color: Colors.white54),
          ),
        ],
      ),
    );
  }
}
