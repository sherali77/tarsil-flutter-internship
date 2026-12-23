import 'package:flutter/material.dart';
import 'package:inevntory_management/models/item.dart';
import 'package:inevntory_management/presentation/providers/item_provider.dart';
import 'package:inevntory_management/presentation/screens/create_item.dart';
import 'package:inevntory_management/presentation/utils/date_format.dart';
import 'package:inevntory_management/presentation/widgets/delete_dialog.dart';
import 'package:inevntory_management/presentation/widgets/handover_dialog.dart';
import 'package:inevntory_management/presentation/widgets/signature_view.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';

class DetailItem extends StatefulWidget {
  final Item item;
  const DetailItem({super.key, required this.item});

  @override
  State<DetailItem> createState() => _DetailItemState();
}

class _DetailItemState extends State<DetailItem> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      context.read<ItemProvider>().loadLatesthandover(widget.item.localId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          "Detail Screen",
          style: GoogleFonts.poppins(
            fontSize: 25,
            fontWeight: FontWeight.bold,
            color: const Color.fromARGB(255, 200, 189, 189),
          ),
        ),
        centerTitle: true,
        backgroundColor: const Color.fromARGB(255, 69, 68, 68),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Consumer<ItemProvider>(
          builder: (context, itemProvider, child) {
            final currentItem =
                itemProvider.getItemById(widget.item.localId) ?? widget.item;
            final handover = itemProvider.latesthandover;
            final busy = itemProvider.isSyncing;
            return Card(
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            currentItem.name,
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            "\$ ${currentItem.price}",
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 10),
                      Text(
                        "Sku: ${currentItem.sku}",
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 10),
                      Row(
                        children: [
                          Text(
                            'Stock: ${currentItem.stock}',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline),
                            tooltip: 'Decrease stock',
                            onPressed: (busy || currentItem.stock <= 0)
                                ? null
                                : () async {
                                    final provider = context
                                        .read<ItemProvider>();
                                    final messenger = ScaffoldMessenger.of(
                                      context,
                                    );
                                    await provider.updateItem(
                                      currentItem.copyWith(
                                        stock: currentItem.stock - 1,
                                        updatedAt: DateTime.now(),
                                      ),
                                    );
                                    if (provider.errormsg != null &&
                                        provider.errormsg!.isNotEmpty) {
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text(provider.errormsg!),
                                        ),
                                      );
                                    }
                                  },
                          ),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline),
                            tooltip: 'Increase stock',
                            onPressed: busy
                                ? null
                                : () async {
                                    final provider = context
                                        .read<ItemProvider>();
                                    final messenger = ScaffoldMessenger.of(
                                      context,
                                    );
                                    await provider.updateItem(
                                      currentItem.copyWith(
                                        stock: currentItem.stock + 1,
                                        updatedAt: DateTime.now(),
                                      ),
                                    );
                                    if (provider.errormsg != null &&
                                        provider.errormsg!.isNotEmpty) {
                                      messenger
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          SnackBar(
                                            content: Text(provider.errormsg!),
                                          ),
                                        );
                                    }
                                  },
                          ),
                        ],
                      ),
                      SizedBox(height: 10),
                      Chip(
                        label: Text(
                          (currentItem.syncStatus),
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            icon: Icon(
                              Icons.edit,
                              color: Colors.green,
                              size: 24,
                            ),
                            onPressed: () {
                              busy
                                  ? null
                                  : Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) {
                                          return CreateItem(
                                            itemEdit: currentItem,
                                          );
                                        },
                                      ),
                                    );
                            },
                          ),
                          IconButton(
                            tooltip: 'Sync Now',
                            onPressed: busy
                                ? null
                                : () async {
                                    final messenger = ScaffoldMessenger.of(
                                      context,
                                    );
                                    final error = await itemProvider
                                        .syncItems();
                                    if (!context.mounted) return;
                                    messenger
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            error ?? 'Sync completed',
                                          ),
                                        ),
                                      );
                                  },
                            icon: busy
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.sync, color: Colors.blue),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.handshake,
                              color: Colors.orange,
                              size: 24,
                            ),
                            onPressed: busy
                                ? null
                                : () {
                                    HandoverDialog().showHandoverConfirmation(
                                      context,
                                      currentItem.localId.toString(),
                                    );
                                  },
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.delete,
                              color: Colors.red,
                              size: 24,
                            ),
                            onPressed: () {
                              DeleteDialog().showDeleteConfirmation(
                                context,
                                currentItem.localId.toString(),
                              );
                            },
                          ),
                        ],
                      ),
                      Text(
                        (DateFormat.format(currentItem.updatedAt)),
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w200,
                        ),
                      ),
                      SizedBox(height: 15),
                      if (handover != null) ...[
                        Text(
                          "Handover Details",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "To: ${handover.recepientName}",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              handover.latitude == null ||
                                      handover.longitude == null
                                  ? "No location recorded"
                                  : "Lat,Lng: ${handover.latitude}, ${handover.longitude}",
                              style: TextStyle(fontSize: 14),
                            ),
                          ],
                        ),
                        SizedBox(height: 10),
                        Text(
                          "Deliverd: ${(DateFormat.format(handover.createdAt))}",
                          style: TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 10),
                        SignatureView(base64Text: handover.signatureBase64),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Chip(label: Text(handover.syncStatus)),
                            const Spacer(),
                            if (handover.syncStatus == 'failed' ||
                                handover.syncStatus == 'pending')
                              TextButton.icon(
                                onPressed: () =>
                                    context.read<ItemProvider>().syncItems(),
                                icon: const Icon(Icons.sync),
                                label: const Text('Sync'),
                              ),
                          ],
                        ),
                        if (handover.lastError != null)
                          Text(
                            handover.lastError!,
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 12,
                            ),
                          ),
                        if (handover.remoteId?.isNotEmpty ?? false)
                          OutlinedButton.icon(
                            onPressed: itemProvider.isLoadingServerHandover
                                ? null
                                : () => context
                                      .read<ItemProvider>()
                                      .loadServerHandover(),
                            icon: const Icon(Icons.cloud_download),
                            label: Text(
                              itemProvider.isLoadingServerHandover
                                  ? 'Loading...'
                                  : 'Load signature from server',
                            ),
                          ),
                        if (itemProvider.serverHandoverError != null)
                          Text(
                            itemProvider.serverHandoverError!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        if (itemProvider.serverHandover != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Signature from server '
                            '(id ${itemProvider.serverHandover!.remoteId})',
                          ),
                          const SizedBox(height: 5),
                          SignatureView(
                            base64Text:
                                itemProvider.serverHandover!.signatureBase64,
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
