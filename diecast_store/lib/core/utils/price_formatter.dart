String formatRupiah(double price) {
  final str = price.toInt().toString();
  final buffer = StringBuffer();
  var count = 0;

  for (var i = str.length - 1; i >= 0; i--) {
    if (count > 0 && count % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(str[i]);
    count++;
  }

  return 'Rp. ${buffer.toString().split('').reversed.join()}';
}
