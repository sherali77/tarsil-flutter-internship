import 'package:flutter/material.dart';
import 'package:inevntory_management/presentation/providers/item_provider.dart';
import 'package:inevntory_management/presentation/widgets/item_card.dart';
import 'package:provider/provider.dart';

class PendingItemsScreen extends StatefulWidget {
  const PendingItemsScreen({super.key});

  @override
  State<PendingItemsScreen> createState() => _PendingItemsScreenState();
}

class _PendingItemsScreenState extends State<PendingItemsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ItemProvider>().getSoftdeletedItems();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ItemProvider>();
    final deletedItems = provider.softDeletedItems;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pending Deletes'),
      ),
      body: provider.isLoading && deletedItems.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : deletedItems.isEmpty
          ? const Center(child: Text('No pending deleted items'))
          : ListView.builder(
              itemCount: deletedItems.length,
              itemBuilder: (context, index) {
                final op = deletedItems[index];
                return ItemCard(
                  item: op.toItem(),
                  index: index,
                  ontap: () {
                    final err = op.lastError;
                    if (err != null && err.isNotEmpty) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(err)));
                    }
                  },
                );
              },
            ),
    );
  }
}
