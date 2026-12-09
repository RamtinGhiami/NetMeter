import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// Encrypts a request body the way the router web panel does for protected endpoints:
/// base64(utf8(text)) is cut into chunks of (keyBytes - 42), each chunk is RSA-OAEP (SHA-1)
/// encrypted with the router's public key, and the hex of all chunks is joined.
String routerRsaEncrypt(String text, String nHex, String eHex, {Random? rng}) {
  final random = rng ?? Random.secure();
  final n = BigInt.parse(nHex, radix: 16);
  final e = BigInt.parse(eHex, radix: 16);
  final k = (n.bitLength + 7) ~/ 8;
  final plain = ascii.encode(base64.encode(utf8.encode(text)));
  final chunk = k - 42;
  final out = StringBuffer();
  for (var i = 0; i < plain.length; i += chunk) {
    final end = min(i + chunk, plain.length);
    final block = _oaep(plain.sublist(i, end), k, random);
    final c = _bigFromBytes(block).modPow(e, n);
    out.write(c.toRadixString(16).padLeft(k * 2, '0'));
  }
  return out.toString();
}

Uint8List _oaep(List<int> m, int k, Random random) {
  const hLen = 20;
  final lHash = sha1.convert(const <int>[]).bytes;
  final db = Uint8List(k - hLen - 1);
  db.setRange(0, hLen, lHash);
  db[db.length - m.length - 1] = 1;
  db.setRange(db.length - m.length, db.length, m);
  final seed = Uint8List.fromList(
    List<int>.generate(hLen, (_) => random.nextInt(256)),
  );
  final dbMask = _mgf1(seed, db.length);
  final maskedDb = Uint8List(db.length);
  for (var i = 0; i < db.length; i++) {
    maskedDb[i] = db[i] ^ dbMask[i];
  }
  final seedMask = _mgf1(maskedDb, hLen);
  final maskedSeed = Uint8List(hLen);
  for (var i = 0; i < hLen; i++) {
    maskedSeed[i] = seed[i] ^ seedMask[i];
  }
  final em = Uint8List(k);
  em.setRange(1, 1 + hLen, maskedSeed);
  em.setRange(1 + hLen, k, maskedDb);
  return em;
}

Uint8List _mgf1(List<int> seed, int length) {
  final out = BytesBuilder();
  for (var counter = 0; out.length < length; counter++) {
    out.add(
      sha1.convert([
        ...seed,
        (counter >> 24) & 255,
        (counter >> 16) & 255,
        (counter >> 8) & 255,
        counter & 255,
      ]).bytes,
    );
  }
  return Uint8List.fromList(out.toBytes().sublist(0, length));
}

BigInt _bigFromBytes(List<int> bytes) {
  var r = BigInt.zero;
  for (final b in bytes) {
    r = (r << 8) | BigInt.from(b);
  }
  return r;
}
