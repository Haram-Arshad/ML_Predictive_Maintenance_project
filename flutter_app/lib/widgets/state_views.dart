import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'skeleton.dart';

/// Loading placeholder: soft pulsing blocks instead of a spinner.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) => const SkeletonList();
}

class MessageView extends StatelessWidget {
  const MessageView({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(title,
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(text, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error});

  final Object? error;

  @override
  Widget build(BuildContext context) {
    final e = error;
    final denied = e is FirebaseException && e.code == 'permission-denied';
    return MessageView(
      icon: denied ? Icons.lock_outline : Icons.error_outline,
      title: denied ? 'Permission denied' : 'Something went wrong',
      text: denied
          ? 'Firestore rules do not allow this. Check the rules in the Firebase console.'
          : '$e',
    );
  }
}