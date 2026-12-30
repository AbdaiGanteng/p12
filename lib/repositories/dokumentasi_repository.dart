import 'package:sqflite/sqflite.dart';

import '../data/database_helper.dart';
import '../models/foto_dokumentasi.dart';
import '../models/kategori.dart';
import '../models/statistik_item.dart';

class DokumentasiRepository {
  final DatabaseHelper _databaseHelper;

  DokumentasiRepository({DatabaseHelper? databaseHelper})
      : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  Future<Database> get _db => _databaseHelper.database;

  static const String _selectJoin = '''
    SELECT d.*, k.nama AS nama_kategori
    FROM ${DatabaseHelper.tabelDokumentasi} d
    LEFT JOIN ${DatabaseHelper.tabelKategori} k
      ON d.kategori_id = k.id
  ''';

  Future<void> insert(FotoDokumentasi foto) async {
    final db = await _db;
    await db.insert(
      DatabaseHelper.tabelDokumentasi,
      foto.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<FotoDokumentasi>> getAll() async {
    final db = await _db;
    final baris = await db.rawQuery(
      '$_selectJoin ORDER BY d.waktu_ambil DESC',
    );
    return baris.map(FotoDokumentasi.fromMap).toList();
  }

  Future<FotoDokumentasi?> getById(String id) async {
    final db = await _db;
    final baris = await db.rawQuery(
      '$_selectJoin WHERE d.id = ? LIMIT 1',
      [id],
    );
    if (baris.isEmpty) return null;
    return FotoDokumentasi.fromMap(baris.first);
  }

  Future<void> update(FotoDokumentasi foto) async {
    final db = await _db;
    await db.update(
      DatabaseHelper.tabelDokumentasi,
      foto.toMap(),
      where: 'id = ?',
      whereArgs: [foto.id],
    );
  }

  Future<void> delete(String id) async {
    final db = await _db;
    await db.delete(
      DatabaseHelper.tabelDokumentasi,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<FotoDokumentasi>> search(
    String kataKunci, {
    String? kategoriId,
  }) async {
    final db = await _db;
    final pola = '%$kataKunci%';
    if (kategoriId != null && kategoriId.isNotEmpty) {
      final baris = await db.rawQuery(
        '$_selectJoin WHERE (d.judul LIKE ? OR d.keterangan LIKE ?) AND d.kategori_id = ? ORDER BY d.waktu_ambil DESC',
        [pola, pola, kategoriId],
      );
      return baris.map(FotoDokumentasi.fromMap).toList();
    }
    final baris = await db.rawQuery(
      '$_selectJoin WHERE d.judul LIKE ? OR d.keterangan LIKE ? ORDER BY d.waktu_ambil DESC',
      [pola, pola],
    );
    return baris.map(FotoDokumentasi.fromMap).toList();
  }

  Future<List<FotoDokumentasi>> getAllTerurut({
    bool terbaruDulu = true,
    String? kategoriId,
  }) async {
    final db = await _db;
    final arah = terbaruDulu ? 'DESC' : 'ASC';
    if (kategoriId != null && kategoriId.isNotEmpty) {
      final baris = await db.rawQuery(
        '$_selectJoin WHERE d.kategori_id = ? ORDER BY d.waktu_ambil $arah',
        [kategoriId],
      );
      return baris.map(FotoDokumentasi.fromMap).toList();
    }
    final baris = await db.rawQuery(
      '$_selectJoin ORDER BY d.waktu_ambil $arah',
    );
    return baris.map(FotoDokumentasi.fromMap).toList();
  }

  Future<List<FotoDokumentasi>> getByKategori(String kategoriId) async {
    final db = await _db;
    final baris = await db.rawQuery(
      '$_selectJoin WHERE d.kategori_id = ? ORDER BY d.waktu_ambil DESC',
      [kategoriId],
    );
    return baris.map(FotoDokumentasi.fromMap).toList();
  }

  Future<List<FotoDokumentasi>> getHalaman({
    int limit = 10,
    int offset = 0,
    bool terbaruDulu = true,
    String? kategoriId,
    String? kataKunci,
  }) async {
    final db = await _db;
    final arah = terbaruDulu ? 'DESC' : 'ASC';
    final kondisi = <String>[];
    final args = <Object?>[];

    if (kataKunci != null && kataKunci.trim().isNotEmpty) {
      final pola = '%${kataKunci.trim()}%';
      kondisi.add('(d.judul LIKE ? OR d.keterangan LIKE ?)');
      args.addAll([pola, pola]);
    }
    if (kategoriId != null && kategoriId.isNotEmpty) {
      kondisi.add('d.kategori_id = ?');
      args.add(kategoriId);
    }

    final whereClause =
        kondisi.isEmpty ? '' : 'WHERE ${kondisi.join(' AND ')}';
    args.addAll([limit, offset]);

    final baris = await db.rawQuery(
      '$_selectJoin $whereClause ORDER BY d.waktu_ambil $arah LIMIT ? OFFSET ?',
      args,
    );
    return baris.map(FotoDokumentasi.fromMap).toList();
  }

  Future<List<Kategori>> getAllKategori() async {
    final db = await _db;
    final baris = await db.query(
      DatabaseHelper.tabelKategori,
      orderBy: 'nama ASC',
    );
    return baris.map(Kategori.fromMap).toList();
  }

  Future<void> insertKategori(Kategori kategori) async {
    final db = await _db;
    await db.insert(
      DatabaseHelper.tabelKategori,
      kategori.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<StatistikItem>> statistikPerKategori() async {
    final db = await _db;
    final baris = await db.rawQuery('''
      SELECT COALESCE(k.nama, 'Tanpa Kategori') AS label, COUNT(*) AS jumlah
      FROM ${DatabaseHelper.tabelDokumentasi} d
      LEFT JOIN ${DatabaseHelper.tabelKategori} k
        ON d.kategori_id = k.id
      GROUP BY d.kategori_id
      ORDER BY jumlah DESC
    ''');
    return baris.map(StatistikItem.fromMap).toList();
  }

  Future<List<StatistikItem>> statistikPerBulan() async {
    final db = await _db;
    final baris = await db.rawQuery('''
      SELECT substr(waktu_ambil, 1, 7) AS label, COUNT(*) AS jumlah
      FROM ${DatabaseHelper.tabelDokumentasi}
      GROUP BY substr(waktu_ambil, 1, 7)
      ORDER BY label DESC
    ''');
    return baris.map(StatistikItem.fromMap).toList();
  }

  Future<void> insertBatch(List<FotoDokumentasi> daftar) async {
    final db = await _db;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final foto in daftar) {
        batch.insert(
          DatabaseHelper.tabelDokumentasi,
          foto.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }
}
