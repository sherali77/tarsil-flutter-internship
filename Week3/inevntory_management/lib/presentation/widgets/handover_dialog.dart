import 'package:flutter/material.dart';
import 'package:inevntory_management/models/location_model.dart';
import 'package:inevntory_management/presentation/providers/item_provider.dart';
import 'package:inevntory_management/presentation/utils/signature_codec.dart';
import 'package:inevntory_management/presentation/widgets/signature_pad.dart';
import 'package:provider/provider.dart';

class HandoverDialog {
  void showHandoverConfirmation(BuildContext context, String? itemId) {
    showDialog(
      context: context,
      builder: (_) => _HandoverDialogContent(itemId: itemId),
    );
  }
}

class _HandoverDialogContent extends StatefulWidget {
  final String? itemId;
  const _HandoverDialogContent({required this.itemId});

  @override
  State<_HandoverDialogContent> createState() => _HandoverDialogContentState();
}

class _HandoverDialogContentState extends State<_HandoverDialogContent> {
  final _nameController = TextEditingController();
  LocationModel? _position;
  String? _locationStatus;
  final _pad = SignaturePadController();
  String? _nameError;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _useLocation() async {
    final provider = context.read<ItemProvider>();
    final pos = await provider.getLocationUser();
    if (!mounted) return;
    setState(() {
      _position = pos;
      _locationStatus = provider.locationMessage;
    });
  }

  Future<void> _save() async {
    final itemId = widget.itemId;
    final name = _nameController.text.trim();

    if (name.isEmpty) {
      setState(() => _nameError = 'Receipient name is required');
      return;
    }
    if (_pad.isempty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("signature is required")));
      return;
    }
    if (itemId == null) return;

    setState(() {
      _nameError = null;
      _saving = true;
    });

    final provider = context.read<ItemProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final signature = await encodeSignature(_pad);
    if (!mounted) return;

    if (signature == null) {
      setState(() => _saving = false);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not read the signature, try again'),
        ),
      );
      return;
    }
    if (signature.length > maxSignatureLength) {
      setState(() => _saving = false);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Signature is too large, please sign again smaller'),
        ),
      );
      return;
    }

    final ok = await provider.addHandover(
      itemLocalId: itemId,
      recipientName: name,
      position: _position,
      sigbase64: signature,
    );

    if (!mounted) return;
    if (ok) {
      navigator.pop();
      messenger.showSnackBar(const SnackBar(content: Text('Item handed over')));
    } else {
      setState(() => _saving = false);
      messenger.showSnackBar(
        SnackBar(content: Text(provider.errormsg ?? 'Could not save handover')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLocating = context.watch<ItemProvider>().isLocating;

    return AlertDialog(
      scrollable: true,
      title: const Text('Handover Item'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            controller: _nameController,
            decoration: InputDecoration(
              labelText: 'Recipient Name',
              errorText: _nameError,
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: (isLocating || _saving) ? null : _useLocation,
            icon: isLocating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
            label: const Text('Use my location'),
          ),
          if (_position != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Location captured (±${_position!.accuracy.toStringAsFixed(0)})',
              ),
            )
          else if (_locationStatus != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '$_locationStatus. You can still continue without location.',
              ),
            )
          else
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Location is optional. You can continue without it.'),
            ),
          if (context.watch<ItemProvider>().needsLocationSettings)
            TextButton(
              onPressed: () =>
                  context.read<ItemProvider>().openLocationSettings(),
              child: const Text('Open location settings'),
            ),
          if (context.watch<ItemProvider>().needsAppSettings)
            TextButton(
              onPressed: () => context.read<ItemProvider>().openAppSettings(),
              child: const Text('Open app settings'),
            ),

          const SizedBox(height: 16),
          SignaturePad(controller: _pad),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _saving ? null : _pad.clear,
              child: const Text('Clear'),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: (_saving) ? null : _save,
          child: const Text(
            'Handover',
            style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
