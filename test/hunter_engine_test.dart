import 'package:flutter_test/flutter_test.dart';
import 'package:networking/core/utils/number_formatter.dart';
import 'package:networking/data/models/settings_model.dart';
import 'package:networking/domain/engine/hunter_engine.dart';

class TestMockDatabase implements HunterDatabase {
  final Map<String, String> state = {};
  final List<String> foundCards = [];
  final List<Map<String, dynamic>> testedCards = [];

  @override
  Future<String?> getState(String key) async => state[key];

  @override
  Future<void> setState(String key, String value) async => state[key] = value;

  @override
  Future<bool> saveFoundCard(
    String cardNumber,
    String loginUrl, {
    String notes = '',
    String wifiName = '',
  }) async {
    foundCards.add(cardNumber);
    return true;
  }

  @override
  Future<void> recordTestedCard({
    required String cardNumber,
    required String status,
    required String portalMessage,
    bool isLast = true,
  }) async {
    testedCards.add({
      'cardNumber': cardNumber,
      'status': status,
      'portalMessage': portalMessage,
      'isLast': isLast,
    });
  }

  @override
  Future<bool> isCardAlreadyTested(String cardNumber) async {
    return testedCards.any((c) => c['cardNumber'] == cardNumber);
  }
}

class TestMockConnectivityChecker implements ConnectivityChecker {
  bool connected;
  TestMockConnectivityChecker({this.connected = true});

  @override
  Future<bool> isConnected(String targetUrl) async => connected;
}

class TestMockSoundPlayer implements HunterSoundPlayer {
  @override
  Future<void> playAlert({bool isError = false, SettingsModel? settings}) async {}
}

class TestMockUnbanHandler implements HunterUnbanHandler {
  @override
  Future<Map<String, dynamic>> performUnban({void Function(String)? log}) async =>
      {'success': true};
}

class TestMockDelayer implements HunterDelayer {
  @override
  Future<void> delay(Duration duration) async {}
}

class TestMockHttpClient implements HunterHttpClient {
  final List<String> requestedCards = [];
  final List<String> getUrls = [];
  String Function(String card)? onCardCheck;

  @override
  Future<HunterHttpResponse> get(String url, {Map<String, dynamic>? queryParameters}) async {
    getUrls.add(url);
    return HunterHttpResponse(
      statusCode: 200,
      data: '<html><input name="username" /><input type="submit" /></html>',
    );
  }

  @override
  Future<HunterHttpResponse> post(String url, {Map<String, dynamic>? data}) async {
    final card = data?['username']?.toString() ?? '';
    requestedCards.add(card);

    if (onCardCheck != null) {
      final res = onCardCheck!(card);
      if (res == 'SUCCESS') {
        return HunterHttpResponse(
          statusCode: 302,
          data: '',
          headers: {
            'location': ['http://a.com/status'],
          },
        );
      } else if (res == 'INVALID') {
        return HunterHttpResponse(
          statusCode: 200,
          data: '<html>رمز الدخول غير صحيح أو انتهت صلاحية الكرت</html>',
        );
      } else if (res == 'INCONCLUSIVE') {
        return HunterHttpResponse(
          statusCode: 503,
          data: 'Service Unavailable',
        );
      }
    }

    return HunterHttpResponse(statusCode: 200, data: 'غير صحيح');
  }
}

void main() {
  group('Hunter Engine Rejection & Advancement Tests', () {
    test('advances to next number immediately when portal rejects credentials', () async {
      final db = TestMockDatabase();
      final conn = TestMockConnectivityChecker(connected: true);
      final sound = TestMockSoundPlayer();
      final unban = TestMockUnbanHandler();
      final delayer = TestMockDelayer();
      final http = TestMockHttpClient();

      // Card 100 is rejected, Card 101 is rejected, Card 102 succeeds
      http.onCardCheck = (card) {
        if (card == '100' || card == '101') return 'INVALID';
        if (card == '102') return 'SUCCESS';
        return 'INVALID';
      };

      final engine = HunterEngine(
        db: db,
        connectivityChecker: conn,
        soundPlayer: sound,
        unbanHandler: unban,
        delayer: delayer,
        httpClient: http,
      );

      final settings = SettingsModel(
        url: 'http://a.com',
        startNumber: '100',
        useWebView: false,
        maxAttempts: 3,
        delayBetween: 0,
      );

      await engine.start(settings);

      // Verify that all 3 cards were evaluated in sequence: 100, 101, 102
      expect(http.requestedCards, ['100', '101', '102']);
      expect(db.foundCards, ['102']);
      expect(await db.getState('last_tested_number'), '103');
    });

    test('skips already tested cards when skipAlreadyTested is true', () async {
      final db = TestMockDatabase();
      final conn = TestMockConnectivityChecker(connected: true);
      final sound = TestMockSoundPlayer();
      final unban = TestMockUnbanHandler();
      final delayer = TestMockDelayer();
      final http = TestMockHttpClient();

      // Pre-populate tested cards for '100' and '101'
      db.testedCards.add({'cardNumber': '100', 'status': 'failed', 'portalMessage': 'خطأ', 'isLast': false});
      db.testedCards.add({'cardNumber': '101', 'status': 'failed', 'portalMessage': 'خطأ', 'isLast': true});

      http.onCardCheck = (card) {
        if (card == '102') return 'SUCCESS';
        return 'INVALID';
      };

      final engine = HunterEngine(
        db: db,
        connectivityChecker: conn,
        soundPlayer: sound,
        unbanHandler: unban,
        delayer: delayer,
        httpClient: http,
      );

      final settings = SettingsModel(
        url: 'http://a.com',
        startNumber: '100',
        useWebView: false,
        maxAttempts: 1,
        delayBetween: 0,
        skipAlreadyTested: true,
      );

      await engine.start(settings);

      // Verify that '100' and '101' were skipped and '102' was tested directly
      expect(http.requestedCards, ['102']);
      expect(db.foundCards, ['102']);
    });

    test('preserves leading zeros when advancing after rejection', () {
      expect(NumberFormatter.nextNumber('201122590'), '201122591');
      expect(NumberFormatter.nextNumber('0050'), '0051');
    });
  });

  group('Hunter Engine Selected Cards Availability Check Tests', () {
    test('checks only selected cards in order, logs out on success, and has no hunt side effects', () async {
      final db = TestMockDatabase();
      await db.setState('last_tested_number', '1000');

      final http = TestMockHttpClient();
      http.onCardCheck = (card) {
        if (card == '9001' || card == '3050') return 'SUCCESS';
        return 'INVALID';
      };

      final engine = HunterEngine(
        db: db,
        connectivityChecker: TestMockConnectivityChecker(connected: true),
        soundPlayer: TestMockSoundPlayer(),
        unbanHandler: TestMockUnbanHandler(),
        delayer: TestMockDelayer(),
        httpClient: http,
      );

      final settings = SettingsModel(
        url: 'http://a.com',
        useWebView: false,
        delayBetween: 0,
      );

      final callbackResults = <String, bool>{};
      final results = await engine.checkCardsAvailability(
        cardNumbers: ['9001', '7777', '3050'],
        config: settings,
        onCardResult: (cardNumber, isAvailable) async {
          callbackResults[cardNumber] = isAvailable;
        },
      );

      expect(http.requestedCards, ['9001', '7777', '3050']);
      expect(results, {'9001': true, '7777': false, '3050': true});
      expect(callbackResults, results);

      // Fast availability logout is enabled by default: 1 GET /logout per available card
      final logoutCalls = http.getUrls.where((u) => u.contains('/logout')).toList();
      expect(logoutCalls.length, 2);

      // Must NOT mutate last_tested_number, foundCards, or testedCards
      expect(await db.getState('last_tested_number'), '1000');
      expect(db.foundCards, isEmpty);
      expect(db.testedCards, isEmpty);
    });

    test('skips delayBetween after successful card when skipDelayAfterSuccessInAvailability is true', () async {
      final db = TestMockDatabase();
      final http = TestMockHttpClient();
      http.onCardCheck = (card) => card == '1001' ? 'SUCCESS' : 'INVALID';

      final recordedDelays = <Duration>[];
      final recordingDelayer = _RecordingDelayer(recordedDelays);

      final engine = HunterEngine(
        db: db,
        connectivityChecker: TestMockConnectivityChecker(connected: true),
        soundPlayer: TestMockSoundPlayer(),
        unbanHandler: TestMockUnbanHandler(),
        delayer: recordingDelayer,
        httpClient: http,
      );

      final results = await engine.checkCardsAvailability(
        cardNumbers: ['1001', '1002', '1003'],
        config: SettingsModel(
          url: 'http://a.com',
          useWebView: false,
          delayBetween: 10.0,
          fastAvailabilityLogout: true,
          skipDelayAfterSuccessInAvailability: true,
        ),
      );

      expect(results, {'1001': true, '1002': false, '1003': false});
      // After 1001 (success) -> NO 10s delay; after 1002 (failure) -> ONE 10s delay
      final tenSecDelays = recordedDelays
          .where((d) => d.inSeconds == 10)
          .toList();
      expect(tenSecDelays.length, 1);
    });

    test('parses remaining time and data from portal status and logout HTML', () {
      const statusHtml = '''
        <script type="text/javascript">
          var time2 = "7h31m8s";
          var by = "853.2 MiB";
        </script>
      ''';
      final snap = CardPortalSnapshot.tryParseFromText(statusHtml);
      expect(snap, isNotNull);
      expect(snap!.remainingTime, contains('7 ساعات'));
      expect(snap.remainingTime, contains('31 دقيقة'));
      expect(snap.remainingData, '853.2 MiB');
      expect(snap.formatSummary(), contains('الوقت المتبقي:'));
      expect(snap.formatSummary(), contains('التحميل المتبقي: 853.2 MiB'));

      const unlimitedHtml = '''
        <script type="text/javascript">
          var time2 = "1d2h";
          var by = "unlimited";
        </script>
      ''';
      final unlimitedSnap = CardPortalSnapshot.tryParseFromText(unlimitedHtml);
      expect(unlimitedSnap, isNotNull);
      expect(unlimitedSnap!.remainingData, 'مفتوح');
    });

    test('retries same card on transient inconclusive response before advancing', () async {
      final db = TestMockDatabase();
      final http = TestMockHttpClient();
      int attemptsForFirst = 0;

      http.onCardCheck = (card) {
        if (card == '5555') {
          attemptsForFirst++;
          return attemptsForFirst == 1 ? 'INCONCLUSIVE' : 'SUCCESS';
        }
        return 'INVALID';
      };

      final engine = HunterEngine(
        db: db,
        connectivityChecker: TestMockConnectivityChecker(connected: true),
        soundPlayer: TestMockSoundPlayer(),
        unbanHandler: TestMockUnbanHandler(),
        delayer: TestMockDelayer(),
        httpClient: http,
      );

      final results = await engine.checkCardsAvailability(
        cardNumbers: ['5555', '6666'],
        config: SettingsModel(
          url: 'http://a.com',
          useWebView: false,
          delayBetween: 0,
          unbanOnError: false,
        ),
      );

      expect(http.requestedCards, ['5555', '5555', '6666']);
      expect(results, {'5555': true, '6666': false});
    });

    test('stops cleanly mid-batch when stop() is requested', () async {
      final db = TestMockDatabase();
      final http = TestMockHttpClient();
      http.onCardCheck = (_) => 'INVALID';

      late HunterEngine engine;
      engine = HunterEngine(
        db: db,
        connectivityChecker: TestMockConnectivityChecker(connected: true),
        soundPlayer: TestMockSoundPlayer(),
        unbanHandler: TestMockUnbanHandler(),
        delayer: TestMockDelayer(),
        httpClient: http,
      );

      final results = await engine.checkCardsAvailability(
        cardNumbers: ['1111', '2222', '3333'],
        config: SettingsModel(
          url: 'http://a.com',
          useWebView: false,
          delayBetween: 0,
        ),
        onCardResult: (cardNumber, _) async {
          if (cardNumber == '1111') {
            engine.stop();
          }
        },
      );

      expect(http.requestedCards, ['1111']);
      expect(results, {'1111': false});
    });
  });
}

class _RecordingDelayer implements HunterDelayer {
  final List<Duration> recorded;
  _RecordingDelayer(this.recorded);

  @override
  Future<void> delay(Duration duration) async {
    recorded.add(duration);
  }
}
