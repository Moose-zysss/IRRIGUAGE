import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

import '../widgets/app_ui.dart';

/// Help & user guide: Device / App / Troubleshooting.
/// [initialTab] lets other screens deep-link (e.g. 2 = Troubleshooting).
class HelpScreen extends StatelessWidget {
  final int initialTab;

  const HelpScreen({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: initialTab.clamp(0, 2),
      child: SubPageScaffold(
        title: 'Help & user guide',
        subtitle: 'Setup, using the app and fixing problems',
        bottom: const _HelpTabs(),
        child: TabBarView(
          physics: const BouncingScrollPhysics(),
          children: [
            const _DeviceGuide(),
            const _AppGuide(),
            const _TroubleshootingGuide(),
          ],
        ),
      ),
    );
  }
}

class _HelpTabs extends StatelessWidget {
  const _HelpTabs();

  @override
  Widget build(BuildContext context) {
    return TabBar(
      dividerColor: Colors.transparent,
      indicatorSize: TabBarIndicatorSize.tab,
      splashFactory: NoSplash.splashFactory,
      overlayColor: WidgetStateProperty.all(Colors.transparent),
      indicator: BoxDecoration(
        color: AppPalette.of(context).surface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: AppPalette.of(context).accent.withValues(alpha: 0.7),
        ),
      ),
      labelColor: AppPalette.of(context).accent,
      unselectedLabelColor: AppPalette.of(context).muted,
      labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
      unselectedLabelStyle: const TextStyle(
        fontWeight: FontWeight.w500,
        fontSize: 13,
      ),
      tabs: const [
        Tab(height: 38, text: 'Device'),
        Tab(height: 38, text: 'App'),
        Tab(height: 38, text: 'Troubleshoot'),
      ],
    );
  }
}

// ====================================================================
// Tab 1 – Device
// ====================================================================

class _DeviceGuide extends StatelessWidget {
  const _DeviceGuide();

  @override
  Widget build(BuildContext context) {
    return _GuideScroll(
      children: const [
        AppSectionLabel('What’s in the system'),
        AppGlassCard(
          child: _InfoList(
            items: [
              _InfoItem(
                Icons.grass_rounded,
                'Soil sensors',
                'They sit in the soil next to your plants and report how wet it is.',
              ),
              _InfoItem(
                Icons.thermostat_rounded,
                'Air sensor',
                'Reports air temperature and humidity.',
              ),
              _InfoItem(
                Icons.water_drop_outlined,
                'Pump node',
                'Turns the pump on when the soil is drier than your threshold, then off again after the pump duration.',
              ),
              _InfoItem(
                Icons.router_outlined,
                'Gateway',
                'Receives the readings, saves them, and talks to this app over Bluetooth or the internet.',
              ),
            ],
          ),
        ),
        SizedBox(height: 24),
        AppSectionLabel('Setting it up'),
        AppGlassCard(
          child: _StepList(
            steps: [
              _Step(
                'Put the sensors in the soil',
                'Push each probe into the root zone and press the soil down around it so there are no air pockets.',
              ),
              _Step(
                'Hook up the pump',
                'Connect the pump to your water supply and tubing, and fill the reservoir. Keep the pump below the water level so it can’t run dry.',
              ),
              _Step(
                'Turn everything on',
                'Power the gateway, the pump node and the sensors. Give them a minute to find each other.',
              ),
              _Step(
                'Pair the app',
                'Go to Settings → Connect device. Pick Bluetooth if you’re nearby, or Remote if you’re away.',
              ),
              _Step(
                'Set the threshold',
                'On the Threshold tab, pick a preset or enter the moisture level and pump time you want.',
              ),
              _Step(
                'Check the Dashboard',
                'Readings should show up after a few minutes. If they don’t, try the Troubleshoot tab.',
              ),
            ],
          ),
        ),
        SizedBox(height: 24),
        AppSectionLabel('Care and safety'),
        AppGlassCard(
          child: Column(
            children: [
              _Bullet(
                Icons.umbrella_outlined,
                'Keep the electronics dry. Use the enclosure and don’t leave modules where water collects.',
              ),
              SizedBox(height: 12),
              _Bullet(
                Icons.warning_amber_rounded,
                'Don’t run the pump dry. It wears out fast and can overheat.',
              ),
              SizedBox(height: 12),
              _Bullet(
                Icons.cleaning_services_outlined,
                'Wipe the probes now and then and check them for corrosion.',
              ),
              SizedBox(height: 12),
              _Bullet(
                Icons.power_outlined,
                'If a sensor stops reporting, check its power first.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ====================================================================
// Tab 2 – App
// ====================================================================

class _AppGuide extends StatelessWidget {
  const _AppGuide();

  @override
  Widget build(BuildContext context) {
    return _GuideScroll(
      children: const [
        AppSectionLabel('The four tabs'),
        AppGlassCard(
          child: _InfoList(
            items: [
              _InfoItem(
                Icons.speed_rounded,
                'Dashboard',
                'Current soil moisture and irrigation status.',
              ),
              _InfoItem(
                Icons.adjust_rounded,
                'Threshold',
                'When the pump starts and how long it runs.',
              ),
              _InfoItem(Icons.history, 'History', 'Past readings.'),
              _InfoItem(
                Icons.settings,
                'Settings',
                'Your account, the device connection and help.',
              ),
            ],
          ),
        ),
        SizedBox(height: 24),
        AppSectionLabel('Setting up automatic watering'),
        AppGlassCard(
          child: _StepList(
            steps: [
              _Step(
                'Open Threshold',
                'Tap Threshold at the bottom of the screen.',
              ),
              _Step(
                'Choose your values',
                'Pick a preset, or set the moisture threshold and pump duration yourself. Drag the slider, use + and –, or type a number in the box next to it.',
              ),
              _Step(
                'Then leave it',
                'When moisture falls below the threshold, the pump runs for the duration you set and then stops.',
              ),
              _Step(
                'Changed your mind?',
                'The reset button on the settings card puts the defaults back.',
              ),
            ],
          ),
        ),
        SizedBox(height: 24),
        AppSectionLabel('Good to know'),
        AppGlassCard(
          child: Column(
            children: [
              _Bullet(
                Icons.swipe_rounded,
                'Swipe left or right to switch tabs.',
              ),
              SizedBox(height: 12),
              _Bullet(
                Icons.bluetooth_rounded,
                'Bluetooth only works close to the gateway, but it doesn’t need internet.',
              ),
              SizedBox(height: 12),
              _Bullet(
                Icons.cloud_outlined,
                'Remote works from anywhere you have a connection.',
              ),
              SizedBox(height: 12),
              _Bullet(
                Icons.touch_app_outlined,
                'The Connect button at the top of the screen also connects and disconnects.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ====================================================================
// Tab 3 – Troubleshooting
// ====================================================================

class _TroubleshootingGuide extends StatelessWidget {
  const _TroubleshootingGuide();

  @override
  Widget build(BuildContext context) {
    return _GuideScroll(
      children: const [
        AppSectionLabel('Check these first'),
        AppGlassCard(
          child: Column(
            children: [
              _Bullet(
                Icons.power_settings_new_rounded,
                'The gateway, pump node and sensors are all powered on.',
              ),
              SizedBox(height: 12),
              _Bullet(
                Icons.bluetooth_searching_rounded,
                'For Bluetooth: it’s turned on and you’re close to the gateway.',
              ),
              SizedBox(height: 12),
              _Bullet(
                Icons.wifi_rounded,
                'For Remote: your phone and the gateway both have internet.',
              ),
            ],
          ),
        ),
        SizedBox(height: 24),
        AppSectionLabel('Common problems'),
        AppGlassCard(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              _Faq(
                'It says “Not connected”',
                'Go to Settings → Connect device. For Bluetooth, check that Bluetooth is on, the app is allowed to find nearby devices, and you’re close to the gateway. For Remote, check that your phone is online and the gateway has power and internet.',
              ),
              AppDivider(),
              _Faq(
                'Readings aren’t updating',
                'Sensors report every so often, so give it a few minutes. If nothing comes in, check the sensor’s power and make sure it’s in range of its receiver.',
              ),
              AppDivider(),
              _Faq(
                'The pump won’t start',
                'The pump only runs when moisture drops below your threshold. On the Threshold tab, check that the threshold isn’t too low and the pump duration isn’t 0. Then check the pump’s power, the tubing and the water level.',
              ),
              AppDivider(),
              _Faq(
                'My threshold change didn’t take',
                'New values are sent to the device through the gateway, so it needs to be online or connected over Bluetooth. Wait a moment, then reopen the Threshold tab and check the numbers.',
              ),
              AppDivider(),
              _Faq(
                'I’m not getting notifications',
                'Turn on Notifications in Settings, and allow notifications for Irrigauge in your phone’s system settings.',
              ),
            ],
          ),
        ),
        SizedBox(height: 24),
        AppSectionLabel('Still stuck?'),
        AppGlassCard(
          child: _Bullet(
            Icons.info_outline_rounded,
            'When you report a problem, include the app version (Settings → Version & release notes) and the device ID (Settings → Device).',
          ),
        ),
      ],
    );
  }
}

// ====================================================================
// Shared pieces
// ====================================================================

class _GuideScroll extends StatelessWidget {
  final List<Widget> children;

  const _GuideScroll({required this.children});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      children: children,
    );
  }
}

class _InfoItem {
  final IconData icon;
  final String title;
  final String body;

  const _InfoItem(this.icon, this.title, this.body);
}

class _InfoList extends StatelessWidget {
  final List<_InfoItem> items;

  const _InfoList({required this.items});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: AppDivider(),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppIconBubble(icon: items[i].icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      items[i].title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppPalette.of(context).ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      items[i].body,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppPalette.of(context).muted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Step {
  final String title;
  final String body;

  const _Step(this.title, this.body);
}

class _StepList extends StatelessWidget {
  final List<_Step> steps;

  const _StepList({required this.steps});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == steps.length - 1 ? 0 : 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppPalette.of(context).accent,
                    border: Border.all(color: AppPalette.of(context).muted),
                  ),
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppPalette.of(context).ink,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        steps[i].title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppPalette.of(context).ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        steps[i].body,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppPalette.of(context).muted,
                          height: 1.4,
                        ),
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

class _Bullet extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Bullet(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppPalette.of(context).accent, size: 18),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              color: AppPalette.of(context).muted,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _Faq extends StatelessWidget {
  final String question;
  final String answer;

  const _Faq(this.question, this.answer);

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 14),
        iconColor: AppPalette.of(context).accent,
        collapsedIconColor: AppPalette.of(context).muted,
        shape: const Border(),
        collapsedShape: const Border(),
        expandedAlignment: Alignment.centerLeft,
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        title: Text(
          question,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppPalette.of(context).ink,
          ),
        ),
        children: [
          Text(
            answer,
            style: TextStyle(
              fontSize: 13,
              color: AppPalette.of(context).muted,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
