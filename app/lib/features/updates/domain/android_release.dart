class UpdateFailure implements Exception {
  const UpdateFailure(this.code);
  final String code;
}

class InstalledAndroidApp {
  const InstalledAndroidApp(
    this.version,
    this.build,
    this.sdk,
    this.cacheDirectory,
  );
  final String version;
  final int build;
  final int sdk;
  final String cacheDirectory;
}

class AndroidRelease {
  const AndroidRelease({
    required this.version,
    required this.build,
    required this.bytes,
    required this.sha256,
    required this.minimumSdk,
    this.notes = '',
  });
  final String version;
  final int build;
  final int bytes;
  final String sha256;
  final int minimumSdk;
  final String notes;
  String get fileName => 'planivro-$build.apk';

  factory AndroidRelease.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    final build = json['versionCode'];
    final bytes = json['sizeBytes'];
    final digest = json['sha256'];
    final sdk = json['minimumSdk'];
    final notes = json['notes'] ?? '';
    if (json['format'] != 1 ||
        json['packageName'] != 'com.eventailer.planivro' ||
        version is! String ||
        !RegExp(r'^\d+\.\d+\.\d+(?:[-+][A-Za-z0-9.-]+)?$').hasMatch(version) ||
        build is! int ||
        build < 1 ||
        build > 2100000000 ||
        bytes is! int ||
        bytes < 1 ||
        bytes > 300 * 1024 * 1024 ||
        digest is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(digest) ||
        sdk is! int ||
        sdk < 21 ||
        sdk > 100 ||
        notes is! String ||
        notes.length > 2000 ||
        json['file'] != 'planivro-$build.apk') {
      throw const UpdateFailure('invalid_manifest');
    }
    return AndroidRelease(
      version: version,
      build: build,
      bytes: bytes,
      sha256: digest,
      minimumSdk: sdk,
      notes: notes,
    );
  }
}

abstract interface class AndroidUpdateGateway {
  Future<AndroidRelease?> latest();
  Future<String> download(
    AndroidRelease release,
    String directory,
    void Function(double) onProgress,
  );
  void cancelDownload();
  void close();
}

abstract interface class AndroidUpdatePlatform {
  Future<InstalledAndroidApp> installed();
  Future<bool> install(String path, AndroidRelease release);
}
