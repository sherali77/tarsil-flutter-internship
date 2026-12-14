import 'package:flutter/material.dart';
class HandoverDialog {
  void showHandoverConfirmation(BuildContext context, String? itemId) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Handover Item'),
          actions: [
            TextFormField(
              decoration: const InputDecoration(
                labelText: 'Recipient Name',
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
          children:[
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Item handed over')),
                );
              },
              child: const Text(
                'Handover',
                style: TextStyle(
                  color: Colors.blue,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
             TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
          ]
            ),
          ],
        );
      },
    );
  }
}