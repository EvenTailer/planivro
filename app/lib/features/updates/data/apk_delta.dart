import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

// PLD1, then records: opcode (1 byte), length (LE u32), and either literal
// bytes (opcode 0) or an offset into the original APK (opcode 1, LE u32).
const apkDeltaMagic = 0x31444c50;
const apkDeltaMaxRecords = 100000;
const _chunkSize = 64 * 1024;

Future<String> sha256File(File file) async =>
    (await sha256.bind(file.openRead()).first).toString();

void applyApkDelta(File base, File patch, File output, int targetLength) {
  final input = patch.openSync();
  try {
    final source = base.openSync();
    try {
      final destination = output.openSync(mode: FileMode.write);
      try {
        _reconstruct(input, source, destination, targetLength);
      } finally {
        destination.closeSync();
      }
    } finally {
      source.closeSync();
    }
  } finally {
    input.closeSync();
  }
}

void _reconstruct(
  RandomAccessFile patch,
  RandomAccessFile base,
  RandomAccessFile output,
  int targetLength,
) {
  if (_readUint32(patch) != apkDeltaMagic) {
    throw const FormatException('Invalid APK patch header');
  }
  final baseLength = base.lengthSync();
  final patchLength = patch.lengthSync();
  var written = 0;
  var records = 0;
  while (patch.positionSync() < patchLength) {
    final opcode = patch.readByteSync();
    final length = _readUint32(patch);
    if (++records > apkDeltaMaxRecords ||
        length < 1 ||
        length > targetLength - written) {
      throw const FormatException('Invalid APK patch record length');
    }
    switch (opcode) {
      case 0:
        _copyBytes(patch, output, length);
      case 1:
        final offset = _readUint32(patch);
        if (offset + length > baseLength) {
          throw const FormatException('APK patch reads outside the base');
        }
        base.setPositionSync(offset);
        _copyBytes(base, output, length);
      default:
        throw const FormatException('Unknown APK patch record');
    }
    written += length;
  }
  if (written != targetLength) {
    throw const FormatException('Reconstructed APK has the wrong length');
  }
}

int _readUint32(RandomAccessFile input) {
  final bytes = input.readSync(4);
  if (bytes.length != 4) throw const FormatException('Truncated APK patch');
  return ByteData.sublistView(bytes).getUint32(0, Endian.little);
}

void _copyBytes(RandomAccessFile input, RandomAccessFile output, int length) {
  var remaining = length;
  while (remaining > 0) {
    final count = remaining < _chunkSize ? remaining : _chunkSize;
    final bytes = input.readSync(count);
    if (bytes.length != count) {
      throw const FormatException('Truncated APK patch');
    }
    output.writeFromSync(bytes);
    remaining -= count;
  }
}
