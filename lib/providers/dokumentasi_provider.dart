import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/foto_dokumentasi.dart';
import '../models/kategori.dart';
import '../models/statistik_item.dart';
import '../repositories/dokumentasi_repository.dart';
import '../services/kamera_service.dart';
import '../services/penyimpanan_service.dart';

class DokumentasiProvider extends ChangeNotifier {
  final DokumentasiRepository _repository;
  final KameraService _kameraService;
  final PenyimpananService _penyimpananService;

  DokumentasiProvider({
    DokumentasiRepository? repository,
    KameraService? kameraService,
    PenyimpananService? penyimpananService,
  })  : _repository = repository ?? DokumentasiRepository(),
        _kameraService = kameraService ?? KameraService(),
        _penyimpananService = penyimpananService ?? PenyimpananService();

  List<FotoDokumentasi> _daftar = [];
  List<FotoDokumentasi> get daftar => List.unmodifiable(_daftar);
  List<FotoDokumentasi> get daftarFoto => daftar;

  List<Kategori> _daftarKategori = [];
  List<Kategori> get daftarKategori => List.unmodifiable(_daftarKategori);

  String? _kategoriTerpilih;
  String? get kategoriTerpilih => _kategoriTerpilih;

  String _kataKunciAktif = '';
  bool _terbaruDulu = true;

  static const int ukuranHalaman = 10;
  int _offset = 0;
  bool _masihAdaData = true;
  bool get masihAdaData => _masihAdaData;

  bool _memuatLagi = false;
  bool get memuatLagi => _memuatLagi;

  bool _memuat = false;
  bool get memuat => _memuat;
  bool get isLoading => _memuat;

  String? _pesanError;
  String? get pesanError => _pesanError;

  bool _kompresiAktif = true;
  bool get kompresiAktif => _kompresiAktif;

  int? _ukuranFotoTerakhir;
  int? get ukuranFotoTerakhir => _ukuranFotoTerakhir;

  void aturKompresi(bool aktif) {
    _kompresiAktif = aktif;
    notifyListeners();
  }

  void bersihkanError() {
    _pesanError = null;
    notifyListeners();
  }

  Future<void> _muatHalamanPertama() async {
    _offset = 0;
    final hasil = await _repository.getHalaman(
      limit: ukuranHalaman,
      offset: 0,
      terbaruDulu: _terbaruDulu,
      kategoriId: _kategoriTerpilih,
      kataKunci: _kataKunciAktif,
    );
    _daftar = hasil;
    _offset = hasil.length;
    _masihAdaData = hasil.length == ukuranHalaman;
  }

  Future<void> muat() async {
    _memuat = true;
    notifyListeners();
    try {
      _daftarKategori = await _repository.getAllKategori();
      await _muatHalamanPertama();
    } catch (e) {
      _pesanError = 'Gagal memuat data dokumentasi: $e';
    } finally {
      _memuat = false;
      notifyListeners();
    }
  }

  Future<void> muatLagi() async {
    if (_memuat || _memuatLagi || !_masihAdaData) return;
    _memuatLagi = true;
    notifyListeners();
    try {
      final tambahan = await _repository.getHalaman(
        limit: ukuranHalaman,
        offset: _offset,
        terbaruDulu: _terbaruDulu,
        kategoriId: _kategoriTerpilih,
        kataKunci: _kataKunciAktif,
      );
      _daftar = [..._daftar, ...tambahan];
      _offset += tambahan.length;
      _masihAdaData = tambahan.length == ukuranHalaman;
    } catch (e) {
      _pesanError = 'Gagal memuat data berikutnya: $e';
    } finally {
      _memuatLagi = false;
      notifyListeners();
    }
  }

  Future<void> muatDariPenyimpanan() => muat();

  Future<void> tambah(FotoDokumentasi foto) async {
    await _repository.insert(foto);
    await muat();
  }

  Future<void> perbarui(FotoDokumentasi foto) async {
    await _repository.update(foto);
    await muat();
  }

  Future<void> hapus(FotoDokumentasi foto) async {
    await _repository.delete(foto.id);
    // Hapus berkas pathFoto dan pathPermanen (bila ada dan berbeda).
    final daftarPath = <String>{
      foto.pathFoto,
      if (foto.pathPermanen != null) foto.pathPermanen!,
    };
    for (final path in daftarPath) {
      if (path.isEmpty) continue;
      final berkas = File(path);
      if (await berkas.exists()) {
        await berkas.delete();
      }
    }
    await muat();
  }

  Future<void> cari(String kataKunci) async {
    _kataKunciAktif = kataKunci.trim();
    await _muatHalamanPertama();
    notifyListeners();
  }

  Future<void> urutkan({required bool terbaruDulu}) async {
    _terbaruDulu = terbaruDulu;
    await _muatHalamanPertama();
    notifyListeners();
  }

  Future<void> filterKategori(String? kategoriId) async {
    _kategoriTerpilih = kategoriId;
    await _muatHalamanPertama();
    notifyListeners();
  }

  Future<List<StatistikItem>> statistikPerKategori() =>
      _repository.statistikPerKategori();

  Future<List<StatistikItem>> statistikPerBulan() =>
      _repository.statistikPerBulan();

  Future<void> imporDataContoh() async {
    final sekarang = DateTime.now();
    await _repository.insertBatch([
      FotoDokumentasi(
        id: 'contoh-1',
        pathFoto: '',
        pathPermanen: null,
        judul: 'Contoh: Gerbang Kampus',
        keterangan: 'Data contoh hasil impor batch',
        waktuAmbil: sekarang,
        lokasi: 'Kampus Terpadu',
        kategoriId: 'fasilitas',
      ),
      FotoDokumentasi(
        id: 'contoh-2',
        pathFoto: '',
        pathPermanen: null,
        judul: 'Contoh: Ruang Praktikum',
        keterangan: 'Data contoh hasil impor batch',
        waktuAmbil: sekarang.subtract(const Duration(minutes: 5)),
        lokasi: 'Gedung Lab Lantai 2',
        kategoriId: 'kegiatan',
      ),
    ]);
    await muat();
  }

  /// Mengambil foto (kamera/galeri) lalu menyimpannya permanen dan ke SQLite.
  Future<bool> ambilDanSimpanFoto({
    required bool dariKamera,
    String judul = '',
    String keterangan = '',
  }) async {
    final pathCache = dariKamera
        ? await _kameraService.ambilDariKamera(kompres: _kompresiAktif)
        : await _kameraService.pilihDariGaleri(kompres: _kompresiAktif);
    if (pathCache == null) return false;
    return tambahFotoDariCache(
      pathCache,
      judul: judul,
      keterangan: keterangan,
    );
  }

  /// Menyalin foto dari cache ke permanen dan mencatat metadata ke SQLite.
  Future<bool> tambahFotoDariCache(
    String pathCache, {
    String judul = '',
    String keterangan = '',
  }) async {
    _memuat = true;
    _pesanError = null;
    notifyListeners();
    try {
      final sekarang = DateTime.now();
      final id = sekarang.millisecondsSinceEpoch.toString();
      final pathPermanen =
          await _penyimpananService.salinKePermanen(pathCache, id);
      _ukuranFotoTerakhir = await File(pathPermanen).length();
      final foto = FotoDokumentasi(
        id: id,
        pathFoto: pathCache,
        pathPermanen: pathPermanen,
        judul: judul.isEmpty ? 'Dokumentasi $id' : judul,
        keterangan: keterangan,
        waktuAmbil: sekarang,
        kategoriId: _kategoriTerpilih ?? 'umum',
      );
      await tambah(foto);
      return true;
    } catch (e) {
      _pesanError = 'Gagal menyimpan foto: $e';
      _memuat = false;
      notifyListeners();
      return false;
    }
  }

  Future<List<File>> daftarBerkas() => _penyimpananService.daftarBerkas();

  Future<void> hapusFoto(String id) async {
    final foto = await _repository.getById(id);
    if (foto == null) return;
    await hapus(foto);
  }

  Future<void> hapusBerkasDariPath(String path) async {
    final cocok = _daftar.where(
      (f) => f.pathPermanen == path || f.pathFoto == path,
    );
    if (cocok.isNotEmpty) {
      await hapus(cocok.first);
      return;
    }
    await _penyimpananService.hapusBerkas(path);
    notifyListeners();
  }

  Future<void> perbaruiKeterangan(String id, String keterangan) async {
    final foto = await _repository.getById(id);
    if (foto == null) return;
    await perbarui(foto.copyWith(keterangan: keterangan));
  }

  Future<bool> eksporFotoKeGaleri(FotoDokumentasi foto) async {
    final pathPermanen = foto.pathPermanen;
    if (pathPermanen == null || pathPermanen.isEmpty) {
      _pesanError = 'Foto belum tersimpan di penyimpanan permanen.';
      notifyListeners();
      return false;
    }
    _pesanError = null;
    try {
      await _penyimpananService.eksporKeGaleriPublik(pathPermanen);
      return true;
    } catch (e) {
      _pesanError = 'Gagal mengekspor foto ke galeri: $e';
      notifyListeners();
      return false;
    }
  }

  Future<String?> backupCatatan() async {
    _pesanError = null;
    try {
      await _penyimpananService.simpanCatatanJson(_daftar);
      return await _penyimpananService.backupCatatanJson();
    } catch (e) {
      _pesanError = 'Gagal membuat backup catatan: $e';
      notifyListeners();
      return null;
    }
  }

  Future<List<File>> daftarBackupCatatan() =>
      _penyimpananService.daftarBackupCatatan();

  Future<bool> pulihkanCatatan(String pathBackup) async {
    _pesanError = null;
    try {
      await _penyimpananService.pulihkanCatatanJson(pathBackup);
      final dipulihkan = await _penyimpananService.bacaCatatanJson();
      await _repository.insertBatch(dipulihkan);
      await muat();
      return true;
    } catch (e) {
      _pesanError = 'Gagal memulihkan catatan: $e';
      notifyListeners();
      return false;
    }
  }

  /// Mengekspor seluruh data dokumentasi dari SQLite ke berkas katalog.csv.
  Future<String?> eksporCsv() async {
    _pesanError = null;
    try {
      final semua = await _repository.getAll();
      return await _penyimpananService.eksporKeCsv(semua);
    } catch (e) {
      _pesanError = 'Gagal mengekspor CSV: $e';
      notifyListeners();
      return null;
    }
  }
}
