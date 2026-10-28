// lib/widgets/privacy_screen.dart

import 'package:flutter/material.dart';

import 'legal_document_screen.dart';
import 'terms_screen.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LegalDocumentScreen(
      title: 'Privacy policy',
      intro:
          'This policy explains what personal information the Irrigauge app '
          'collects, what it is used for, who else handles it, and what you '
          'can do about it. It covers the app only. We handle personal '
          'information in line with the Data Privacy Act of 2012 (Republic '
          'Act No. 10173) of the Philippines.',
      sections: _sections,
      footer: LegalCrossLink(
        icon: Icons.description_outlined,
        title: 'Terms and conditions',
        onTap:
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TermsScreen()),
            ),
      ),
    );
  }
}

const List<LegalSection> _sections = [
  LegalSection(
    'What we collect',
    points: [
      LegalPoint(
        'Account details.',
        'If you register with email, we receive your email address and the '
            'password you choose. Passwords are handled by Firebase '
            'Authentication and are not readable by us. With Google sign-in '
            'we receive your name, email address and profile photo link. With '
            'phone sign-in we receive your phone number. We keep a profile '
            'record with whichever of these apply to you, plus the dates you '
            'created the account and last signed in.',
      ),
      LegalPoint(
        'Readings and history.',
        'Soil moisture from up to three sensors, air humidity, air '
            'temperature and whether the pump was on. These are stored as live '
            'values and as ten-minute averages saved by your gateway.',
      ),
      LegalPoint(
        'Device settings.',
        'The moisture threshold, pump duration and irrigation mode you set, '
            'saved in the cloud under your Device ID.',
      ),
      LegalPoint(
        'On your phone only.',
        'Your custom plant presets, the notification and moisture-unit '
            'choices in Settings, the last Device ID and connection type you '
            'used, and the date of the last pump alert. A Bluetooth '
            'connection is not remembered after the app closes.',
      ),
    ],
    after: [
      'We do not collect your location, contacts, photos or files. The app '
          'shows no ads, uses no advertising identifiers and has no '
          'third-party analytics.',
    ],
  ),
  LegalSection(
    'Permissions the app asks for',
    points: [
      LegalPoint(
        'Nearby devices (Bluetooth).',
        'To find your gateway and talk to it.',
      ),
      LegalPoint(
        'Location, on Android 11 and older.',
        'Those versions of Android require it for Bluetooth scanning. The '
            'app does not read or store where you are.',
      ),
      LegalPoint(
        'Camera.',
        'To scan a Device ID QR code. The camera image stays on your phone '
            'and is not saved.',
      ),
      LegalPoint('Notifications.', 'To show the pump alert.'),
    ],
    after: [
      'You can refuse or withdraw any of these in your phone’s settings. '
          'Doing so only switches off the feature that needs it.',
    ],
  ),
  LegalSection(
    'How we use it',
    paragraphs: [
      'Account details are used to sign you in and to recognize your account. '
          'Readings, history and settings are used to show you your system and '
          'to send the threshold and pump duration you choose to your gateway.',
      'Pump alerts are created by the app on your phone when it sees a pump '
          'start. We do not send push messages from a server, and we do not '
          'use your data for marketing.',
    ],
  ),
  LegalSection(
    'Who else handles your data',
    paragraphs: [
      'We use Google services to run the app. Firebase Authentication manages '
          'sign-in, including Google sign-in and the text message that carries '
          'your phone verification code. Cloud Firestore stores your profile, '
          'your device’s readings and your settings. Google processes this '
          'data under its own terms and privacy policy.',
      'While you use a remote connection, the app also asks Google’s '
          'connectivity check server (connectivitycheck.gstatic.com) for an '
          'empty reply every few seconds, to tell whether your internet works. '
          'As with any web request, Google sees your IP address. No account or '
          'device data is part of that request.',
      'We do not sell your personal information or share it for advertising. '
          'We may disclose it if a law or a valid order requires it.',
    ],
  ),
  LegalSection(
    'Where it is stored',
    paragraphs: [
      'Your data is stored on Google’s servers. They may be outside the '
          'Philippines, so your information can be processed in other '
          'countries.',
    ],
  ),
  LegalSection(
    'How long we keep it',
    paragraphs: [
      'Account details are kept while your account exists. Readings and '
          'ten-minute averages are kept so the History screen can show them, '
          'which goes back up to two years, and older records may be removed '
          'after that. Device settings are kept until they are deleted. Data '
          'on your phone stays until you clear the app’s data or uninstall '
          'it.',
      'Readings are stored under the Device ID, not under your account. When '
          'you ask us to delete your account, tell us which Device ID to '
          'clear as well.',
    ],
  ),
  LegalSection(
    'Your choices and rights',
    paragraphs: [
      'In the app you can change your display name in Profile, switch alerts '
          'off in Settings, disconnect a device, and sign out. To get a copy '
          'of your data, correct something you cannot edit, or have your '
          'account and data deleted, email ${LegalInfo.contactEmail}. We will '
          'check that the request comes from the email address or phone '
          'number on the account before we act on it.',
      'Under the Data Privacy Act you have the right to be informed, to '
          'access your data, to correct it, to object to its processing, to '
          'have it erased or blocked, to receive it in a portable format, and '
          'to claim damages if it is misused. You may also complain to the '
          'National Privacy Commission (privacy.gov.ph). We would like the '
          'chance to put things right first, but you do not have to wait.',
    ],
  ),
  LegalSection(
    'Security',
    paragraphs: [
      'Data between the app and Firebase travels over encrypted connections. '
          'Bluetooth access to the gateway’s settings and live data requires '
          'pairing with a passkey. Even so, no system is completely secure. '
          'Keep your phone locked, use a strong password and keep your Device '
          'ID private. If a breach affects your personal data, we will tell '
          'you and the National Privacy Commission as the law requires.',
    ],
  ),
  LegalSection(
    'Children',
    paragraphs: [
      'Irrigauge is not meant for anyone under 18, and we do not knowingly '
          'collect data from them. If you think a child has made an account, '
          'write to us and we will delete it.',
    ],
  ),
  LegalSection(
    'Changes to this policy',
    paragraphs: [
      'When this policy changes we will update the date at the top, and tell '
          'you in the app if the change affects how your data is used.',
    ],
  ),
  LegalSection(
    'Contact',
    paragraphs: ['Privacy questions and requests: ${LegalInfo.contactEmail}.'],
  ),
];
