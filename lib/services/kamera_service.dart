import 'package:image_picker/image_picker.dart';

/// Service akses kamera dan galeri perangkat.
///
/// Mendukung kompresi foto melalui [maxWidth] dan [imageQuality]
/// agar ukuran berkas lebih efisien sebelum disalin ke penyimpanan permanen.
class KameraService {
  final ImagePicker _picker = ImagePicker();

  static const double _lebarMaksimum = 1280;
  static const int _kualitasGambar = 70;

  /// Mengambil foto baru dari kamera perangkat.
  Future<String?> ambilDariKamera({bool kompres = true}) async {
    final XFile? hasil = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: kompres ? _lebarMaksimum : null,
      imageQuality: kompres ? _kualitasGambar : null,
    );
    return hasil?.path;
  }

  /// Memilih foto yang sudah ada dari galeri perangkat.
  Future<String?> pilihDariGaleri({bool kompres = true}) async {
    final XFile? hasil = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: kompres ? _lebarMaksimum : null,
      imageQuality: kompres ? _kualitasGambar : null,
    );
    return hasil?.path;
  }
}
