import 'dart:convert';
import 'dart:io';

import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';

import '../models/foto_dokumentasi.dart';

class PenyimpananService {
  static const String namaFolder = 'dokumentasi_lapangan';
  static const List<String> ekstensiFoto = ['.jpg', '.jpeg', '.png'];

  /// Direktori permanen khusus aplikasi untuk foto dokumentasi.
  Future<Directory> direktoriPermanen() async {
    final dokumen = await getApplicationDocumentsDirectory();
    final dir = Directory('${dokumen.path}/$namaFolder');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Direktori cache/sementara (foto image_picker umumnya di sini).
  Future<Directory> direktoriSementara() => getTemporaryDirectory();

  /// Direktori eksternal khusus aplikasi (Android saja, bisa null).
  Future<String?> pathEksternal() async {
    final dir = await getExternalStorageDirectory();
    return dir?.path;
  }

  String _ekstensi(String path) {
    final titik = path.lastIndexOf('.');
    if (titik < 0) return '';
    return path.substring(titik).toLowerCase();
  }

  /// Menyalin foto dari cache ke penyimpanan permanen.
  /// Mengembalikan path permanen berkas hasil salinan.
  Future<String> salinKePermanen(String pathSumber, String id) async {
    final ekstensi = _ekstensi(pathSumber);
    if (!ekstensiFoto.contains(ekstensi)) {
      throw FormatException('Ekstensi berkas tidak didukung: $ekstensi');
    }
    final sumber = File(pathSumber);
    if (!await sumber.exists()) {
      throw FileSystemException('Berkas sumber tidak ditemukan', pathSumber);
    }
    final dir = await direktoriPermanen();
    if (pathSumber.startsWith('${dir.path}/')) return pathSumber;
    final tujuan = File('${dir.path}/foto_$id$ekstensi');
    final hasil = await sumber.copy(tujuan.path);
    return hasil.path;
  }

  /// Mendaftar berkas di direktori permanen, terbaru lebih dulu.
  Future<List<File>> daftarBerkas() async {
    final dir = await direktoriPermanen();
    final berkas = <File>[];
    await for (final entitas in dir.list()) {
      if (entitas is File) berkas.add(entitas);
    }
    final stat = <File, DateTime>{};
    for (final b in berkas) {
      stat[b] = (await b.stat()).modified;
    }
    berkas.sort((a, b) => stat[b]!.compareTo(stat[a]!));
    return berkas;
  }

  /// Menghapus berkas, hanya bila berada di direktori aplikasi.
  Future<void> hapusBerkas(String path) async {
    final dir = await direktoriPermanen();
    if (!path.startsWith('${dir.path}/')) {
      throw ArgumentError('Berkas di luar direktori aplikasi tidak boleh dihapus.');
    }
    final berkas = File(path);
    if (await berkas.exists()) await berkas.delete();
  }

  static const String namaCatatan = 'catatan_dokumentasi.json';

  Future<File> _berkasCatatan() async {
    final dir = await direktoriPermanen();
    return File('${dir.path}/$namaCatatan');
  }

  /// Menulis metadata seluruh foto ke catatan JSON pendamping.
  Future<void> simpanCatatanJson(List<FotoDokumentasi> daftar) async {
    final berkas = await _berkasCatatan();
    final isi = jsonEncode(daftar.map((f) => f.toJson()).toList());
    await berkas.writeAsString(isi, flush: true);
  }

  /// Membaca metadata foto dari catatan JSON.
  /// Mengembalikan daftar kosong bila catatan belum ada atau rusak.
  Future<List<FotoDokumentasi>> bacaCatatanJson() async {
    final berkas = await _berkasCatatan();
    if (!await berkas.exists()) return [];
    try {
      final isi = await berkas.readAsString();
      if (isi.trim().isEmpty) return [];
      final data = jsonDecode(isi) as List<dynamic>;
      return data
          .map((e) => FotoDokumentasi.fromJson(e as Map<String, dynamic>))
          .toList();
    } on FormatException {
      return [];
    }
  }

  /// Mengekspor satu foto permanen ke galeri publik perangkat.
  Future<void> eksporKeGaleriPublik(String pathPermanen) async {
    final dir = await direktoriPermanen();
    if (!pathPermanen.startsWith('${dir.path}/')) {
      throw ArgumentError('Hanya berkas permanen di direktori aplikasi yang dapat diekspor.');
    }
    final berkas = File(pathPermanen);
    if (!await berkas.exists()) {
      throw FileSystemException('Berkas foto permanen tidak ditemukan', pathPermanen);
    }
    await Gal.putImage(pathPermanen);
  }

  static const String awalanBackup = 'catatan_backup_';

  /// Menyalin catatan_dokumentasi.json menjadi berkas backup bertanggal.
  Future<String> backupCatatanJson() async {
    final sumber = await _berkasCatatan();
    if (!await sumber.exists()) {
      throw FileSystemException(
        'Berkas catatan belum ada untuk dibackup',
        sumber.path,
      );
    }
    final dir = await direktoriPermanen();
    final sekarang = DateTime.now();
    String dua(int n) => n.toString().padLeft(2, '0');
    final timestamp =
        '${sekarang.year}${dua(sekarang.month)}${dua(sekarang.day)}_'
        '${dua(sekarang.hour)}${dua(sekarang.minute)}${dua(sekarang.second)}';
    final tujuan = File('${dir.path}/$awalanBackup$timestamp.json');
    final hasil = await sumber.copy(tujuan.path);
    return hasil.path;
  }

  /// Mendaftar seluruh berkas backup catatan JSON, terbaru lebih dulu.
  Future<List<File>> daftarBackupCatatan() async {
    final semua = await daftarBerkas();
    return semua.where((berkas) {
      final nama = berkas.path.split('/').last;
      return nama.startsWith(awalanBackup) && nama.endsWith('.json');
    }).toList();
  }

  /// Memulihkan catatan_dokumentasi.json dari berkas backup terpilih.
  Future<void> pulihkanCatatanJson(String pathBackup) async {
    final dir = await direktoriPermanen();
    if (!pathBackup.startsWith('${dir.path}/')) {
      throw ArgumentError(
        'Berkas backup di luar direktori aplikasi tidak diizinkan.',
      );
    }
    final backup = File(pathBackup);
    if (!await backup.exists()) {
      throw FileSystemException('Berkas backup tidak ditemukan', pathBackup);
    }
    final catatan = await _berkasCatatan();
    await backup.copy(catatan.path);
  }

  static const String namaCsv = 'katalog.csv';

  String _escapeCsv(String? nilai) {
    final teks = nilai ?? '';
    if (teks.contains(',') ||
        teks.contains('"') ||
        teks.contains('\n') ||
        teks.contains('\r')) {
      return '"${teks.replaceAll('"', '""')}"';
    }
    return teks;
  }

  /// Mengekspor seluruh baris dokumentasi menjadi berkas katalog.csv
  /// di direktori dokumen aplikasi.
  Future<String> eksporKeCsv(List<FotoDokumentasi> daftar) async {
    final dokumen = await getApplicationDocumentsDirectory();
    final berkas = File('${dokumen.path}/$namaCsv');
    final buffer = StringBuffer();
    buffer.writeln('id,judul,path_foto,path_permanen,keterangan,waktu_ambil');
    for (final foto in daftar) {
      buffer.writeln([
        _escapeCsv(foto.id),
        _escapeCsv(foto.judul),
        _escapeCsv(foto.pathFoto),
        _escapeCsv(foto.pathPermanen),
        _escapeCsv(foto.keterangan),
        _escapeCsv(foto.waktuAmbil.toIso8601String()),
      ].join(','));
    }
    await berkas.writeAsString(buffer.toString(), flush: true);
    return berkas.path;
  }
}
