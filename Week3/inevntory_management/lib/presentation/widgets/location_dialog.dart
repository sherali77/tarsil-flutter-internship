import 'package:flutter/material.dart';
import 'package:inevntory_management/presentation/providers/item_provider.dart';
import 'package:provider/provider.dart';

class DialogLocation {
  void showLocationConfirmation(BuildContext context, String? itemId) {
    final provider = context.read<ItemProvider>();
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Access Location'),
          content: const Text('Please give access to your location'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(dialogContext);
                await provider.getLocationUser();
                final error = provider.errormsg;
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      error != null && error.isNotEmpty
                          ? error
                          : 'Permission granted',
                    ),
                    backgroundColor: error != null && error.isNotEmpty
                        ? Colors.red
                        : null,
                  ),
                );
                if (!context.mounted) return;
                Navigator.pop(context);
              },
              child: Text(
                'Use my location',
                style: TextStyle(
                  color: Colors.blue,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
