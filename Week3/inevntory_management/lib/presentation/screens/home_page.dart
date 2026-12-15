import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:inevntory_management/models/item.dart';
import 'package:inevntory_management/presentation/providers/item_provider.dart';
import 'package:inevntory_management/presentation/screens/create_item.dart';
import 'package:inevntory_management/presentation/screens/detail_Item.dart';
import 'package:inevntory_management/presentation/screens/map_view.dart';
import 'package:inevntory_management/presentation/screens/pendings_items.dart';
import 'package:inevntory_management/presentation/widgets/empty_state.dart';
import 'package:inevntory_management/presentation/widgets/item_card.dart';
import 'package:provider/provider.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<StatefulWidget> createState() => _HomeState();
}

class _HomeState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      context.read<ItemProvider>().loadItems();
    });
  }

  Future<void> _syncNow() async {
    final provider = context.read<ItemProvider>();
    final messenger = ScaffoldMessenger.of(context);

    final error = await provider.syncItems();
    if (!mounted) return;

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(error ?? 'Synchronization completed')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final syncing = context.watch<ItemProvider>().isSyncing;
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 255, 255, 255),
      appBar: AppBar(
        title: Text(
          "Home Screen",
          style: GoogleFonts.poppins(
            fontSize: 25,
            fontWeight: FontWeight.bold,
            color: const Color.fromARGB(255, 200, 189, 189),
          ),
        ),
        centerTitle: true,
        backgroundColor: const Color.fromARGB(255, 69, 68, 68),
        actions: [
          IconButton(
            tooltip: 'Sync Now',
            onPressed: syncing ? null : _syncNow,
            icon: syncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.sync, color: Colors.white),
          ),
          IconButton(
            icon: const Icon(Icons.pending_actions, color: Colors.white),
            tooltip: 'Pending Items',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const PendingItemsScreen(),
                ),
              );
            },
          ),
           IconButton(
            icon: const Icon(Icons.map, color: Colors.white),
            tooltip: 'map',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const MapView(),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(height: 20),
          Text(
            "Product List",
            style: GoogleFonts.poppins(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              fontStyle: FontStyle.italic,
              color: const Color.fromARGB(255, 21, 9, 125),
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 30),
          Expanded(
            child: Consumer<ItemProvider>(
              builder: (context, itemProvider, child) {
                List<Item> itemList = itemProvider.items;
                final failedDeletes = itemProvider.failedDeletes;
                if (itemProvider.isLoading &&
                    itemList.isEmpty &&
                    failedDeletes.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (itemProvider.errormsg != null &&
                    itemProvider.errormsg!.isNotEmpty &&
                    itemList.isEmpty &&
                    failedDeletes.isEmpty) {
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(itemProvider.errormsg!),
                      Center(
                        child: ElevatedButton.icon(
                          onPressed: () => itemProvider.loadItems(),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                      ),
                    ],
                  );
                }
                return Column(
                  children: [
                    if (itemProvider.isSyncing) const LinearProgressIndicator(),
                    if (failedDeletes.isNotEmpty)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline, color: Colors.red),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${failedDeletes.length} delete failed to sync',
                                style: const TextStyle(color: Colors.red),
                              ),
                            ),
                            TextButton(
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                await itemProvider.syncItems();
                                final error = itemProvider.errormsg;
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      error != null && error.isNotEmpty
                                          ? error
                                          : 'Sync completed',
                                    ),
                                  ),
                                );
                              },
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: itemList.isEmpty
                          ? Center(child: EmptyState(message: "No Items yet"))
                          : RefreshIndicator(
                              onRefresh: () async {
                                await _syncNow();
                              },
                              child: ListView.builder(
                                itemCount: itemList.length,
                                itemBuilder: (context, index) {
                                  final item = itemList[index];
                                  return ItemCard(
                                    item: item,
                                    index: index,
                                    ontap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              DetailItem(item: item),
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Color.fromARGB(255, 69, 68, 68),
        child: Icon(Icons.add, size: 18, color: Colors.white),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => CreateItem()),
          );
        },
      ),
    );
  }
}
