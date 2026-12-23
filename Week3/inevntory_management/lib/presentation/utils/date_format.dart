class DateFormat {
  static String format(DateTime dt) {
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return "${dt.day}/${dt.month}/${dt.year} at $h:$m $period";
  }
}
