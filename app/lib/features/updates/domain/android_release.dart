class UpdateFailure implements Exception {
  const UpdateFailure(this.code);
  final String code;
}

class InstalledAndroidApp {
  const InstalledAndroidApp(
    this.version,
    this.build,
    this.sdk,
    this.cacheDirectory, {
    this.sourceApk,
  });
  final String version;
  final int build;
  final int sdk;
  final String cacheDirectory;
  final String? sourceApk;
}

final _sha256Pattern = RegExp(r'^[a-f0-9]{64}$');

class AndroidDelta {
  const AndroidDelta._(
    this.fromBuild,
    this.baseSha256,
    this.bytes,
    this.sha256,
  );

  final int fromBuild;
  final String baseSha256;
  final int bytes;
  final String sha256;

  String fileName(int build) => 'planivro-$fromBuild-to-$build.delta';

  static AndroidDelta? fromJson(
    Object? json,
    int targetBuild,
    int targetBytes,
  ) {
    if (json is! Map<String, dynamic>) return null;
    final from = json['fromVersionCode'];
    final base = json['baseSha256'];
    final bytes = json['sizeBytes'];
    final hash = json['sha256'];
    if (from is! int ||
        from < 1 ||
        from >= targetBuild ||
        base is! String ||
        !_sha256Pattern.hasMatch(base) ||
        bytes is! int ||
        bytes < 10 ||
        bytes >= targetBytes ||
        hash is! String ||
        !_sha256Pattern.hasMatch(hash) ||
        json['file'] != 'planivro-$from-to-$targetBuild.delta') {
      return null;
    }
    return AndroidDelta._(from, base, bytes, hash);
  }
}

class AndroidRelease {
  const AndroidRelease({
    required this.version,
    required this.build,
    required this.bytes,
    required this.sha256,
    required this.minimumSdk,
    this.notes = '',
    this.delta,
  });
  final String version;
  final int build;
  final int bytes;
  final String sha256;
  final int minimumSdk;
  final String notes;
  final AndroidDelta? delta;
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
        !_sha256Pattern.hasMatch(digest) ||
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
      delta: AndroidDelta.fromJson(json['delta'], build, bytes),
    );
  }
}

abstract interface class AndroidUpdateGateway {
  Future<AndroidRelease?> latest();
  Future<String> download(
    AndroidRelease release,
    InstalledAndroidApp installed,
    void Function(double) onProgress,
  );
  void cancelDownload();
  void close();
}

abstract interface class AndroidUpdatePlatform {
  Future<InstalledAndroidApp> installed();
  Future<bool> install(String path, AndroidRelease release);
}
