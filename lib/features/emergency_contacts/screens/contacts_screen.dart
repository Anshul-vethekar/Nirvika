import 'package:flutter/material.dart';

import '../../../core/constants/app_sizes.dart';
import '../widgets/contacts_body.dart';

/// Standalone emergency-contact manager (also embedded in onboarding).
class ContactsScreen extends StatelessWidget {
  const ContactsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Emergency contacts')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSizes.gutter),
          child: const ContactsManager(),
        ),
      ),
    );
  }
}
