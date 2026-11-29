import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// Helper untuk memeriksa masa berlaku token Agora (`007...`)
/// serta membuat token dinamis (`006...`) menggunakan App Certificate
/// agar fitur Video Call tidak pernah terkendala token kedaluwarsa 24 jam.
class AgoraTokenHelper {
  /// Memeriksa apakah token Agora format `007...` sudah kedaluwarsa.
  static bool isToken007Expired(String token, {String? appId}) {
    final clean = token.trim();
    if (clean.isEmpty) return true;
    if (!clean.startsWith('007')) return false;

    try {
      final raw = base64Decode(clean.substring(3));
      final decompressed = Uint8List.fromList(zlib.decode(raw));

      int pos = -1;
      if (appId != null && appId.trim().length == 32) {
        final appIdBytes = utf8.encode(appId.trim());
        pos = _indexOfBytes(decompressed, appIdBytes);
        if (pos != -1) {
          pos += 32;
        }
      }

      if (pos == -1 || pos + 8 > decompressed.length) {
        return false;
      }

      final bd = ByteData.sublistView(decompressed, pos, pos + 8);
      final issueTs = bd.getUint32(0, Endian.little);
      final expireDuration = bd.getUint32(4, Endian.little);
      final expireAtEpochSec = issueTs + expireDuration;
      final nowEpochSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;

      return nowEpochSec >= expireAtEpochSec;
    } catch (_) {
      return false;
    }
  }

  /// Mengekstrak nama channel yang tertanam di dalam token `007...` (jika ada).
  static String? extractChannelFromToken007(String token, {String? appId}) {
    final clean = token.trim();
    if (!clean.startsWith('007')) return null;
    try {
      final raw = base64Decode(clean.substring(3));
      final decompressed = Uint8List.fromList(zlib.decode(raw));
      if (appId != null && appId.trim().length == 32) {
        final appIdBytes = utf8.encode(appId.trim());
        final idx = _indexOfBytes(decompressed, appIdBytes);
        if (idx != -1) {
          // Cari string ASCII printable di bagian akhir payload service RTC
          for (int i = idx + 40; i < decompressed.length - 2; i++) {
            final len = decompressed[i] | (decompressed[i + 1] << 8);
            if (len >= 2 && len <= 64 && i + 2 + len <= decompressed.length) {
              final slice = decompressed.sublist(i + 2, i + 2 + len);
              if (slice.every((b) =>
                  (b >= 48 && b <= 57) ||
                  (b >= 65 && b <= 90) ||
                  (b >= 97 && b <= 122) ||
                  b == 32 ||
                  b == 95 ||
                  b == 45)) {
                return utf8.decode(slice);
              }
            }
          }
        }
      }
    } catch (_) {}
    return null;
  }

  static int _indexOfBytes(Uint8List haystack, List<int> needle) {
    if (needle.isEmpty || haystack.length < needle.length) return -1;
    for (int i = 0; i <= haystack.length - needle.length; i++) {
      bool match = true;
      for (int j = 0; j < needle.length; j++) {
        if (haystack[i + j] != needle[j]) {
          match = false;
          break;
        }
      }
      if (match) return i;
    }
    return -1;
  }

  /// Membuat Agora RTC Token versi `006` secara dinamis dari `appId` dan `appCertificate`.
  static String generateRtcToken006({
    required String appId,
    required String appCertificate,
    required String channelName,
    int uid = 0,
    int expireSeconds = 86400,
  }) {
    final cleanAppId = appId.trim();
    final cleanCert = appCertificate.trim();
    final uidStr = uid == 0 ? '' : uid.toString();

    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final expireTs = nowSec + expireSeconds;
    final salt = Random.secure().nextInt(99999999) + 1;
    final ts = nowSec + 24 * 3600;

    // Privilege keys: 1=kJoinChannel, 2=kPublishAudioStream, 3=kPublishVideoStream, 4=kPublishDataStream
    final privileges = <int, int>{
      1: expireTs,
      2: expireTs,
      3: expireTs,
      4: expireTs,
    };

    final msgBytes = BytesBuilder()
      ..add(_packUint32(salt))
      ..add(_packUint32(ts))
      ..add(_packMapUint32(privileges));
    final msgRaw = msgBytes.toBytes();

    final crcChannel = _crc32(utf8.encode(channelName));
    final crcUid = _crc32(utf8.encode(uidStr));

    final valToSign = BytesBuilder()
      ..add(utf8.encode(cleanAppId))
      ..add(_packUint32(crcChannel))
      ..add(_packUint32(crcUid))
      ..add(_packBytes(msgRaw));

    final hmac = Hmac(sha256, utf8.encode(cleanCert));
    final signature = Uint8List.fromList(hmac.convert(valToSign.toBytes()).bytes);

    final content = BytesBuilder()
      ..add(_packBytes(signature))
      ..add(_packUint32(crcChannel))
      ..add(_packUint32(crcUid))
      ..add(_packBytes(msgRaw));

    return '006$cleanAppId${base64Encode(content.toBytes())}';
  }

  static Uint8List _packUint16(int v) {
    final bd = ByteData(2)..setUint16(0, v & 0xFFFF, Endian.little);
    return bd.buffer.asUint8List();
  }

  static Uint8List _packUint32(int v) {
    final bd = ByteData(4)..setUint32(0, v & 0xFFFFFFFF, Endian.little);
    return bd.buffer.asUint8List();
  }

  static Uint8List _packBytes(Uint8List bytes) {
    final b = BytesBuilder()
      ..add(_packUint16(bytes.length))
      ..add(bytes);
    return b.toBytes();
  }

  static Uint8List _packMapUint32(Map<int, int> map) {
    final b = BytesBuilder()..add(_packUint16(map.length));
    for (final entry in map.entries) {
      b.add(_packUint16(entry.key));
      b.add(_packUint32(entry.value));
    }
    return b.toBytes();
  }

  static int _crc32(List<int> bytes) {
    int crc = 0xFFFFFFFF;
    for (final byte in bytes) {
      crc ^= byte & 0xFF;
      for (int j = 0; j < 8; j++) {
        if ((crc & 1) != 0) {
          crc = (crc >>> 1) ^ 0xEDB88320;
        } else {
          crc = crc >>> 1;
        }
      }
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }
}
