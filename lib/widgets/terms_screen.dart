// lib/widgets/terms_screen.dart

import 'package:flutter/material.dart';

import 'legal_document_screen.dart';
import 'privacy_screen.dart';

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LegalDocumentScreen(
      title: 'Terms and conditions',
      intro:
          'These terms are the agreement between you and the developers of '
          'Irrigauge (“we”, “us”) about your use of the Irrigauge mobile app. '
          'Read them before you create an account. By signing up, signing in '
          'or using the app, you accept them.',
      sections: _sections,
      footer: LegalCrossLink(
        icon: Icons.privacy_tip_outlined,
        title: 'Privacy policy',
        onTap:
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PrivacyScreen()),
            ),
      ),
    );
  }
}

const List<LegalSection> _sections = [
  LegalSection(
    'Who can use the app',
    paragraphs: [
      'You need to be 18 or older, or have a parent or guardian’s permission, '
          'to use Irrigauge. You must also be able to enter into a binding '
          'agreement where you live.',
    ],
  ),
  LegalSection(
    'Your account',
    paragraphs: [
      'You can sign in with an email and password, with Google, or with a '
          'phone number. Give us accurate details and keep them up to date.',
      'You are responsible for what happens under your account, so keep your '
          'password and the codes sent to your phone to yourself. If you think '
          'someone else has got into your account, change your password and '
          'write to us at ${LegalInfo.contactEmail}.',
    ],
  ),
  LegalSection(
    'What the app does',
    paragraphs: [
      'Irrigauge shows readings from the soil moisture, temperature and '
          'humidity sensors connected to your gateway, keeps a history of '
          'them, and lets you set the moisture threshold and pump duration '
          'used for watering.',
      'The app does not water your plants by itself. Watering is carried out '
          'by your pump node and gateway, using the settings they last '
          'received. If your phone is off, out of range or offline, they carry '
          'on with those settings.',
      'A change you make in the app counts only once the gateway and the pump '
          'node have received it. The app shows how far the change has got. '
          'If a step fails, the change may not have been applied, so check the '
          'values on the Threshold tab afterwards.',
    ],
  ),
  LegalSection(
    'Readings and their limits',
    paragraphs: [
      'Readings come from sensors you place in the soil, and sensors can be '
          'wrong. They drift, corrode, lose power, or sit in a spot that does '
          'not represent the rest of the bed. Values can arrive late, and the '
          'History screen shows averages over ten-minute windows, not every '
          'individual measurement. When a sensor is not reporting, the app '
          'shows “--” instead of a number.',
      'Use the app as an aid. Check your plants, your water supply and your '
          'equipment yourself, especially in hot weather, after you change '
          'settings, and before you leave a system running unattended.',
    ],
  ),
  LegalSection(
    'Your equipment and installation',
    paragraphs: [
      'You buy, install and maintain the sensors, gateway, pump, tubing and '
          'power supply. That includes keeping the electronics dry, keeping '
          'the pump below the water level so it cannot run dry, and following '
          'the instructions that come with each part and any electrical or '
          'safety rules where you live. If you are unsure about wiring or '
          'mains power, ask a qualified person.',
      'We are not responsible for damage caused by the way equipment was '
          'installed, powered or maintained.',
    ],
  ),
  LegalSection(
    'Connecting to a device',
    paragraphs: [
      'You can connect over Bluetooth when you are near the gateway, or '
          'remotely over the internet with the Device ID. Only connect to '
          'devices that you own or that the owner has let you use.',
      'Treat the Device ID and its QR code like a key. Do not post them '
          'publicly. Anyone who has them may be able to reach your device '
          'through the app.',
    ],
  ),
  LegalSection(
    'Notifications',
    paragraphs: [
      'If notifications are on, the app shows an alert on your phone when it '
          'sees the pump turn on, at most once a day. Alerts depend on your '
          'phone’s settings, battery saving and connection, so some may be '
          'late or never arrive. Do not rely on them for anything urgent. You '
          'can switch them off in Settings.',
    ],
  ),
  LegalSection(
    'Using the app properly',
    paragraphs: [
      'Do not use the app to control or watch devices you have no right to, '
          'try to get into other people’s accounts or data, interfere with the '
          'servers the app depends on, or copy, modify or reverse engineer the '
          'app except where the law allows it. We may suspend an account that '
          'does any of these.',
    ],
  ),
  LegalSection(
    'Availability and changes',
    paragraphs: [
      'Remote access depends on your internet connection and on services run '
          'by Google, including Firebase. They can be slow or unavailable, and '
          'we do not promise the app will run without interruption or errors.',
      'We may change, add or remove features and release updates. Newer '
          'gateway firmware may need a newer version of the app, and the other '
          'way round.',
    ],
  ),
  LegalSection(
    'Ownership',
    paragraphs: [
      'The app, its name, logo and design belong to us or our licensors. We '
          'give you a personal, non-exclusive license to use the app on your '
          'own devices for as long as these terms apply. You may not sell, '
          'rent or sublicense it. The readings and settings of your system '
          'remain yours.',
    ],
  ),
  LegalSection(
    'No warranty',
    paragraphs: [
      'The app is provided as it is and as available. To the extent the law '
          'allows, we make no promise that it will meet your needs, that '
          'readings will be accurate, or that your plants will get the water '
          'they need.',
    ],
  ),
  LegalSection(
    'Liability',
    paragraphs: [
      'To the extent the law allows, we are not liable for loss of crops or '
          'plants, water use or water damage, damage to your pump or other '
          'equipment, lost data, or any indirect or consequential loss that '
          'comes from using the app or from being unable to use it. Nothing '
          'in these terms limits liability that the law does not allow us to '
          'limit.',
    ],
  ),
  LegalSection(
    'Ending your use',
    paragraphs: [
      'You can stop using the app at any time by signing out and '
          'uninstalling it. To have your account and data deleted, write to '
          'us at the address in section 16. We may suspend or end your access '
          'if you break these terms, or if we stop offering the app. The '
          'sections on ownership, warranty, liability and governing law '
          'continue after that.',
    ],
  ),
  LegalSection(
    'Changes to these terms',
    paragraphs: [
      'We may update these terms. The date at the top shows the latest '
          'revision. If a change matters to how you use the app, such as a new '
          'restriction, we will tell you in the app before it applies. If you '
          'keep using the app after a change takes effect, you accept the new '
          'version.',
    ],
  ),
  LegalSection(
    'Governing law',
    paragraphs: [
      'These terms are governed by the laws of the Republic of the '
          'Philippines. If something goes wrong, please tell us first so we '
          'can try to sort it out directly. If that does not work, the courts '
          'of the Philippines can decide it.',
    ],
  ),
  LegalSection(
    'Contact',
    paragraphs: [
      'Questions about these terms: ${LegalInfo.contactEmail}.',
      'How your personal information is handled is covered separately in the '
          'privacy policy.',
    ],
  ),
];
