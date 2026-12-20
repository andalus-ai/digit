import 'dart:typed_data';

/// Bounded random-access view of a ZIP archive.
///
/// Implementations must return exactly [length] bytes or throw when the range
/// is outside the source. Reads must not expose a mutable view of backing
/// storage. The source remains owned by its creator; consumers must not close
/// or retain it beyond the operation unless a host contract says otherwise.
///
/// This synchronous contract is intended for seekable local files, memory
/// buffers and host adapters. It is not itself a streaming decompressor.
abstract interface class DigitArchiveRandomAccessSource {
  /// Total compressed archive length.
  int get length;

  /// Reads [length] bytes beginning at [offset].
  Uint8List readRange(int offset, int length);
}

/// In-memory source used by the compatibility decoder and unit tests.
final class DigitMemoryArchiveSource
    implements LayoutArchiveRandomAccessSource {
  LayoutMemoryArchiveSource(List<int> bytes)
      : _bytes = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);

  final Uint8List _bytes;

  @override
  int get length => _bytes.length;

  @override
  Uint8List readRange(int offset, int length) {
    if (offset < 0 || length < 0 || offset > _bytes.length - length) {
      throw RangeError('Archive range is outside the source.');
    }
    return Uint8List.fromList(
      Uint8List.sublistView(_bytes, offset, offset + length),
    );
  }
}
