import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/dokumentasi_provider.dart';
import '../utils/format_ukuran.dart';
import 'detail_foto_screen.dart';

enum ModeUrutanBerkas { terbaru, terlama, terbesar, terkecil }

class DaftarBerkasScreen extends StatefulWidget {
  const DaftarBerkasScreen({super.key});

  @override
  State<DaftarBerkasScreen> createState() => _DaftarBerkasScreenState();
}

class _DaftarBerkasScreenState extends State<DaftarBerkasScreen> {
  late Future<List<(File, int, DateTime)>> _berkasFuture;
  final TextEditingController _cariController = TextEditingController();
  String _kataKunci = '';
  ModeUrutanBerkas _modeUrutan = ModeUrutanBerkas.terbaru;

  @override
  void initState() {
    super.initState();
    _berkasFuture = _muatBerkas();
  }

  @override
  void dispose() {
    _cariController.dispose();
    super.dispose();
  }

  Future<List<(File, int, DateTime)>> _muatBerkas() async {
    final provider = context.read<DokumentasiProvider>();
    final berkas = await provider.daftarBerkas();
    final hasil = <(File, int, DateTime)>[];
    for (final b in berkas) {
      final stat = await b.stat();
      hasil.add((b, stat.size, stat.modified));
    }
    return hasil;
  }

  void _segarkan() {
    setState(() {
      _berkasFuture = _muatBerkas();
    });
  }

  bool _berkasGambar(String path) {
    final p = path.toLowerCase();
    return p.endsWith('.jpg') || p.endsWith('.jpeg') || p.endsWith('.png');
  }

  List<(File, int, DateTime)> _saringDanUrutkan(
    List<(File, int, DateTime)> daftar,
  ) {
    final query = _kataKunci.trim().toLowerCase();
    final hasil = query.isEmpty
        ? List<(File, int, DateTime)>.of(daftar)
        : daftar
            .where(
              (item) => namaBerkas(item.$1.path).toLowerCase().contains(query),
            )
            .toList();

    hasil.sort((a, b) {
      switch (_modeUrutan) {
        case ModeUrutanBerkas.terbaru:
          return b.$3.compareTo(a.$3);
        case ModeUrutanBerkas.terlama:
          return a.$3.compareTo(b.$3);
        case ModeUrutanBerkas.terbesar:
          return b.$2.compareTo(a.$2);
        case ModeUrutanBerkas.terkecil:
          return a.$2.compareTo(b.$2);
      }
    });
    return hasil;
  }

  Future<void> _konfirmasiHapus(File berkas) async {
    final setuju = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Berkas'),
        content: Text('Hapus ${namaBerkas(berkas.path)} dari penyimpanan?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (setuju != true || !mounted) return;
    await context.read<DokumentasiProvider>().hapusBerkasDariPath(berkas.path);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Berkas dihapus dari penyimpanan.')),
    );
    _segarkan();
  }

  Future<void> _backupCatatan() async {
    final provider = context.read<DokumentasiProvider>();
    final pathBackup = await provider.backupCatatan();
    if (!mounted) return;
    final pesan = pathBackup != null
        ? 'Backup tersimpan: ${namaBerkas(pathBackup)}'
        : (provider.pesanError ?? 'Gagal membuat backup catatan.');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
    if (pathBackup != null) _segarkan();
  }

  Future<void> _pilihDanPulihkanBackup() async {
    final provider = context.read<DokumentasiProvider>();
    final daftarBackup = await provider.daftarBackupCatatan();
    if (!mounted) return;
    if (daftarBackup.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada berkas backup catatan JSON.')),
      );
      return;
    }

    final terpilih = await showDialog<File>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Pulihkan Catatan JSON'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: daftarBackup.length,
            itemBuilder: (context, indeks) {
              final berkas = daftarBackup[indeks];
              return ListTile(
                leading: const Icon(Icons.restore),
                title: Text(namaBerkas(berkas.path)),
                onTap: () => Navigator.pop(dialogContext, berkas),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
        ],
      ),
    );
    if (terpilih == null || !mounted) return;

    final berhasil = await provider.pulihkanCatatan(terpilih.path);
    if (!mounted) return;
    final pesan = berhasil
        ? 'Catatan dipulihkan dari ${namaBerkas(terpilih.path)}.'
        : (provider.pesanError ?? 'Gagal memulihkan catatan.');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
    if (berhasil) _segarkan();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Berkas'),
        actions: [
          PopupMenuButton<ModeUrutanBerkas>(
            icon: const Icon(Icons.sort),
            tooltip: 'Urutkan berkas',
            initialValue: _modeUrutan,
            onSelected: (mode) {
              setState(() => _modeUrutan = mode);
            },
            itemBuilder: (context) => [
              CheckedPopupMenuItem(
                value: ModeUrutanBerkas.terbaru,
                checked: _modeUrutan == ModeUrutanBerkas.terbaru,
                child: const Text('Tanggal: Terbaru'),
              ),
              CheckedPopupMenuItem(
                value: ModeUrutanBerkas.terlama,
                checked: _modeUrutan == ModeUrutanBerkas.terlama,
                child: const Text('Tanggal: Terlama'),
              ),
              CheckedPopupMenuItem(
                value: ModeUrutanBerkas.terbesar,
                checked: _modeUrutan == ModeUrutanBerkas.terbesar,
                child: const Text('Ukuran: Terbesar'),
              ),
              CheckedPopupMenuItem(
                value: ModeUrutanBerkas.terkecil,
                checked: _modeUrutan == ModeUrutanBerkas.terkecil,
                child: const Text('Ukuran: Terkecil'),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Segarkan',
            onPressed: _segarkan,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            tooltip: 'Backup & Pulihkan',
            onSelected: (aksi) {
              if (aksi == 'backup') {
                _backupCatatan();
              } else if (aksi == 'restore') {
                _pilihDanPulihkanBackup();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'backup',
                child: Text('Backup Catatan JSON'),
              ),
              PopupMenuItem(
                value: 'restore',
                child: Text('Pulihkan Catatan JSON'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              controller: _cariController,
              decoration: InputDecoration(
                hintText: 'Cari nama berkas...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _kataKunci.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        tooltip: 'Hapus pencarian',
                        onPressed: () {
                          _cariController.clear();
                          setState(() => _kataKunci = '');
                        },
                      )
                    : null,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (nilai) {
                setState(() => _kataKunci = nilai);
              },
            ),
          ),
          Expanded(
            child: FutureBuilder<List<(File, int, DateTime)>>(
              future: _berkasFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Gagal membaca berkas: ${snapshot.error}'),
                  );
                }
                final semuaBerkas = snapshot.data ?? [];
                if (semuaBerkas.isEmpty) {
                  return const Center(
                    child: Text('Belum ada berkas di penyimpanan permanen.'),
                  );
                }
                final daftar = _saringDanUrutkan(semuaBerkas);
                if (daftar.isEmpty) {
                  return Center(
                    child: Text(
                      'Tidak ada berkas yang cocok dengan "$_kataKunci".',
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: daftar.length,
                  itemBuilder: (context, indeks) {
                    final (berkas, ukuran, diubah) = daftar[indeks];
                    final gambar = _berkasGambar(berkas.path);
                    return ListTile(
                      leading: gambar
                          ? Image.file(
                              berkas,
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                            )
                          : const Icon(Icons.description, size: 40),
                      title: Text(namaBerkas(berkas.path)),
                      subtitle: Text(
                        '${formatUkuran(ukuran)} • ${formatTanggal(diubah)}',
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete),
                        tooltip: 'Hapus berkas',
                        onPressed: () => _konfirmasiHapus(berkas),
                      ),
                      onTap: gambar
                          ? () {
                              final provider =
                                  context.read<DokumentasiProvider>();
                              final cocok = provider.daftarFoto.where(
                                (item) => item.pathTampil == berkas.path,
                              );
                              if (cocok.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Metadata foto tidak ditemukan.',
                                    ),
                                  ),
                                );
                                return;
                              }
                              final foto = cocok.first;
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => DetailFotoScreen(
                                    foto: foto,
                                    pathFoto: foto.pathTampil,
                                  ),
                                ),
                              );
                            }
                          : null,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
