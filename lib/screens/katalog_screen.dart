import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/dokumentasi_provider.dart';
import '../utils/format_ukuran.dart';
import 'daftar_berkas_screen.dart';
import 'detail_foto_screen.dart';
import 'galeri_screen.dart';
import 'statistik_screen.dart';

class KatalogScreen extends StatefulWidget {
  const KatalogScreen({super.key});

  @override
  State<KatalogScreen> createState() => _KatalogScreenState();
}

class _KatalogScreenState extends State<KatalogScreen> {
  bool _terbaruDulu = true;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_saatGulir);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DokumentasiProvider>().muat();
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_saatGulir);
    _scrollController.dispose();
    super.dispose();
  }

  void _saatGulir() {
    if (!_scrollController.hasClients) return;
    final posisi = _scrollController.position;
    if (posisi.pixels >= posisi.maxScrollExtent - 200) {
      context.read<DokumentasiProvider>().muatLagi();
    }
  }

  Future<void> _ambilFoto(BuildContext context, bool dariKamera) async {
    final provider = context.read<DokumentasiProvider>();
    final berhasil = await provider.ambilDanSimpanFoto(dariKamera: dariKamera);
    if (!context.mounted) return;
    final String pesan;
    if (berhasil) {
      final ukuran = provider.ukuranFotoTerakhir;
      final mode = provider.kompresiAktif ? 'terkompresi' : 'asli';
      pesan = ukuran != null
          ? 'Foto tersimpan permanen (${formatUkuran(ukuran)}, $mode).'
          : 'Foto tersimpan permanen.';
    } else {
      pesan = provider.pesanError ?? 'Pengambilan foto dibatalkan.';
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  Future<void> _eksporCsv(BuildContext context) async {
    final provider = context.read<DokumentasiProvider>();
    final path = await provider.eksporCsv();
    if (!context.mounted) return;
    if (path != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('CSV berhasil diekspor ke:\n$path')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.pesanError ?? 'Gagal mengekspor CSV.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DokumentasiProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Katalog Dokumentasi'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sort),
            tooltip: 'Urutkan',
            onPressed: () {
              _terbaruDulu = !_terbaruDulu;
              provider.urutkan(terbaruDulu: _terbaruDulu);
            },
          ),
          IconButton(
            icon: const Icon(Icons.library_add),
            tooltip: 'Impor data contoh',
            onPressed: () => provider.imporDataContoh(),
          ),
          IconButton(
            icon: const Icon(Icons.bar_chart),
            tooltip: 'Statistik',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const StatistikScreen()),
              );
            },
          ),
          PopupMenuButton<String>(
            tooltip: 'Menu lainnya',
            onSelected: (aksi) {
              if (aksi == 'csv') {
                _eksporCsv(context);
              } else if (aksi == 'galeri') {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const GaleriScreen()),
                );
              } else if (aksi == 'berkas') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const DaftarBerkasScreen(),
                  ),
                );
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'csv',
                child: ListTile(
                  leading: Icon(Icons.download),
                  title: Text('Ekspor CSV'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'galeri',
                child: ListTile(
                  leading: Icon(Icons.photo_library),
                  title: Text('Galeri Foto'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'berkas',
                child: ListTile(
                  leading: Icon(Icons.folder_open),
                  title: Text('Daftar Berkas'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                labelText: 'Cari judul atau keterangan',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: provider.cari,
            ),
          ),
          if (provider.daftarKategori.isNotEmpty)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: const Text('Semua'),
                      selected: provider.kategoriTerpilih == null,
                      onSelected: (_) => provider.filterKategori(null),
                    ),
                  ),
                  ...provider.daftarKategori.map(
                    (kat) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(kat.nama),
                        selected: provider.kategoriTerpilih == kat.id,
                        onSelected: (_) => provider.filterKategori(kat.id),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: provider.memuat
                ? const Center(child: CircularProgressIndicator())
                : provider.daftar.isEmpty
                    ? const Center(
                        child: Text('Belum ada data dokumentasi.'),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        itemCount: provider.daftar.length +
                            (provider.masihAdaData ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index >= provider.daftar.length) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Center(
                                child: provider.memuatLagi
                                    ? const CircularProgressIndicator()
                                    : OutlinedButton(
                                        onPressed: provider.muatLagi,
                                        child: const Text('Muat Lagi'),
                                      ),
                              ),
                            );
                          }
                          final foto = provider.daftar[index];
                          final berkas = File(foto.pathTampil);
                          return ListTile(
                            leading: foto.pathTampil.isNotEmpty &&
                                    berkas.existsSync()
                                ? Image.file(
                                    berkas,
                                    width: 56,
                                    height: 56,
                                    fit: BoxFit.cover,
                                  )
                                : const Icon(
                                    Icons.image_not_supported,
                                    size: 40,
                                  ),
                            title: Text(foto.judul),
                            subtitle: Text(
                              [
                                if (foto.namaKategori != null &&
                                    foto.namaKategori!.isNotEmpty)
                                  'Kategori: ${foto.namaKategori}',
                                if (foto.keterangan.isNotEmpty) foto.keterangan,
                                if (foto.lokasi.isNotEmpty)
                                  'Lokasi: ${foto.lokasi}',
                                '${foto.waktuAmbil}',
                              ].join('\n'),
                            ),
                            isThreeLine: true,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => DetailFotoScreen(
                                    foto: foto,
                                    pathFoto: foto.pathTampil,
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _ambilFoto(context, true),
        tooltip: 'Ambil Foto',
        child: const Icon(Icons.camera_alt),
      ),
    );
  }
}
