import 'package:flutter/material.dart';

import '../widgets/foreground_card.dart';
import '../widgets/gradient_background.dart';

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GradientBackground(
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 40), // 👈 increased from 20 to 40
              // Centered title
              const Center(
                child: Text(
                  'Terms & Conditions',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              // Scrollable content inside a white card
              Expanded(
                child: ForegroundCard(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 16),
                        const Text(
                          'The purpose of this system is to provide an intelligent and automated irrigation monitoring solution for agricultural and gardening applications through the use of sensor technology, LoRaWAN communication, cloud database storage, and mobile application access. By using and interacting with this system, all users agree to the following terms and conditions.\n\n'
                          'The system is designed to monitor soil moisture, temperature, and humidity conditions in real time and automatically activate irrigation when necessary. It aims to improve water efficiency, reduce manual labor, and support sustainable farming practices. Although the system is developed for accuracy and reliability, it should be considered as a support tool and not as an absolute guarantee of crop growth or soil productivity.\n\n'
                          'Only authorized users are permitted to access the system. Access credentials must be kept secure to maintain system integrity. Unauthorized access, duplication, or misuse of system resources is strictly prohibited.\n\n'
                          'The privacy and security of system data are important. All collected sensor readings, irrigation logs, and user account information will be stored securely in the database and handled in accordance with applicable data protection standards. Data gathered by the system shall be used solely for irrigation monitoring, reporting, and system improvement purposes.\n\n'
                          'Users are expected to operate the system responsibly. Misuse such as entering false information, attempting unauthorized modifications, disrupting communication links, or damaging hardware components is strictly prohibited. Any violation may result in suspension or permanent revocation of system access.\n\n'
                          'Since technology continuously evolves, the system may require updates, maintenance, and hardware servicing from time to time. The developers are not liable for interruptions caused by internet outages, LoRaWAN signal interference, power failures, environmental damage, or unforeseen technical issues beyond their control.\n\n'
                          'This project, including its software, hardware design, and documentation, remains the intellectual property of its developers. Users are not allowed to reproduce, modify, distribute, or replicate any portion of the system without proper authorization.\n\n'
                          'These terms and conditions may be revised when necessary. Significant changes will be communicated through system notifications or official contact channels. Continued use of the system signifies acceptance of the updated terms. By using this system, users confirm their understanding and agreement to these rules for a safe, efficient, and responsible user experience.\n\n',
                          style: TextStyle(fontSize: 14, height: 1.5),
                        ),
                        const Text(
                          'Guidelines',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.teal,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'To ensure the secure, accurate, and efficient operation of the Irrigauge: Soil Moisture Detection and Automated Irrigation System, all users are expected to follow these guidelines:\n\n'
                          '1. Account Access and Management\n'
                          '   • Only authorized users may access the mobile application and monitoring dashboard.\n'
                          '   • Users must maintain the confidentiality of their usernames, passwords, or login credentials.\n'
                          '   • Any suspected unauthorized access must be reported immediately to the system administrator.\n'
                          '   • Users must log out properly after using the mobile application to prevent unauthorized access.\n\n'
                          '2. Sensor Data Monitoring and Accuracy\n'
                          '   • Users should regularly monitor soil moisture, temperature, and humidity readings displayed in the mobile application.\n'
                          '   • Sensor nodes must be installed correctly to ensure accurate environmental readings.\n'
                          '   • Any unusual or inaccurate readings should be reported for calibration or maintenance.\n'
                          '   • Only authorized personnel may modify sensor configurations or system settings.\n\n'
                          '3. Irrigation Control and System Usage\n'
                          '   • The automated irrigation function should only be used for its intended agricultural or gardening purpose.\n'
                          '   • Users must monitor irrigation activity logs to verify proper pump or valve operation.\n'
                          '   • Manual override functions, if available, must only be used when necessary.\n'
                          '   • The system’s automation recommendations should be used as a guide for water management decisions.\n\n'
                          '4. Data Security and Privacy\n'
                          '   • All stored sensor data, irrigation history, and user information are confidential.\n'
                          '   • Sharing, altering, or deleting system data without authorization is strictly prohibited.\n'
                          '   • Users must respect privacy and system security to maintain trust among stakeholders.\n\n'
                          '5. Gateway Node, Connectivity, and Communication\n'
                          '   • The Gateway Node must remain powered and connected to the internet for proper synchronization with the cloud database.\n'
                          '   • Bluetooth and LoRaWAN communication devices must be maintained in good working condition.\n'
                          '   • Signal obstructions or long communication interruptions should be reported immediately.\n'
                          '   • Local storage should be checked regularly to ensure backup data is properly saved during internet outages.\n\n'
                          '6. Power Supply and Hardware Maintenance\n'
                          '   • Solar panels, batteries, and connected hardware must be inspected regularly for proper operation.\n'
                          '   • Damaged wiring, drained batteries, or malfunctioning sensors should be replaced immediately.\n'
                          '   • Hardware must be protected from water damage, excessive heat, pests, or accidental physical damage.\n\n'
                          '7. System Maintenance and Updates\n'
                          '   • Regular software updates, database backups, and hardware inspections must be conducted.\n'
                          '   • Users will be informed in advance regarding maintenance schedules whenever possible.\n'
                          '   • Any bugs, errors, or anomalies encountered in the system should be reported promptly.\n'
                          '   • Continuous maintenance is necessary to preserve long-term system efficiency, accuracy, and reliability.',
                          style: TextStyle(fontSize: 14, height: 1.5),
                        ),
                        const SizedBox(height: 24),
                        Center(
                          child: ElevatedButton(
                            onPressed: () => Navigator.pop(context),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2E9E9E),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 32,
                                vertical: 12,
                              ),
                            ),
                            child: const Text(
                              'I AGREE',
                              style: TextStyle(fontSize: 16),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
