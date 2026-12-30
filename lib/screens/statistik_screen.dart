import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/statistik_item.dart';
import '../providers/dokumentasi_provider.dart';

class StatistikScreen extends StatefulWidget {
  const StatistikScreen({super.key});

  @override
  State<StatistikScreen> createState() => _StatistikScreenState();
}

class _StatistikScreenState extends State<StatistikScreen> {
  late Future<(List<StatistikItem>, List<StatistikItem>)> _statistikFuture;

  @override
  void initState() {
    super.initState();
    _statistikFuture = _muatStatistik();
  }

  Future<(List<StatistikItem>, List<StatistikItem>)> _muatStatistik() async {
    final provider = context.read<DokumentasiProvider>();
    final perKategori = await provider.statistikPerKategori();
    final perBulan = await provider.statistikPerBulan();
    return (perKategori, perBulan);
  }

  void _segarkan() {
    setState(() {
      _statistikFuture = _muatStatistik();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistik Dokumentasi'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Segarkan',
            onPressed: _segarkan,
          ),
        ],
      ),
      body: FutureBuilder<(List<StatistikItem>, List<StatistikItem>)>(
        future: _statistikFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Gagal memuat statistik: ${snapshot.error}'),
            );
          }
          final (perKategori, perBulan) =
              snapshot.data ?? (<StatistikItem>[], <StatistikItem>[]);
          final total = perKategori.fold<int>(0, (sum, e) => sum + e.jumlah);

          if (total == 0) {
            return const Center(
              child: Text('Belum ada data dokumentasi untuk dihitung.'),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.analytics),
                  title: const Text('Total Dokumentasi'),
                  trailing: Text(
                    '$total',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Jumlah per Kategori',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              ...perKategori.map(
                (item) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.label_outline),
                    title: Text(item.label),
                    trailing: Chip(label: Text('${item.jumlah}')),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Jumlah per Bulan',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              ...perBulan.map(
                (item) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.calendar_month),
                    title: Text(item.label),
                    trailing: Chip(label: Text('${item.jumlah}')),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
