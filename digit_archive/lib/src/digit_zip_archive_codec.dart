import 'dart:convert';
import 'dart:typed_data';

import 'package:alhambra_layout_core/layout_core.dart';
import 'package:archive/archive.dart';

import 'layout_archive_source.dart';

/// ZIP entry containing the M20 portable package JSON index.
const layoutPackageIndexEntry = 'layout/package.json';

/// Resource limits applied by the in-memory ZIP adapter.
final class LayoutArchiveLimits {
  const LayoutArchiveLimits({
    this.maxArchiveBytes = 64 * 1024 * 1024,
    this.maxIndexBytes = 4 * 1024 * 1024,
    this.maxAssetBytes = 32 * 1024 * 1024,
    this.maxTotalExpandedBytes = 128 * 1024 * 1024,
    this.maxAssetCount = 512,
    this.maxEntryCount = 513,
    this.maxCompressionRatio = 200,
  });

  final int maxArchiveBytes;
  final int maxIndexBytes;
  final int maxAssetBytes;
  final int maxTotalExpandedBytes;
  final int maxAssetCount;
  final int maxEntryCount;
  final double maxCompressionRatio;

  void validate() {
    if (maxArchiveBytes <= 0 ||
        maxIndexBytes <= 0 ||
        maxAssetBytes <= 0 ||
        maxTotalExpandedBytes <= 0 ||
        maxAssetCount <= 0 ||
        maxEntryCount <= 0 ||
        !maxCompressionRatio.isFinite ||
        maxCompressionRatio < 1) {
      throw ArgumentError('All archive limits must be positive.');
    }
  }
}

/// A preview produced by decoding and validating an archive.
///
/// This is an in-memory staging result only. It does not write files, persist
/// documents, reserve IDs or activate the imported layout.
final class LayoutArchiveImportPreview {
  const LayoutArchiveImportPreview({
    required this.package,
    required this.archiveByteLength,
    required this.expandedByteLength,
    required this.assetCount,
  });

  final LayoutPortablePackage package;
  final int archiveByteLength;
  final int expandedByteLength;
  final int assetCount;
}

/// ZIP serialization for the M20 portable layout package.
///
/// The ZIP contains one JSON index and one binary entry per stable asset ID.
/// Asset IDs are UTF-8/base64url encoded before being used in entry names, so
/// IDs can never introduce path separators or traversal segments.
final class LayoutZipArchiveCodec {
  LayoutZipArchiveCodec({this.limits = const LayoutArchiveLimits()}) {
    limits.validate();
  }

  final LayoutArchiveLimits limits;

  /// Validates ZIP structure and declared resource use without inflating entries.
  ///
  /// The source is caller-owned and remains open after this method returns.
  /// Implementations can expose a file or another seekable object without
  /// copying the complete compressed archive into memory.
  void preflightSource(LayoutArchiveRandomAccessSource source) {
    if (source.length > limits.maxArchiveBytes) {
      throw const FormatException(
        'Archive exceeds the configured compressed size limit.',
      );
    }
    _preflightZipDirectory(source, limits);
  }

  /// Encodes a portable package as a ZIP byte array.
  ///
  /// The caller supplies SHA-256 so export applies the same integrity contract
  /// as import without introducing a crypto dependency into either core model.
  Uint8List encode(
    LayoutPortablePackage package, {
    required LayoutSha256Digest sha256,
  }) {
    package.validateIntegrity(sha256: sha256);
    final assets = package.assetBytes;
    if (assets.length > limits.maxAssetCount) {
      throw ArgumentError('Package exceeds the configured asset count limit.');
    }

    final indexBytes = utf8.encode(package.encodeIndex());
    if (indexBytes.length > limits.maxIndexBytes) {
      throw ArgumentError('Package index exceeds the configured size limit.');
    }

    final archive = Archive()
      ..addFile(ArchiveFile(layoutPackageIndexEntry, indexBytes.length, indexBytes));

    var expandedBytes = indexBytes.length;
    for (final entry in assets.entries) {
      final bytes = entry.value;
      if (bytes.length > limits.maxAssetBytes) {
        throw ArgumentError('Asset ${entry.key} exceeds the configured size limit.');
      }
      expandedBytes += bytes.length;
      if (expandedBytes > limits.maxTotalExpandedBytes) {
        throw ArgumentError('Package exceeds the configured expanded size limit.');
      }
      archive.addFile(ArchiveFile(_assetEntryName(entry.key), bytes.length, bytes));
    }

    final encoded = ZipEncoder().encodeBytes(
      archive,
      modified: DateTime.utc(1980, 1, 1),
    );
    if (encoded.length > limits.maxArchiveBytes) {
      throw ArgumentError('Encoded archive exceeds the configured size limit.');
    }
    return encoded;
  }

  /// Decodes a ZIP into a validated import preview.
  ///
  /// No archive entry is extracted to a filesystem path. Only the exact
  /// package index and asset entry names are accepted. ZIP CRC verification,
  /// package structure, byte lengths and declared SHA-256 values are checked.
  LayoutArchiveImportPreview decode(
    List<int> archiveBytes, {
    required LayoutSha256Digest sha256,
  }) {
    if (archiveBytes.length > limits.maxArchiveBytes) {
      throw FormatException('Archive exceeds the configured compressed size limit.');
    }

    preflightSource(LayoutMemoryArchiveSource(archiveBytes));

    final archive = ZipDecoder().decodeBytes(
      archiveBytes,
      verify: true,
      throwOnError: true,
    );
    if (archive.length > limits.maxEntryCount) {
      throw FormatException('Archive contains too many entries.');
    }

    final files = <String, ArchiveFile>{};
    for (final file in archive) {
      if (!file.isFile) {
        throw const FormatException('Directory and non-file ZIP entries are not allowed.');
      }
      if (files.containsKey(file.name)) {
        throw FormatException('Duplicate ZIP entry: ${file.name}');
      }
      files[file.name] = file;
    }

    final indexFile = files.remove(layoutPackageIndexEntry);
    if (indexFile == null) {
      throw const FormatException('ZIP is missing the layout package index.');
    }
    if (indexFile.size > limits.maxIndexBytes) {
      throw const FormatException('Package index exceeds the configured size limit.');
    }
    var expandedBytes = indexFile.size;
    if (expandedBytes > limits.maxTotalExpandedBytes) {
      throw const FormatException('Archive exceeds the configured expanded size limit.');
    }
    final indexBytes = _fileBytes(indexFile);
    if (indexBytes.length != indexFile.size) {
      throw const FormatException('Package index ZIP entry size mismatch.');
    }
    final indexSource = utf8.decode(indexBytes, allowMalformed: false);
    final decodedIndex = jsonDecode(indexSource);
    if (decodedIndex is! Map) {
      throw const FormatException('Package index must be a JSON object.');
    }
    final rawManifest = decodedIndex['assetManifest'];
    if (rawManifest is! Map) {
      throw const FormatException('Package index is missing its asset manifest.');
    }
    final manifest = LayoutAssetManifest.fromJson(
      Map<String, Object?>.from(rawManifest),
    );
    if (manifest.assets.length > limits.maxAssetCount) {
      throw const FormatException('Package exceeds the configured asset count limit.');
    }

    final assetBytes = <String, List<int>>{};
    for (final asset in manifest.assets) {
      final name = _assetEntryName(asset.id);
      final file = files.remove(name);
      if (file == null) {
        throw FormatException('ZIP is missing binary asset entry for ${asset.id}.');
      }
      if (file.size > limits.maxAssetBytes) {
        throw FormatException('Asset ${asset.id} exceeds the configured size limit.');
      }
      expandedBytes += file.size;
      if (expandedBytes > limits.maxTotalExpandedBytes) {
        throw const FormatException('Archive exceeds the configured expanded size limit.');
      }
      final bytes = _fileBytes(file);
      if (bytes.length != file.size) {
        throw FormatException('ZIP entry size mismatch for asset ${asset.id}.');
      }
      // ArchiveFile.size is the declared expanded size. The content length
      // was checked above; count the entry once rather than adding the same
      // bytes again after materializing the in-memory content.
      assetBytes[asset.id] = bytes;
    }

    if (files.isNotEmpty) {
      throw FormatException('Archive contains unexpected entries: ${files.keys.join(', ')}');
    }

    final package = LayoutPortablePackage.fromIndexJson(
      indexSource,
      assetBytes: assetBytes,
    );
    package.validateIntegrity(sha256: sha256);

    return LayoutArchiveImportPreview(
      package: package,
      archiveByteLength: archiveBytes.length,
      expandedByteLength: expandedBytes,
      assetCount: assetBytes.length,
    );
  }
}


void _preflightZipDirectory(
  LayoutArchiveRandomAccessSource source,
  LayoutArchiveLimits limits,
) {
  const eocdSignature = 0x06054b50;
  const centralSignature = 0x02014b50;
  const localSignature = 0x04034b50;
  const eocdLength = 22;
  const maxCommentLength = 0xffff;

  final archiveLength = source.length;

  int u16(int offset) {
    if (offset < 0 || offset > archiveLength - 2) {
      throw const FormatException('Truncated ZIP structure.');
    }
    final value = source.readRange(offset, 2);
    return value[0] | (value[1] << 8);
  }

  int u32(int offset) {
    if (offset < 0 || offset > archiveLength - 4) {
      throw const FormatException('Truncated ZIP structure.');
    }
    final value = source.readRange(offset, 4);
    return value[0] |
        (value[1] << 8) |
        (value[2] << 16) |
        (value[3] << 24);
  }

  // EOCD is always within the final 65,557 bytes. Read this bounded tail once.
  final minimum = archiveLength - eocdLength - maxCommentLength;
  final tailStart = minimum < 0 ? 0 : minimum;
  final tail = source.readRange(tailStart, archiveLength - tailStart);
  int tailU16(int offset) => tail[offset] | (tail[offset + 1] << 8);
  int tailU32(int offset) =>
      tail[offset] |
      (tail[offset + 1] << 8) |
      (tail[offset + 2] << 16) |
      (tail[offset + 3] << 24);

  var eocd = -1;
  for (var offset = tail.length - eocdLength; offset >= 0; offset--) {
    if (tailU32(offset) == eocdSignature &&
        offset + eocdLength + tailU16(offset + 20) == tail.length) {
      eocd = tailStart + offset;
      break;
    }
  }
  if (eocd < 0) {
    throw const FormatException(
      'ZIP end-of-central-directory record is missing.',
    );
  }

  final disk = u16(eocd + 4);
  final cdDisk = u16(eocd + 6);
  final diskCount = u16(eocd + 8);
  final count = u16(eocd + 10);
  final cdSize = u32(eocd + 12);
  final cdOffset = u32(eocd + 16);
  if (disk != 0 ||
      cdDisk != 0 ||
      diskCount != count ||
      count == 0xffff ||
      cdSize == 0xffffffff ||
      cdOffset == 0xffffffff) {
    throw const FormatException(
      'Multi-disk and ZIP64 archives are not supported.',
    );
  }
  if (count > limits.maxEntryCount) {
    throw const FormatException('Archive contains too many entries.');
  }
  if (cdOffset > eocd || cdSize != eocd - cdOffset) {
    throw const FormatException('ZIP central directory bounds are invalid.');
  }

  final ranges = <({int start, int end})>[];
  final names = <String>{};
  var cursor = cdOffset;
  var expandedTotal = 0;

  for (var index = 0; index < count; index++) {
    if (cursor > eocd - 46 || u32(cursor) != centralSignature) {
      throw const FormatException('Malformed ZIP central directory entry.');
    }
    final flags = u16(cursor + 8);
    final method = u16(cursor + 10);
    final compressed = u32(cursor + 20);
    final expanded = u32(cursor + 24);
    final nameLength = u16(cursor + 28);
    final extraLength = u16(cursor + 30);
    final commentLength = u16(cursor + 32);
    final startDisk = u16(cursor + 34);
    final localOffset = u32(cursor + 42);
    final recordLength = 46 + nameLength + extraLength + commentLength;
    if (recordLength > eocd - cursor ||
        startDisk != 0 ||
        compressed == 0xffffffff ||
        expanded == 0xffffffff ||
        localOffset == 0xffffffff) {
      throw const FormatException(
        'Unsupported or truncated ZIP directory entry.',
      );
    }
    if ((flags & 0x0001) != 0 || (flags & 0x0040) != 0) {
      throw const FormatException('Encrypted ZIP entries are not supported.');
    }
    if (method != 0 && method != 8) {
      throw const FormatException('Unsupported ZIP compression method.');
    }

    final nameBytes = source.readRange(cursor + 46, nameLength);
    final name = utf8.decode(nameBytes, allowMalformed: false);
    if (!names.add(name)) {
      throw FormatException('Duplicate ZIP entry: $name');
    }
    if (name == layoutPackageIndexEntry) {
      if (expanded > limits.maxIndexBytes) {
        throw const FormatException(
          'Package index exceeds the configured size limit.',
        );
      }
    } else if (expanded > limits.maxAssetBytes) {
      throw FormatException(
        'ZIP entry exceeds the configured asset size limit: $name',
      );
    }
    expandedTotal += expanded;
    if (expandedTotal > limits.maxTotalExpandedBytes) {
      throw const FormatException(
        'Archive exceeds the configured expanded size limit.',
      );
    }
    if (expanded > 0 &&
        (compressed == 0 ||
            expanded / compressed > limits.maxCompressionRatio)) {
      throw FormatException(
        'ZIP entry exceeds the configured compression ratio: $name',
      );
    }

    if (localOffset > cdOffset - 30 ||
        u32(localOffset) != localSignature) {
      throw const FormatException('ZIP local file header is invalid.');
    }
    final localFlags = u16(localOffset + 6);
    final localMethod = u16(localOffset + 8);
    final localNameLength = u16(localOffset + 26);
    final localExtraLength = u16(localOffset + 28);
    final dataOffset = localOffset + 30 + localNameLength + localExtraLength;
    if (dataOffset > cdOffset || compressed > cdOffset - dataOffset) {
      throw const FormatException('ZIP local entry data exceeds archive bounds.');
    }
    final dataEnd = dataOffset + compressed;
    if (localFlags != flags ||
        localMethod != method ||
        localNameLength != nameLength ||
        !_zipBytesEqual(source, localOffset + 30, nameBytes)) {
      throw const FormatException(
        'ZIP local and central headers do not match.',
      );
    }
    ranges.add((start: localOffset, end: dataEnd));
    cursor += recordLength;
  }

  if (cursor != cdOffset + cdSize) {
    throw const FormatException(
      'ZIP central directory size does not match its entries.',
    );
  }
  ranges.sort((a, b) => a.start.compareTo(b.start));
  for (var index = 1; index < ranges.length; index++) {
    if (ranges[index].start < ranges[index - 1].end) {
      throw const FormatException(
        'ZIP entries have overlapping local data ranges.',
      );
    }
  }
}

bool _zipBytesEqual(
  LayoutArchiveRandomAccessSource source,
  int offset,
  List<int> expected,
) {
  if (offset < 0 || offset > source.length - expected.length) {
    return false;
  }
  final actual = source.readRange(offset, expected.length);
  for (var index = 0; index < expected.length; index++) {
    if (actual[index] != expected[index]) return false;
  }
  return true;
}

String _assetEntryName(String assetId) {
  final encoded = base64Url.encode(utf8.encode(assetId)).replaceAll('=', '');
  return 'layout/assets/$encoded.bin';
}

List<int> _fileBytes(ArchiveFile file) {
  final content = file.content;
  if (content is! List<int>) {
    throw FormatException('ZIP entry ${file.name} has an unsupported content representation.');
  }
  return List<int>.unmodifiable(content);
}
