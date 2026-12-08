class ItemValidator {
  String? nameValidate(String? name) {
    if (name == null || name.trim().isEmpty) {
      return "Name should not be empty";
    }
    return null;
  }

  String? priceValidate(String? price) {
    final value = double.tryParse((price ?? '').trim());
    if (value == null || !value.isFinite || value <= 0) {
      return 'Invalid price';
    }
    return null;
  }

  String? skuValidate(String? sku) {
    if (sku == null || sku.trim().isEmpty) {
      return "Sku should not be empty";
    }
    return null;
  }

  String? stockValidate(String? stock) {
    final value = int.tryParse(stock ?? '');
    if (value == null || value < 0) {
      return "Invalid stock entered";
    }
    return null;
  }
}
