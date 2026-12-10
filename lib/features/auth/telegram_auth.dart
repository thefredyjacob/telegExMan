import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:handy_tdlib/api.dart' as td;
import 'package:handy_tdlib/handy_tdlib.dart' show TdPlugin;
import 'package:path_provider/path_provider.dart';

const _apiId = int.fromEnvironment('TELEGRAM_API_ID', defaultValue: 0);
const _apiHash = String.fromEnvironment('TELEGRAM_API_HASH');
const _databaseKeyName = 'telegexman_tdlib_database_key';

@immutable
class TelegramAuthSnapshot {
  const TelegramAuthSnapshot({
    this.authorizationState,
    this.error,
    this.starting = true,
  });

  final td.AuthorizationState? authorizationState;
  final String? error;
  final bool starting;

  TelegramAuthSnapshot copyWith({
    td.AuthorizationState? authorizationState,
    String? error,
    bool clearError = false,
    bool? starting,
  }) => TelegramAuthSnapshot(
    authorizationState: authorizationState ?? this.authorizationState,
    error: clearError ? null : error ?? this.error,
    starting: starting ?? this.starting,
  );
}

/// Owns the app's TDLib client. Native receive and JSON decoding run off the UI isolate.
class TelegramAuthService {
  final _storage = const FlutterSecureStorage();
  final _events = StreamController<TelegramAuthSnapshot>.broadcast();
  final Map<String, Completer<td.TdObject>> _pending = {};
  TelegramAuthSnapshot _snapshot = const TelegramAuthSnapshot();
  Isolate? _receiver;
  ReceivePort? _receivePort;
  StreamSubscription<dynamic>? _subscription;
  int? _clientId;
  int _requestId = 0;
  Future<void>? _starting;

  Stream<TelegramAuthSnapshot> get snapshots async* {
    yield _snapshot;
    yield* _events.stream;
  }

  Future<void> start() => _starting ??= _start();

  Future<void> _start() async {
    if (_apiId <= 0 || _apiHash.isEmpty) {
      _setSnapshot(
        _snapshot.copyWith(
          starting: false,
          error: 'Telegram API credentials are missing. Add TELEGRAM_API_ID and TELEGRAM_API_HASH as GitHub Actions repository secrets, then rebuild. Get them from my.telegram.org/apps.',
        ),
      );
      return;
    }

    try {
      await TdPlugin.initialize();
      final port = ReceivePort();
      final ready = Completer<void>();
      _receivePort = port;
      _subscription = port.listen((message) {
        if (message == true && !ready.isCompleted) {
          ready.complete();
        } else if (message is String && !ready.isCompleted) {
          ready.completeError(StateError(message));
        } else {
          _handleReceiverMessage(message);
        }
      });
      _receiver = await Isolate.spawn<SendPort>(
        _receiveLoop,
        port.sendPort,
        debugName: 'telegexman-tdlib-receiver',
        errorsAreFatal: false,
      );
      await ready.future.timeout(const Duration(seconds: 10));
      _clientId = TdPlugin.instance.tdCreateClientId();
      if (_clientId == null || _clientId == 0) {
        throw StateError('TDLib could not create a client.');
      }
      _sendQuietly(const td.GetOption(name: 'version'));
    } catch (error) {
      _setSnapshot(
        _snapshot.copyWith(
          starting: false,
          error: 'Could not start Telegram: $error',
        ),
      );
    }
  }

  static Future<void> _receiveLoop(SendPort port) async {
    try {
      await TdPlugin.initialize();
      port.send(true);
    } catch (error) {
      port.send('Could not load the TDLib native library: $error');
      return;
    }
    while (true) {
      final raw = TdPlugin.instance.tdReceive(1.0);
      if (raw == null || raw.isEmpty) continue;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) port.send(decoded);
      } catch (_) {
        // Ignore malformed updates without stopping the receive loop.
      }
    }
  }

  void _handleReceiverMessage(Object? message) {
    if (message is! Map<String, dynamic>) return;
    final owner = message['@client_id'];
    if (owner != null && owner != _clientId) return;
    final object = td.convertMapToObject(message);
    if (object == null) return;

    final extra = message['@extra'];
    if (extra != null) {
      final completer = _pending.remove('$extra');
      if (completer == null) return;
      if (object is td.TdError) {
        completer.completeError(StateError(object.message));
      } else {
        completer.complete(object);
      }
      return;
    }
    if (object is td.UpdateAuthorizationState) {
      _onAuthorizationState(object.authorizationState);
    }
  }

  void _onAuthorizationState(td.AuthorizationState state) {
    _setSnapshot(
      TelegramAuthSnapshot(
        authorizationState: state,
        starting: state is td.AuthorizationStateWaitTdlibParameters,
      ),
    );
    if (state is td.AuthorizationStateWaitTdlibParameters) {
      unawaited(_configureTdlib());
    }
  }

  Future<void> _configureTdlib() async {
    try {
      final support = await getApplicationSupportDirectory();
      final root = Directory('${support.path}/telegexman/tdlib');
      final database = Directory('${root.path}/database');
      final files = Directory('${root.path}/files');
      await database.create(recursive: true);
      await files.create(recursive: true);

      var key = await _storage.read(key: _databaseKeyName);
      if (key == null || key.isEmpty) {
        final random = Random.secure();
        key = base64Encode(List<int>.generate(32, (_) => random.nextInt(256)));
        await _storage.write(key: _databaseKeyName, value: key);
      }

      await _send<td.Ok>(
        td.SetTdlibParameters(
          useTestDc: false,
          databaseDirectory: database.path,
          filesDirectory: files.path,
          databaseEncryptionKey: key,
          useFileDatabase: true,
          useChatInfoDatabase: true,
          useMessageDatabase: true,
          useSecretChats: false,
          apiId: _apiId,
          apiHash: _apiHash,
          systemLanguageCode: Platform.localeName.split(RegExp(r'[_.-]')).first,
          deviceModel: 'Android',
          systemVersion: Platform.operatingSystemVersion,
          applicationVersion: '0.1.0',
        ),
      );
    } catch (error) {
      _setSnapshot(
        _snapshot.copyWith(
          starting: false,
          error: 'Telegram setup failed: $error',
        ),
      );
    }
  }

  Future<T> _send<T extends td.TdObject>(td.TdFunction function) async {
    final clientId = _clientId;
    if (clientId == null) throw StateError('Telegram is not initialized.');
    final extra = '${++_requestId}';
    final completer = Completer<td.TdObject>();
    _pending[extra] = completer;
    try {
      TdPlugin.instance.tdSend(clientId, jsonEncode(function.toJson(extra)));
      final result = await completer.future.timeout(
        const Duration(seconds: 30),
      );
      if (result is! T) {
        throw StateError('Unexpected Telegram response: ${result.runtimeType}');
      }
      return result;
    } finally {
      // A timed-out request must not leave an unreachable completer behind.
      // A late TDLib response is safely ignored by _handleReceiverMessage.
      _pending.remove(extra);
    }
  }

  void _sendQuietly(td.TdFunction function) {
    unawaited(
      _send<td.TdObject>(function).then<void>(
        (_) {},
        onError: (Object error) {
          _setSnapshot(
            _snapshot.copyWith(
              starting: false,
              error: 'Telegram request failed: $error',
            ),
          );
        },
      ),
    );
  }

  Future<void> submitPhone(String phone) async {
    final normalized = phone.replaceAll(RegExp(r'[^\d+]'), '');
    await _send<td.Ok>(
      td.SetAuthenticationPhoneNumber(
        phoneNumber: normalized,
        settings: const td.PhoneNumberAuthenticationSettings(
          allowFlashCall: false,
          allowMissedCall: false,
          isCurrentPhoneNumber: false,
          hasUnknownPhoneNumber: false,
          allowSmsRetrieverApi: false,
          authenticationTokens: [],
        ),
      ),
    );
    _clearError();
  }

  Future<void> submitCode(String code) async {
    await _send<td.Ok>(td.CheckAuthenticationCode(code: code.trim()));
    _clearError();
  }

  Future<void> submitPassword(String password) async {
    await _send<td.Ok>(td.CheckAuthenticationPassword(password: password));
    _clearError();
  }

  void _clearError() => _setSnapshot(_snapshot.copyWith(clearError: true));

  void _setSnapshot(TelegramAuthSnapshot snapshot) {
    _snapshot = snapshot;
    if (!_events.isClosed) _events.add(snapshot);
  }

  Future<void> dispose() async {
    final clientId = _clientId;
    if (clientId != null) {
      try {
        TdPlugin.instance.tdSend(
          clientId,
          jsonEncode(const td.Close().toJson()),
        );
      } catch (_) {
        // Native process teardown closes the client if TDLib is unavailable.
      }
    }
    _receiver?.kill(priority: Isolate.immediate);
    await _subscription?.cancel();
    _receivePort?.close();
    for (final completer in _pending.values) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('TDLib service disposed.'));
      }
    }
    _pending.clear();
    await _events.close();
  }
}

final telegramAuthServiceProvider = Provider<TelegramAuthService>((ref) {
  final service = TelegramAuthService();
  ref.onDispose(service.dispose);
  return service;
});

final telegramAuthSnapshotProvider = StreamProvider<TelegramAuthSnapshot>((
  ref,
) {
  return ref.watch(telegramAuthServiceProvider).snapshots;
});

class ConnectTelegramScreen extends ConsumerStatefulWidget {
  const ConnectTelegramScreen({super.key});

  @override
  ConsumerState<ConnectTelegramScreen> createState() =>
      _ConnectTelegramScreenState();
}

class _ConnectTelegramScreenState extends ConsumerState<ConnectTelegramScreen> {
  final _input = TextEditingController();
  bool _busy = false;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(ref.read(telegramAuthServiceProvider).start());
    });
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _submit(TelegramAuthSnapshot snapshot) async {
    setState(() {
      _busy = true;
      _actionError = null;
    });
    try {
      final service = ref.read(telegramAuthServiceProvider);
      final state = snapshot.authorizationState;
      if (state is td.AuthorizationStateWaitPhoneNumber) {
        await service.submitPhone(_input.text);
      } else if (state is td.AuthorizationStateWaitCode) {
        await service.submitCode(_input.text);
      } else if (state is td.AuthorizationStateWaitPassword) {
        await service.submitPassword(_input.text);
      }
      _input.clear();
    } catch (error) {
      if (mounted) setState(() => _actionError = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref
        .watch(telegramAuthSnapshotProvider)
        .when(
          data: (value) => value,
          error: (error, stackTrace) => null,
          loading: () => null,
        );
    final state = snapshot?.authorizationState;
    final title = switch (state) {
      td.AuthorizationStateWaitPhoneNumber() => 'Your phone number',
      td.AuthorizationStateWaitCode() => 'Verification code',
      td.AuthorizationStateWaitPassword() => 'Two-step verification',
      td.AuthorizationStateReady() => 'Telegram connected',
      td.AuthorizationStateWaitTdlibParameters() => 'Starting Telegram',
      _ => 'Connect Telegram',
    };
    final prompt = switch (state) {
      td.AuthorizationStateWaitPhoneNumber() =>
        'Enter your phone number with country code.',
      td.AuthorizationStateWaitCode() => 'Enter the code Telegram sent you.',
      td.AuthorizationStateWaitPassword() =>
        'Enter your Telegram two-step verification password.',
      td.AuthorizationStateReady() => 'Your Telegram account is connected.',
      td.AuthorizationStateWaitTdlibParameters() =>
        'Preparing your encrypted local Telegram session…',
      td.AuthorizationStateWaitRegistration() => 'This number is not registered. Complete registration in an official Telegram app first.',
      _ => 'Preparing a secure connection to Telegram…',
    };
    final needsInput =
        state is td.AuthorizationStateWaitPhoneNumber ||
        state is td.AuthorizationStateWaitCode ||
        state is td.AuthorizationStateWaitPassword;

    return Scaffold(
      appBar: AppBar(title: const Text('Telegram account')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  state is td.AuthorizationStateReady
                      ? Icons.verified_user
                      : Icons.send_outlined,
                  size: 56,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 20),
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(prompt, textAlign: TextAlign.center),
                if (snapshot?.error case final error?) ...[
                  const SizedBox(height: 16),
                  Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                if (_actionError case final error?) ...[
                  const SizedBox(height: 12),
                  Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                if (needsInput) ...[
                  const SizedBox(height: 24),
                  TextField(
                    controller: _input,
                    autofocus: true,
                    obscureText: state is td.AuthorizationStateWaitPassword,
                    keyboardType: state is td.AuthorizationStateWaitPhoneNumber
                        ? TextInputType.phone
                        : TextInputType.text,
                    decoration: InputDecoration(
                      labelText: state is td.AuthorizationStateWaitPhoneNumber
                          ? 'Phone number'
                          : state is td.AuthorizationStateWaitCode
                          ? 'Code'
                          : 'Password',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : () => _submit(snapshot!),
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Continue'),
                  ),
                ] else if (state is td.AuthorizationStateReady) ...[
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Done'),
                  ),
                ] else if (snapshot?.error == null) ...[
                  const SizedBox(height: 24),
                  const Center(child: CircularProgressIndicator()),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
