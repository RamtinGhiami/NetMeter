import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:pointycastle/export.dart';
import 'huawei_client.dart' show hexDecode, hexEncode, hmacSha256, pbkdf2Sha256;
import 'rsa_oaep.dart';

/// One protected request to the router (SMS endpoints). The panel sends a random 128-hex nonce
/// RSA-encrypted; the router answers with an AES-CBC payload whose key both sides derive from it.
class SmsNonce {
  SmsNonce._(this.p, this.d);
  final String p, d;

  factory SmsNonce.random([Random? rng]) {
    final r = rng ?? Random.secure();
    String one() =>
        hexEncode(List<int>.generate(32, (_) => r.nextInt(256)));
    return SmsNonce._(one(), one());
  }

  String encrypted(String rsaN, String rsaE) =>
      routerRsaEncrypt(p + d, rsaN, rsaE);

  /// Verifies the router's proof and returns the decrypted XML text, or null if the proof is wrong.
  String? decrypt({
    required String pwdHex,
    required String hashHex,
    required int iterations,
  }) {
    final k1 = pbkdf2Sha256(
      p.substring(0, 32),
      hexDecode(p.substring(32, 64)),
      iterations,
    );
    final k1Hex = hexEncode(k1);
    final b = pbkdf2Sha256(
      d.substring(0, 32),
      hexDecode(d.substring(32, 64)),
      iterations,
    );
    final proof = hexEncode(hmacSha256(b, hexDecode(pwdHex)));
    if (proof != hashHex.toLowerCase()) return null;
    final key = hexDecode(k1Hex.substring(0, 32));
    final iv = hexDecode(k1Hex.substring(32, 64));
    final cipher = PaddedBlockCipherImpl(
      PKCS7Padding(),
      CBCBlockCipher(AESEngine()),
    )..init(
        false,
        PaddedBlockCipherParameters(
          ParametersWithIV(KeyParameter(Uint8List.fromList(key)), Uint8List.fromList(iv)),
          null,
        ),
      );
    final plain = cipher.process(Uint8List.fromList(hexDecode(pwdHex)));
    return utf8.decode(plain, allowMalformed: true);
  }
}
