import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:superhut/utils/hut_user_api.dart';

// 仅用于单元测试的 1024 位 RSA 测试公钥（非任何真实生产密钥）。
const String _testPublicKeyBase64 =
    'MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQCqGKukO1De7zhZj6+H0qtjTkVxwTCpvKe4eCZ0'
    'FPqri0cb2JZfXJ/DgYSF6vUpwmJG8wVQZKjeGcjDOL5UlsuusFncCzWBQ7RKNUSesmQRMSGkVb1'
    '/3j+skZ6UtW+5u09lHNsj6tQ51s1SPrCBkedbNf0Tp0GbMJDyR4e9T04ZZwIDAQAB';

const String _testPublicKeyPem =
    '-----BEGIN PUBLIC KEY-----\n$_testPublicKeyBase64\n-----END PUBLIC KEY-----';

void main() {
  group('HUT 密码登录 RSA 加密', () {
    test('extractHutPublicKeyPem 支持 PEM、JSON 与裸 Base64', () {
      expect(extractHutPublicKeyPem(_testPublicKeyPem), _testPublicKeyPem);
      expect(
        extractHutPublicKeyPem(<String, Object?>{
          'code': 0,
          'data': _testPublicKeyPem,
        }),
        _testPublicKeyPem,
      );
      expect(
        extractHutPublicKeyPem(
          jsonEncode(<String, Object?>{'publicKey': _testPublicKeyPem}),
        ),
        _testPublicKeyPem,
      );
      expect(
        extractHutPublicKeyPem(_testPublicKeyBase64),
        _testPublicKeyPem,
      );
      expect(extractHutPublicKeyPem(''), isNull);
      expect(extractHutPublicKeyPem(null), isNull);
    });

    test('encryptHutRsaCredential 输出 __RSA__ 前缀与 PKCS#1 Base64 密文', () {
      final String first = encryptHutRsaCredential(_testPublicKeyPem, 'secret123');
      final String second = encryptHutRsaCredential(_testPublicKeyPem, 'secret123');

      expect(first, startsWith('__RSA__'));
      expect(second, startsWith('__RSA__'));
      // PKCS#1 v1.5 填充含随机字节，同一明文两次加密结果不同。
      expect(first, isNot(equals(second)));

      final List<int> cipherBytes = base64Decode(
        first.substring('__RSA__'.length),
      );
      expect(cipherBytes, hasLength(128));
    });

    test('buildHutPasswordLoginPath 正确编码 Base64 特殊字符', () {
      final String path = buildHutPasswordLoginPath(
        encryptedUsername: '__RSA__abc+def/ghi=',
        encryptedPassword: '__RSA__xyz+123/456==',
        deviceId: 'dev-1',
        clientId: 'cli-1',
      );

      expect(
        path,
        contains('username=__RSA__abc%2Bdef%2Fghi%3D'),
      );
      expect(
        path,
        contains('password=__RSA__xyz%2B123%2F456%3D%3D'),
      );
      expect(path, contains('appId=com.supwisdom.hut'));
      expect(path, contains('osType=android'));
      expect(path, contains('deviceId=dev-1'));
      expect(path, contains('clientId=cli-1'));
    });
  });
}
