import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:planivro/features/updates/data/apk_delta.dart';

Future<void> main(List<String> args) async {
  if (args.length != 3) {
    throw ArgumentError('Expected base APK, target APK and patch path');
  }
  final base = File(args[0]);
  final target = File(args[1]);
  final patch = File(args[2]);
  final targetLength = await target.length();
  final verified = await patch.parent.createTemp('verify-delta-');
  try {
    _createPatch(await base.readAsBytes(), await target.readAsBytes(), patch);
    final patchLength = await patch.length();
    if (patchLength >= targetLength) {
      await patch.delete();
      stdout.writeln('Full APK is smaller than the patch.');
      return;
    }
    final rebuilt = File('${verified.path}/rebuilt.apk');
    applyApkDelta(base, patch, rebuilt, targetLength);
    if (await sha256File(rebuilt) != await sha256File(target)) {
      throw StateError('Reconstructed APK does not match the signed target');
    }
  } finally {
    await verified.delete(recursive: true);
  }
}

void _createPatch(Uint8List base, Uint8List target, File patch) {
  final baseEntries = {for (final entry in _entries(base)) entry.name: entry};
  final targetEntries = _entries(target)
    ..sort((a, b) => a.offset.compareTo(b.offset));
  final output = patch.openSync(mode: FileMode.write);
  try {
    var records = 0;
    void writeRecord(int opcode, int length) {
      if (++records > apkDeltaMaxRecords) {
        throw const FormatException('Too many APK patch records');
      }
      output.writeByteSync(opcode);
      _writeUint32(output, length);
    }

    void writeLiteral(int start, int end) {
      if (start == end) return;
      writeRecord(0, end - start);
      output.writeFromSync(target, start, end);
    }

    _writeUint32(output, apkDeltaMagic);
    var cursor = 0;
    for (final entry in targetEntries) {
      final original = baseEntries[entry.name];
      if (original == null ||
          entry.offset < cursor ||
          original.length != entry.length ||
          original.crc != entry.crc ||
          !_sameBytes(base, original.offset, target, entry)) {
        continue;
      }
      writeLiteral(cursor, entry.offset);
      writeRecord(1, entry.length);
      _writeUint32(output, original.offset);
      cursor = entry.offset + entry.length;
    }
    writeLiteral(cursor, target.length);
  } finally {
    output.closeSync();
  }
}

typedef _Entry = ({String name, int offset, int length, int crc});

// Compare compressed entry contents and keep every other byte literally,
// including ZIP headers and the original Android signing block.
List<_Entry> _entries(Uint8List zip) {
  final data = ByteData.sublistView(zip);
  int u16(int offset) => data.getUint16(offset, Endian.little);
  int u32(int offset) => data.getUint32(offset, Endian.little);
  Never invalid() => throw const FormatException('Unsupported APK ZIP layout');

  var end = zip.length - 22;
  final earliest = end - 65535;
  while (end >= 0 && end >= earliest) {
    if (u32(end) == 0x06054b50 && end + 22 + u16(end + 20) == zip.length) {
      break;
    }
    end--;
  }
  if (end < 0 || end < earliest || u16(end + 4) != 0 || u16(end + 6) != 0) {
    invalid();
  }
  final count = u16(end + 10);
  final centralStart = u32(end + 16);
  if (count == 0xffff ||
      u16(end + 8) != count ||
      centralStart + u32(end + 12) != end) {
    invalid();
  }
  var cursor = centralStart;
  final entries = <_Entry>[];
  for (var i = 0; i < count; i++) {
    if (cursor + 46 > end || u32(cursor) != 0x02014b50) invalid();
    final local = u32(cursor + 42);
    final length = u32(cursor + 20);
    final nameEnd = cursor + 46 + u16(cursor + 28);
    final next = nameEnd + u16(cursor + 30) + u16(cursor + 32);
    if (next > end || local + 30 > centralStart || u32(local) != 0x04034b50) {
      invalid();
    }
    final offset = local + 30 + u16(local + 26) + u16(local + 28);
    if (offset + length > centralStart) invalid();
    if (length > 0) {
      entries.add((
        name: utf8.decode(Uint8List.sublistView(zip, cursor + 46, nameEnd)),
        offset: offset,
        length: length,
        crc: u32(cursor + 16),
      ));
    }
    cursor = next;
  }
  if (cursor != end) invalid();
  return entries;
}

bool _sameBytes(Uint8List base, int offset, Uint8List target, _Entry entry) {
  for (var i = 0; i < entry.length; i++) {
    if (base[offset + i] != target[entry.offset + i]) return false;
  }
  return true;
}

void _writeUint32(RandomAccessFile file, int value) {
  final bytes = ByteData(4)..setUint32(0, value, Endian.little);
  file.writeFromSync(bytes.buffer.asUint8List());
}
