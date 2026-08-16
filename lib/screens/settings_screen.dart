import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/connection_service.dart';
import '../widgets/app_header.dart';
import '../widgets/connection_screen.dart';
import '../widgets/gradient_background.dart';
import '../widgets/terms_screen.dart';
import 'profile_screen.dart';

class SettingsScreen extends StatefulWidget {
  final User user;

  const SettingsScreen({super.key, required this.user});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationsEnabled = true;
  String _units = 'Metric (%)';

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _notificationsEnabled = prefs.getBool('notifications') ?? true;
      _units = prefs.getString('units') ?? 'Metric (%)';
    });
  }

  Future<void> _savePreferences() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications', _notificationsEnabled);
    await prefs.setString('units', _units);
  }

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Column(
        children: [
          const AppHeader(),
          Expanded(
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 8),
                    _buildProfileCard(),
                    const SizedBox(height: 16),
                    _buildPreferencesCard(),
                    const SizedBox(height: 16),
                    _buildDeviceConnectionCard(),
                    const SizedBox(height: 16),
                    _buildAboutCard(),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassCard({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.teal.withValues(alpha: 1.0),
            Colors.black.withValues(alpha: 0.5),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.teal.withValues(alpha: 0.3), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }

  Widget _buildProfileCard() {
    return _buildGlassCard(
      child: ListTile(
        leading: CircleAvatar(
          radius: 28,
          backgroundColor: Colors.white.withOpacity(0.2),
          backgroundImage:
              widget.user.photoURL != null
                  ? NetworkImage(widget.user.photoURL!)
                  : null,
          child:
              widget.user.photoURL == null
                  ? Text(
                    widget.user.displayName?.substring(0, 1)?.toUpperCase() ??
                        widget.user.email?.substring(0, 1)?.toUpperCase() ??
                        'U',
                    style: const TextStyle(fontSize: 24),
                  )
                  : null,
        ),
        title: Text(
          widget.user.displayName ?? 'No Name',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: Colors.white,
          ),
        ),
        subtitle: Text(
          widget.user.email ?? 'No email',
          style: const TextStyle(color: Colors.white70),
        ),
        trailing: const Icon(Icons.chevron_right, color: Colors.white70),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => ProfileScreen(user: widget.user)),
          );
        },
      ),
    );
  }

  Widget _buildPreferencesCard() {
    return _buildGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'App Preferences',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            title: const Text(
              'Notifications',
              style: TextStyle(color: Colors.white),
            ),
            value: _notificationsEnabled,
            onChanged: (val) {
              setState(() => _notificationsEnabled = val);
              _savePreferences();
            },
            activeColor: const Color(0xFF2E9E9E),
            tileColor: Colors.transparent,
            contentPadding: EdgeInsets.zero,
          ),
          ListTile(
            title: const Text('Units', style: TextStyle(color: Colors.white)),
            trailing: DropdownButton<String>(
              value: _units,
              dropdownColor: const Color(0xFF1E6A6F),
              style: const TextStyle(color: Colors.white),
              items:
                  const ['Metric (%)', 'Decimal (0-1)']
                      .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                      .toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() => _units = val);
                  _savePreferences();
                }
              },
            ),
            contentPadding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceConnectionCard() {
    return ListenableBuilder(
      listenable: ConnectionService(),
      builder: (context, _) {
        final isConnected = ConnectionService().isConnected;
        final deviceId = ConnectionService().connectedDeviceId;
        final method = ConnectionService().connectionMethod;

        return _buildGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Irrigation System',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              // Button row – identical dimensions for both states
              Row(
                children: [
                  isConnected
                      ? _buildStatusButton(
                        icon: Icons.check_circle,
                        label: 'Connected',
                        color: Colors.green,
                        onTap: () => _showDisconnectDialog(context),
                      )
                      : _buildStatusButton(
                        icon: Icons.settings_ethernet,
                        label: 'Connect',
                        color: Colors.orange,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ConnectionScreen(),
                            ),
                          );
                        },
                      ),
                ],
              ),
              const SizedBox(height: 12),
              // Fixed-height area – ensures card size never changes
              SizedBox(
                height: 60, // enough for 2 lines of text
                child:
                    isConnected
                        ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Device: ${deviceId ?? 'Unknown'}',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Via: ${method ?? 'Unknown'}',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        )
                        : const Text(
                          'Go to connection screen to pair your irrigation device via Bluetooth or remote access.',
                          style: TextStyle(fontSize: 12, color: Colors.white70),
                        ),
              ),
              const SizedBox(height: 4),
            ],
          ),
        );
      },
    );
  }

  // Reusable button for both states – ensures identical dimensions
  Widget _buildStatusButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          gradient:
              color == Colors.orange
                  ? const LinearGradient(
                    colors: [Colors.orangeAccent, Colors.deepOrange],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  )
                  : null,
          color: color == Colors.green ? Colors.green : null,
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 16),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDisconnectDialog(BuildContext context) {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text('Disconnect'),
            content: const Text(
              'Disconnect from the current irrigation device?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  ConnectionService().disconnect();
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                      content: Text('Disconnected'),
                      backgroundColor: Color(0xFF2E9E9E),
                      duration: Duration(seconds: 1),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepOrange,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: const Text('Disconnect'),
              ),
            ],
          ),
    );
  }

  Widget _buildAboutCard() {
    return _buildGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'About',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            title: const Text('Version', style: TextStyle(color: Colors.white)),
            trailing: const Text(
              '1.0.0',
              style: TextStyle(color: Colors.white70),
            ),
            contentPadding: EdgeInsets.zero,
          ),
          ListTile(
            title: const Text(
              'Privacy Policy',
              style: TextStyle(color: Colors.white),
            ),
            trailing: const Icon(
              Icons.open_in_new,
              color: Colors.white70,
              size: 16,
            ),
            onTap: () {
              showDialog(
                context: context,
                builder:
                    (ctx) => AlertDialog(
                      title: const Text('Privacy Policy'),
                      content: const Text(
                        'Your data is stored securely and never shared with third parties.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('OK'),
                        ),
                      ],
                    ),
              );
            },
            contentPadding: EdgeInsets.zero,
          ),
          ListTile(
            title: const Text(
              'Terms of Use',
              style: TextStyle(color: Colors.white),
            ),
            trailing: const Icon(
              Icons.chevron_right,
              color: Colors.white70,
              size: 18,
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TermsScreen()),
              );
            },
            contentPadding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }
}
