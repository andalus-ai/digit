import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'layout_archive_source.dart';

/// A seekable [InputStream] view over a caller-owned archive source.
///
/// The adapter never copies the complete archive. Reads copy only the exact
/// requested range from [source]. Subsets share the same source and maintain
/// independent cursors. Closing this stream does not close the source.
///
/// [toUint8List] necessarily materializes the remaining window; it is provided
/// for the archive package contract but should not be used for the full archive.
final class LayoutArchiveInputStream extends InputStream {
  LayoutArchiveInputStream(
    this.source, {
    int offset = 0,
    int? length,
    ByteOrder byteOrder = ByteOrder.littleEndian,
  })  : _start = offset,
        _windowLength = length ?? (source.length - offset),
        super(byteOrder: byteOrder) {
    if (offset < 0 || offset > source.length) {
      throw RangeError.range(offset, 0, source.length, 'offset');
    }
    if (_windowLength < 0 || _windowLength > source.length - offset) {
      throw RangeError.range(
        _windowLength,
        0,
        source.length - offset,
        'length',
      );
    }
  }

  /// The host-owned random-access source. This adapter never closes it.
  final LayoutArchiveRandomAccessSource source;
  final int _start;
  final int _windowLength;
  int _position = 0;

  @override
  int get position => _position;

  @override
  set position(int value) => setPosition(value);

  @override
  int get length => _windowLength - _position;

  @override
  int get totalLength => _windowLength;

  @override
  bool get isEOS => _position >= _windowLength;

  @override
  bool open() => true;

  @override
  Future<void> close() async {}

  @override
  void closeSync() {}

  @override
  void reset() => _position = 0;

  @override
  void setPosition(int value) {
    if (value < 0 || value > _windowLength) {
      throw RangeError.range(value, 0, _windowLength, 'position');
    }
    _position = value;
  }

  @override
  void rewind([int count = 1]) {
    if (count < 0) {
      skip(-count);
      return;
    }
    _position = count >= _position ? 0 : _position - count;
  }

  @override
  void skip(int count) {
    final next = _position + count;
    _position = next < 0
        ? 0
        : next > _windowLength
            ? _windowLength
            : next;
  }

  @override
  int readByte() {
    if (isEOS) {
      throw RangeError('Cannot read beyond the archive source window.');
    }
    final value = source.readRange(_start + _position, 1)[0];
    _position++;
    return value;
  }

  @override
  int readInto(Uint8List target, int at, int count) {
    if (count < 0) throw RangeError.value(count, 'count');
    RangeError.checkValidRange(at, at + count, target.length);
    if (count == 0 || isEOS) return 0;
    final available = _windowLength - _position;
    final readCount = count < available ? count : available;
    final bytes = source.readRange(_start + _position, readCount);
    target.setRange(at, at + readCount, bytes);
    _position += readCount;
    return readCount;
  }

  @override
  Uint8List? viewBytes(int count) => null;

  @override
  InputStream subset({int? position, int? length, int? bufferSize}) {
    final start = position ?? _position;
    if (start < 0 || start > _windowLength) {
      throw RangeError.range(start, 0, _windowLength, 'position');
    }
    final count = length ?? (_windowLength - start);
    if (count < 0 || count > _windowLength - start) {
      throw RangeError.range(count, 0, _windowLength - start, 'length');
    }
    return LayoutArchiveInputStream(
      source,
      offset: _start + start,
      length: count,
      byteOrder: byteOrder,
    );
  }

  @override
  Uint8List toUint8List() =>
      source.readRange(_start + _position, _windowLength - _position);
}