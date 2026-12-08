import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:inevntory_management/models/item.dart';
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
      appBar: AppBar(title: const Text('Pending Items')),
      body: provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : deletedItems.isEmpty
          ? const Center(child: Text('No pending deleted items'))
          : ListView.builder(
              itemCount: deletedItems.length,
              itemBuilder: (context, index) {
                final item = deletedItems[index];

                final payload = item.payload != null
                    ? jsonDecode(item.payload!)
                    : {};

                return ItemCard(
                  item: payload.isNotEmpty
                      ? Item(
                          localId: item.localId,
                          remoteId: item.remoteId,
                          name: payload['name'] ?? '',
                          price: (payload['price'] ?? 0).toDouble(),
                          sku: payload['sku'] ?? '',
                          stock: payload['stock'] ?? 0,
                        )
                      : Item(
                          localId: item.localId,
                          remoteId: item.remoteId,
                          name: 'Unknown',
                          price: 0.0,
                          sku: 'Unknown',
                          stock: 0,
                        ),
                  ontap: () {},
                  index: index,
                );
              },
            ),
    );
  }
}
