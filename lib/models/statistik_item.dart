class StatistikItem {
  final String label;
  final int jumlah;

  const StatistikItem({
    required this.label,
    required this.jumlah,
  });

  factory StatistikItem.fromMap(Map<String, Object?> map) {
    return StatistikItem(
      label: (map['label'] as String?) ?? 'Tanpa Kategori',
      jumlah: (map['jumlah'] as num?)?.toInt() ?? 0,
    );
  }
}
