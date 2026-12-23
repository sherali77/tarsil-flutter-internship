import 'package:flutter/material.dart';
import 'package:inevntory_management/presentation/providers/item_provider.dart';
import 'package:provider/provider.dart';

class DeleteDialog {
  void showDeleteConfirmation(BuildContext context, String? itemId) {
    final provider = context.read<ItemProvider>();
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Delete Item'),
          content: const Text('Are you sure you want to delete this item?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(dialogContext);
                await provider.deleteItem(itemId!);
                final error = provider.errormsg;
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      error != null && error.isNotEmpty
                          ? error
                          : 'Item deleted',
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
                'Delete',
                style: TextStyle(
                  color: Colors.red,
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
