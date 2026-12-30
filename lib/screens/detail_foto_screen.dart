import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/foto_dokumentasi.dart';
import '../providers/dokumentasi_provider.dart';
import '../utils/format_ukuran.dart';
import '../utils/izin_perangkat.dart';
import 'edit_dokumentasi_dialog.dart';

class DetailFotoScreen extends StatelessWidget {
  final FotoDokumentasi foto;
  final String pathFoto;

  const DetailFotoScreen({super.key, required this.foto, required this.pathFoto});

  Future<void> _eksporKeGaleri(BuildContext context) async {
    final status = await mintaIzinGaleri();
    if (!context.mounted) return;

    if (status == StatusIzin.ditolak) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Izin media ditolak. Foto tidak dapat diekspor ke galeri.'),
        ),
      );
      return;
    }

    if (status == StatusIzin.ditolakPermanen) {
      final buka = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Izin Media Diperlukan'),
          content: const Text(
            'Izin akses foto/media ditolak permanen. '
            'Aktifkan izin melalui Pengaturan aplikasi untuk mengekspor foto.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Buka Pengaturan'),
            ),
          ],
        ),
      );
      if (buka == true) await bukaPengaturanAplikasi();
      return;
    }

    final provider = context.read<DokumentasiProvider>();
    final berhasil = await provider.eksporFotoKeGaleri(foto);
    if (!context.mounted) return;

    final pesan = berhasil
        ? 'Foto berhasil diekspor ke galeri publik.'
        : (provider.pesanError ?? 'Gagal mengekspor foto ke galeri.');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  @override
  Widget build(BuildContext context) {
    final daftar = context.watch<DokumentasiProvider>().daftar;
    final fotoAktif = daftar.cast<FotoDokumentasi?>().firstWhere(
          (item) => item?.id == foto.id,
          orElse: () => foto,
        )!;
    final berkas = File(pathFoto);
    return Scaffold(
      appBar: AppBar(
        title: Text(fotoAktif.judul),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'Edit Dokumentasi',
            onPressed: () => showDialog(
              context: context,
              builder: (_) => EditDokumentasiDialog(foto: fotoAktif),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            tooltip: 'Hapus Dokumentasi',
            onPressed: () async {
              await context.read<DokumentasiProvider>().hapus(fotoAktif);
              if (context.mounted) Navigator.pop(context);
            },
          ),
          IconButton(
            icon: const Icon(Icons.save_alt),
            tooltip: 'Ekspor ke Galeri',
            onPressed: () => _eksporKeGaleri(context),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: InteractiveViewer(
              child: Image.file(
                berkas,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const Center(
                  child: Text('Berkas foto tidak ditemukan di penyimpanan.'),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (fotoAktif.namaKategori != null &&
                    fotoAktif.namaKategori!.isNotEmpty)
                  Text('Kategori: ${fotoAktif.namaKategori}'),
                if (fotoAktif.keterangan.isNotEmpty) Text(fotoAktif.keterangan),
                if (fotoAktif.lokasi.isNotEmpty)
                  Text('Lokasi: ${fotoAktif.lokasi}'),
                Text('Diambil: ${formatTanggal(fotoAktif.waktuAmbil)}'),
                const SizedBox(height: 8),
                Text(
                  'Path: $pathFoto',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
