import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:inevntory_management/models/item.dart';
import 'package:inevntory_management/presentation/providers/item_provider.dart';
import 'package:inevntory_management/presentation/utils/item_validator.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

class CreateItem extends StatefulWidget {
  final Item? itemEdit;
  const CreateItem({super.key, this.itemEdit});
  @override
  State<StatefulWidget> createState() => _CreateItemState();
}

class _CreateItemState extends State<CreateItem> {
  late TextEditingController _nameController;
  late TextEditingController _priceController;
  late TextEditingController _skuController;
  late TextEditingController _stockController;
  final _formKey = GlobalKey<FormState>();
  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.itemEdit != null ? widget.itemEdit!.name : '',
    );
    _priceController = TextEditingController(
      text: widget.itemEdit != null ? widget.itemEdit!.price.toString() : '',
    );
    _skuController = TextEditingController(
      text: widget.itemEdit != null ? widget.itemEdit!.sku : '',
    );
    _stockController = TextEditingController(
      text: widget.itemEdit != null ? widget.itemEdit!.stock.toString() : '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _skuController.dispose();
    _stockController.dispose();
    super.dispose();
  }

  Future<bool> _save() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text("Please fill all fields correctly")));
      return false;
    }
    final provider = context.read<ItemProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final name = _nameController.text.trim();
    final price = double.parse(_priceController.text.trim());
    final sku = _skuController.text.trim();
    final stock = int.parse(_stockController.text.trim());
    final editing = widget.itemEdit;
    bool savedLocally;
    if (editing == null) {
      final item = Item(
        localId: const Uuid().v4(),
        remoteId: null,
        name: name,
        price: price,
        sku: sku,
        stock: stock,
      );
      savedLocally = await provider.addItem(item);
    } else {
      final updated = editing.copyWith(
        name: name,
        price: price,
        sku: sku,
        stock: stock,
        updatedAt: DateTime.now(),
      );
      savedLocally = await provider.updateItem(updated);
    }
    if (provider.errormsg != null && provider.errormsg!.isNotEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(provider.errormsg!)),
      );
    }else{
      messenger..hideCurrentSnackBar()..showSnackBar(
        SnackBar(content: Text(editing == null ? "Item added" : "Item updated")),
      );
    }
    return savedLocally;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: Text(
          "Add Screen",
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
        padding: EdgeInsets.all(15),
        child: Form(
          key: _formKey,
          child: ListView(
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: "name",
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: ItemValidator().nameValidate,
                ),
                SizedBox(height: 10),
                TextFormField(
                  controller: _priceController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: "price",
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: ItemValidator().priceValidate,
                ),
                SizedBox(height: 10),
                TextFormField(
                  controller: _skuController,
                  decoration: InputDecoration(
                    labelText: "sku",
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: ItemValidator().skuValidate,
                ),
                SizedBox(height: 10),
                TextFormField(
                  controller: _stockController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: "stock",
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: ItemValidator().stockValidate,
                ),
                SizedBox(height: 15),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: const Color.fromARGB(255, 66, 76, 80),
                  ),
                  child: Text(
                    "Save Item",
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onPressed: () async {
                    final saved = await _save();
                    if (!saved || !mounted) return;
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
        ),
      ),
    );
  }
}
